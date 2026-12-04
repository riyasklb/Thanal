import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/toast.dart';

/// A notification someone tapped, waiting for the app shell to open it.
@immutable
class PushTap {
  const PushTap(this.kind, [this.id]);

  /// What it is about: `handover`, later `hospital`, `visitor`, …
  final String kind;
  final String? id;

  static PushTap? from(RemoteMessage m) {
    final kind = m.data['kind'];
    return kind is String ? PushTap(kind, m.data['id'] as String?) : null;
  }
}

/// Push notifications through Firebase Cloud Messaging.
///
/// How it fits together:
/// 1. [init] (in `main`) starts Firebase. If that fails the app carries on
///    without push — nothing else depends on it.
/// 2. [attach] (after sign-in) asks for permission once, registers with
///    Firebase, and tells Supabase "this device is now X's". The device's
///    address is its Firebase Installation ID (FID).
/// 3. [detach] (before sign-out) gives the device back, so the next person
///    on a shared tablet doesn't get the last person's alerts.
/// 4. Messages are sent by the `send-push` Edge Function. When Thanal is
///    closed Android shows them. When it is open, Android does NOT put them
///    in the notification panel by itself — so Thanal shows a toast *and*
///    posts a quiet copy to the panel ([_local]), so nothing is missed.
class PushService {
  PushService._();
  static final instance = PushService._();

  bool _ready = false;
  bool _checkedLaunch = false;

  /// This device's address (Firebase Installation ID). Stays the same across
  /// sign-ins, so it is kept when someone signs out.
  String? _fid;

  /// True while the signed-in person owns [_fid] in Supabase.
  bool _claimed = false;
  final _subs = <StreamSubscription<Object?>>[];

  /// Set when a notification is tapped; the app shell opens it and clears it.
  final opened = ValueNotifier<PushTap?>(null);

  /// True for a notification about what is already on screen (the chat
  /// being read) — it is then not shown in the app.
  bool Function(PushTap tap)? onScreen;

  /// A notification arrived while Thanal is open (to refresh what it is
  /// about, e.g. the bell panel).
  void Function(PushTap tap)? onReceived;

  /// Where push setup got to on this device, in plain words
  /// ("On", "Off — notifications are blocked in Android settings", …).
  final status = ValueNotifier<String>('Not started');

  void _fail(String step, Object e) {
    status.value = 'Off — $step: $e';
    debugPrint('Push: ${status.value}');
    // In development, say so on screen instead of failing silently.
    if (kDebugMode) {
      showToast('$e', title: 'Push notifications: $step', tone: ToastTone.error);
    }
  }

  SupabaseClient get _db => Supabase.instance.client;

  /// Posts notifications to the panel ourselves (while Thanal is open).
  final _local = FlutterLocalNotificationsPlugin();
  bool _localReady = false;

  /// Copies of messages that arrived while Thanal was open: they go in the
  /// panel without a second sound or banner (the toast already showed).
  static const _quietChannel = AndroidNotificationChannel(
    'thanal_inbox',
    'Alerts seen in the app',
    description: 'Alerts that arrived while Thanal was open, kept in the '
        'notification panel',
    importance: Importance.low,
  );

  Future<void> _initLocal() async {
    try {
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_stat_thanal'),
        ),
        onDidReceiveNotificationResponse: (r) {
          final tap = _fromPayload(r.payload);
          if (tap != null) opened.value = tap;
        },
      );
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_quietChannel);
      _localReady = true;
      // Thanal was closed and opened from one of these copies.
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        final tap = _fromPayload(launch!.notificationResponse?.payload);
        if (tap != null) opened.value = tap;
      }
    } catch (e) {
      debugPrint('Push: panel notifications unavailable: $e');
    }
  }

  static PushTap? _fromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final m = jsonDecode(payload) as Map<String, dynamic>;
      final kind = m['kind'];
      return kind is String ? PushTap(kind, m['id'] as String?) : null;
    } catch (_) {
      return null;
    }
  }

  /// Puts a message that arrived while Thanal was open into the panel.
  Future<void> _toPanel(RemoteMessage m) async {
    final n = m.notification;
    if (!_localReady || n == null) return;
    // Same subject → same id, so a repeat replaces instead of stacking.
    final key = [m.data['kind'], m.data['id'], m.data['task']]
        .whereType<String>()
        .join('-');
    try {
      await _local.show(
        id: (key.isEmpty ? (m.messageId ?? n.title ?? '') : key).hashCode &
            0x7fffffff,
        title: n.title,
        body: n.body,
        payload: jsonEncode({'kind': m.data['kind'], 'id': m.data['id']}),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _quietChannel.id,
            _quietChannel.name,
            channelDescription: _quietChannel.description,
            importance: Importance.low,
            priority: Priority.low,
            color: const Color(0xFF1E3D34),
            icon: '@drawable/ic_stat_thanal',
            styleInformation: BigTextStyleInformation(n.body ?? ''),
            when: (m.sentTime ?? DateTime.now()).millisecondsSinceEpoch,
            showWhen: true,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Push: could not post to the panel: $e');
    }
  }

  /// Starts Firebase. Android only for now (iPhones need an Apple push key).
  Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp(); // reads android/app/google-services.json
      _ready = true;
      status.value = 'Firebase started';
      await _initLocal();
    } catch (e) {
      _fail('Firebase did not start', e);
    }
  }

  /// This device should now receive the signed-in person's notifications.
  Future<void> attach() async {
    if (!_ready) return;
    final fcm = FirebaseMessaging.instance;
    try {
      final perm = await fcm.requestPermission(); // Android 13+ asks once
      if (perm.authorizationStatus == AuthorizationStatus.denied) {
        status.value = 'Off — notifications are blocked in Android settings';
      }
    } catch (e) {
      _fail('permission', e);
    }

    if (_subs.isEmpty) {
      _subs
        ..add(fcm.onRegistered.listen(_registered))
        ..add(FirebaseMessaging.onMessage.listen(_showInApp))
        ..add(FirebaseMessaging.onMessageOpenedApp.listen(_tapped));
    }

    // Known from earlier (someone else signed out on this tablet): claim
    // it now. Registering then confirms it, or delivers a new one.
    final known = _fid;
    if (known != null) await _registered(known);
    await _register(fcm);

    // Thanal was closed and opened by tapping a notification.
    if (!_checkedLaunch) {
      _checkedLaunch = true;
      try {
        final launch = await fcm.getInitialMessage();
        if (launch != null) _tapped(launch);
      } catch (_) {}
    }
  }

  /// Gets this device's address. The new way is register() → onRegistered
  /// (a Firebase Installation ID). If that stays silent, fall back to the
  /// older registration token, which Firebase still delivers to.
  Future<void> _register(FirebaseMessaging fcm) async {
    try {
      await fcm.register();
    } catch (e) {
      debugPrint('Push: register() failed, trying the older way: $e');
    }
    await Future<void>.delayed(const Duration(seconds: 8));
    if (_claimed || _db.auth.currentUser == null) return;
    try {
      // ignore: deprecated_member_use
      final token = await fcm.getToken();
      if (token == null) throw 'Firebase gave no address for this device';
      await _registered(token);
    } catch (e) {
      _fail('could not register this device', e);
    }
  }

  /// Signing out: stop this person's notifications on this device.
  /// Call while still signed in — Supabase needs to know who is asking.
  Future<void> detach() async {
    opened.value = null;
    final fid = _fid;
    if (!_ready || fid == null || !_claimed) return;
    _claimed = false;
    try {
      await _db.rpc('release_push_token', params: {'p_token': fid});
    } catch (e) {
      debugPrint('Push release failed: $e');
    }
  }

  Future<void> _registered(String fid) async {
    _fid = fid;
    try {
      await _claim(fid);
      if (_claimed) status.value = 'On';
    } catch (e) {
      _fail('Supabase did not save this device', e);
    }
  }

  Future<void> _claim(String fid) async {
    if (_db.auth.currentUser == null) return; // registered while signed out
    await _db.rpc('claim_push_token',
        params: {'p_token': fid, 'p_platform': 'android'});
    _claimed = true;
  }

  /// Thanal is open: Android won't show a banner, so show our own toast.
  void _showInApp(RemoteMessage m) {
    if (_db.auth.currentUser == null) return;
    final n = m.notification;
    if (n == null) return;
    final tap = PushTap.from(m);
    if (tap != null) onReceived?.call(tap);
    if (tap != null && (onScreen?.call(tap) ?? false)) return;
    unawaited(_toPanel(m));
    showToast(
      n.body ?? '',
      title: n.title,
      tone: m.data['urgent'] == 'true'
          ? ToastTone.warning
          : m.data['kind'] == 'donor'
              ? ToastTone.celebrate
              : ToastTone.info,
      // A donor's special day: keep it on screen long enough to read.
      duration: m.data['kind'] == 'donor' ? const Duration(seconds: 10) : null,
      actionLabel: tap == null ? null : 'Open',
      onAction: tap == null ? null : () => opened.value = tap,
    );
  }

  void _tapped(RemoteMessage m) {
    final tap = PushTap.from(m);
    if (tap != null) opened.value = tap;
  }
}
