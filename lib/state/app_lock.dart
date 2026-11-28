import 'package:flutter/widgets.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fingerprint (or Face ID) unlock — or, on phones without a fingerprint
/// sensor, the phone's own screen lock (PIN, pattern, face).
///
/// Off until the person turns it on in Profile. When on, the app asks for a
/// fingerprint when it is opened, and again after it has been in the
/// background for [relockAfter]. "Use PIN instead" is always there.
/// The choice is kept per person on this phone.
class AppLock extends ChangeNotifier with WidgetsBindingObserver {
  AppLock() {
    WidgetsBinding.instance.addObserver(this);
  }

  static const relockAfter = Duration(minutes: 5);

  final _auth = LocalAuthentication();
  String? _uid;
  DateTime? _awayAt;

  /// The phone has a fingerprint or a screen lock the app can use.
  bool available = false;

  /// A fingerprint / Face ID is set up (otherwise the phone's screen lock
  /// is used).
  bool hasBiometrics = false;

  /// "Fingerprint" or "Phone lock" — for buttons and messages.
  String get methodName => hasBiometrics ? 'Fingerprint' : 'Phone lock';

  /// This person turned fingerprint unlock on, on this phone.
  bool enabled = false;

  /// The lock screen is showing.
  bool locked = false;

  /// Whose setting has been read — the app waits for this so it never
  /// flashes open before the lock appears.
  String? attachedFor;

  String _key(String uid) => 'fingerprint_unlock_$uid';

  Future<bool> _check() async {
    var supported = false;
    try {
      supported = await _auth.isDeviceSupported();
    } catch (_) {}
    var bio = false;
    if (supported) {
      try {
        bio = await _auth.canCheckBiometrics &&
            (await _auth.getAvailableBiometrics()).isNotEmpty;
      } catch (_) {}
    }
    hasBiometrics = bio;
    return supported;
  }

  /// Called when someone signs in or out. [lockNow] is true when the app
  /// was opened with a saved session (not straight after typing a PIN).
  Future<void> attach(String? uid, {required bool lockNow}) async {
    _uid = uid;
    _awayAt = null;
    if (uid == null) {
      enabled = false;
      locked = false;
      attachedFor = null;
      notifyListeners();
      return;
    }
    available = await _check();
    final prefs = await SharedPreferences.getInstance();
    if (_uid != uid) return; // signed out meanwhile
    enabled = available && (prefs.getBool(_key(uid)) ?? false);
    locked = enabled && lockNow;
    attachedFor = uid;
    notifyListeners();
  }

  /// Shows the system fingerprint prompt. Returns a message to show when
  /// it didn't work, or null (unlocked, or the person just closed it).
  Future<String?> _prompt(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        // Phones without a fingerprint use their screen lock instead.
        biometricOnly: hasBiometrics,
        persistAcrossBackgrounding: true,
      );
      return ok ? '' : null;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.userRequestedFallback ||
        LocalAuthExceptionCode.authInProgress =>
          null,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout =>
          'Too many tries. Use your PIN for now.',
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noCredentialsSet =>
          'This phone has no fingerprint or screen lock set up. Use your PIN.',
        _ => 'Couldn’t check that. Use your PIN instead.',
      };
    } catch (_) {
      return 'Couldn’t check that. Use your PIN instead.';
    }
  }

  /// Returns an error message, or null. Unlocks on success.
  Future<String?> unlock() async {
    final r = await _prompt('Unlock Thanal');
    if (r == '') {
      locked = false;
      notifyListeners();
      return null;
    }
    return r;
  }

  /// After the PIN was checked on the lock screen.
  void unlockedWithPin() {
    locked = false;
    notifyListeners();
  }

  /// Turning it on asks for the fingerprint once, so we know it works.
  /// Returns an error message, or null.
  Future<String?> setEnabled(bool on) async {
    final uid = _uid;
    if (uid == null) return 'Please sign in again.';
    if (on) {
      available = await _check();
      if (!available) {
        return 'Set up a fingerprint or a screen lock (PIN or pattern) in your phone’s settings first.';
      }
      final r = await _prompt('Turn on quick unlock for Thanal');
      if (r != '') return r ?? 'Quick unlock wasn’t turned on.';
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(uid), on);
    enabled = on;
    notifyListeners();
    return null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _awayAt ??= DateTime.now();
      case AppLifecycleState.resumed:
        final away = _awayAt;
        _awayAt = null;
        if (enabled &&
            !locked &&
            away != null &&
            DateTime.now().difference(away) >= relockAfter) {
          locked = true;
          notifyListeners();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
