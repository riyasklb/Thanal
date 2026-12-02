import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import '../core/push/push_service.dart';
import '../data/auth/account.dart';
import '../data/auth/app_role.dart';
import '../data/auth/auth_api.dart';
import '../data/profile/profile_api.dart';
import 'staff_store.dart';

/// Who is signed in on this phone, and the admin tools for logins.
/// Supabase keeps the session between app launches.
class AuthStore extends ChangeNotifier {
  AuthStore({AuthApi? api}) : api = api ?? AuthApi();

  final AuthApi api;
  StreamSubscription<Object?>? _sub;

  /// The signed-in person, or null on the sign-in page.
  Account? current;

  /// False until the saved session has been checked.
  bool ready = false;

  /// Signed in with a one-time code: must choose a PIN before going on.
  bool get needsPin => current?.mustSetPin ?? false;

  /// Every login (admins only).
  List<Account> accounts = const [];

  AppRole get role => current?.role ?? AppRole.staff;

  /// Restores the saved session, if any. Logins show staff photos by phone.
  Future<void> start(StaffStore staff) async {
    api.photoFor = (phone) =>
        staff.all.where((s) => s.phone == phone).firstOrNull?.photoUrl;
    if (api.hasSession) {
      try {
        // Don't keep the splash up for ever on a bad connection.
        final a = await api.me().timeout(const Duration(seconds: 8));
        if (a == null || !a.active) {
          await api.signOut();
        } else {
          current = a;
          unawaited(_remember(a));
        }
      } catch (_) {
        // Offline or too slow. Their session is still on this phone, so
        // keep them signed in as they were last time — not thrown back to
        // the sign-in page. [recheck] asks the server once it's back.
        final last = await _remembered();
        if (last != null && !last.mustSetPin) current = last;
      }
    }
    // Session ended somewhere else (expired, or the login was turned off).
    _sub = api.changes.listen((s) {
      if (s.event == AuthChangeEvent.signedOut && current != null) {
        current = null;
        accounts = const [];
        notifyListeners();
      }
    });
    ready = true;
    notifyListeners();
    _afterSignIn();
  }

  // ------------------------------------------------------------- Sign in

  /// [secret] is the PIN, or the one-time code the first time.
  Future<void> signIn(String phone, String secret) async {
    current = await api.signIn(phone, secret);
    unawaited(_remember(current!));
    notifyListeners();
    _afterSignIn();
  }

  Future<void> setPin(String pin) async {
    current = await api.setPin(pin, current!.phone);
    unawaited(_remember(current!));
    notifyListeners();
    _afterSignIn();
  }

  /// Lock screen: is this the signed-in person's PIN?
  Future<void> checkPin(String pin) => api.checkPin(current!.phone, pin);

  Future<void> changePin(String oldPin, String newPin) =>
      api.changePin(current!.phone, oldPin, newPin);

  Future<void> signOut() async {
    // Give this device back first, while Supabase still knows who we are,
    // so the next person on a shared tablet doesn't get these alerts.
    await PushService.instance.detach();
    current = null;
    accounts = const [];
    notifyListeners();
    unawaited(_forget());
    await api.signOut();
  }

  /// Back online: make sure the login is still allowed (it may have been
  /// turned off while this phone was offline) and pick up any role change.
  ///
  /// Also signs them back in if the app opened offline before this phone
  /// had remembered them (the session itself was still here).
  Future<void> recheck() async {
    if (needsPin || !api.hasSession) return;
    final wasOut = current == null;
    try {
      final a = await api.me();
      if (a == null || !a.active) {
        if (wasOut) {
          await api.signOut();
        } else {
          await signOut();
        }
        return;
      }
      current = a;
      unawaited(_remember(a));
      notifyListeners();
      if (wasOut) _afterSignIn();
    } catch (_) {
      // Still can't reach the server: try again next time.
    }
  }

  // --------------------------------------------- Last sign-in on this phone

  static const _meKey = 'thanal.me';

  /// Who is signed in, kept on the phone so an offline start can open the
  /// app for them. Only the name, number and role — no records.
  Future<void> _remember(Account a) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
          _meKey,
          jsonEncode({
            'id': a.id,
            'name': a.name,
            'phone': a.phone,
            'role': a.role.key,
            'mustSetPin': a.mustSetPin,
            'createdAt': a.createdAt.toIso8601String(),
          }));
    } catch (_) {}
  }

  /// The person last signed in here — only if it's the same login whose
  /// session is on the phone.
  Future<Account?> _remembered() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_meKey);
      if (raw == null) return null;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      if (m['id'] != api.userId) return null;
      final phone = m['phone'] as String;
      return Account(
        id: m['id'] as String,
        name: m['name'] as String,
        phone: phone,
        role: AuthApi.roleFrom(m['role']),
        mustSetPin: m['mustSetPin'] as bool? ?? false,
        createdAt: DateTime.tryParse(m['createdAt'] as String? ?? '') ??
            DateTime.now(),
        photoUrl: api.photoFor?.call(phone),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _forget() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_meKey);
    } catch (_) {}
  }

  /// Admins see login status on staff profiles, so keep the list handy.
  void _afterSignIn() {
    final me = current;
    if (me != null && !me.mustSetPin) {
      unawaited(PushService.instance.attach()); // this device gets their alerts
    }
    if (me != null && !me.mustSetPin && me.role.managesLogins) {
      loadAccounts().catchError((_) {});
    }
  }

  /// Records who did what (the Super Admin reads it in the activity log).
  void log(String action, [String detail = '']) {
    if (current != null && !needsPin) api.log(action, detail);
  }

  // ---------------------------------------------------------- Admin tools

  Future<void> loadAccounts() async {
    final list = await api.list();
    // People's own profile photos, where the staff list has none.
    final photos = await ProfileApi().photosFor(
        list.where((a) => a.photoUrl == null).map((a) => a.id));
    accounts = [
      for (final a in list)
        photos[a.id] == null ? a : a.copyWith(photoUrl: () => photos[a.id])
    ];
    notifyListeners();
  }

  /// The signed-in person changed their own photo.
  void showMyPhoto(String? url) {
    final me = current;
    if (me == null || me.photoUrl == url) return;
    // A staff-list photo wins only when they have none of their own.
    if (url == null && me.photoUrl != null && !_ownPhoto) return;
    _ownPhoto = url != null;
    current = me.copyWith(photoUrl: () => url);
    accounts = [
      for (final a in accounts)
        a.id == me.id ? a.copyWith(photoUrl: () => url) : a
    ];
    notifyListeners();
  }

  bool _ownPhoto = false;

  Account? accountForPhone(String phone) =>
      accounts.where((a) => a.phone == phone).firstOrNull;

  Account? accountById(String id) =>
      accounts.where((a) => a.id == id).firstOrNull;

  /// Creates a login and returns it with its one-time code.
  Future<(Account, String)> create({
    required String name,
    required String phone,
    required AppRole role,
  }) async {
    final (id, code) = await api.create(name: name, phone: phone, role: role);
    await loadAccounts();
    final a = accountById(id) ??
        Account(
          id: id,
          name: name,
          phone: phone,
          role: role,
          createdAt: DateTime.now(),
          photoUrl: api.photoFor?.call(phone),
        );
    return (a, code);
  }

  Future<String> resetPin(String id) async {
    final code = await api.resetPin(id);
    await loadAccounts();
    return code;
  }

  Future<void> setRole(String id, AppRole role) async {
    await api.setRole(id, role);
    await loadAccounts();
  }

  Future<void> setActive(String id, bool active) async {
    await api.setActive(id, active);
    await loadAccounts();
  }

  Future<List<ActivityEntry>> activity({DateTime? from, DateTime? to}) =>
      api.activity(from: from, to: to);

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
