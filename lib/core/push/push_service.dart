import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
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
///    closed Android shows them; when it is open they appear as a toast.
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

  SupabaseClient get _db => Supabase.instance.client;

  /// Starts Firebase. Android only for now (iPhones need an Apple push key).
  Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp(); // reads android/app/google-services.json
      _ready = true;
    } catch (e) {
      debugPrint('Push notifications off: $e');
    }
  }

  /// This device should now receive the signed-in person's notifications.
  Future<void> attach() async {
    if (!_ready) return;
    try {
      final fcm = FirebaseMessaging.instance;
      await fcm.requestPermission(); // Android 13+ shows the system prompt once
      if (_subs.isEmpty) {
        _subs
          ..add(fcm.onRegistered.listen(_registered))
          ..add(FirebaseMessaging.onMessage.listen(_showInApp))
          ..add(FirebaseMessaging.onMessageOpenedApp.listen(_tapped));
      }
      // Known from earlier (someone else signed out on this tablet): claim
      // it now. register() then confirms it, or delivers a new one.
      final known = _fid;
      if (known != null) await _claim(known);
      await fcm.register();

      // Thanal was closed and opened by tapping a notification.
      if (!_checkedLaunch) {
        _checkedLaunch = true;
        final launch = await fcm.getInitialMessage();
        if (launch != null) _tapped(launch);
      }
    } catch (e) {
      debugPrint('Push sign-up failed: $e');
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
    } catch (e) {
      debugPrint('Push sign-up failed: $e');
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
    showToast(
      n.body ?? '',
      title: n.title,
      tone: m.data['urgent'] == 'true' ? ToastTone.warning : ToastTone.info,
      actionLabel: tap == null ? null : 'Open',
      onAction: tap == null ? null : () => opened.value = tap,
    );
  }

  void _tapped(RemoteMessage m) {
    final tap = PushTap.from(m);
    if (tap != null) opened.value = tap;
  }
}
