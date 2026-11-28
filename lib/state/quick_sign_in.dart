import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Sign in with a fingerprint (or, on phones without one, the phone's own
/// screen lock) instead of typing the PIN.
///
/// People stay signed in on their phone, so this only matters after they
/// sign out (or are signed out): they type their mobile number, then touch
/// the fingerprint sensor.
///
/// How it works: when someone turns it on (in Profile), their PIN is kept in
/// this phone's encrypted storage. It is only read after the fingerprint /
/// phone lock check passes, and only for that mobile number. If the PIN is
/// changed or reset, the stored copy stops working and is forgotten.
class QuickSignIn extends ChangeNotifier {
  final _auth = LocalAuthentication();
  final _store = const FlutterSecureStorage();

  /// The phone has a fingerprint or a screen lock the app can use.
  bool available = false;

  /// A fingerprint / Face ID is set up (otherwise the screen lock is used).
  bool hasBiometrics = false;

  /// Mobile numbers that can sign in this way on this phone.
  final _on = <String>{};

  String get methodName => hasBiometrics ? 'fingerprint' : 'phone lock';

  static String _key(String phone) => 'thanal_pin_$phone';

  bool isOnFor(String? phone) => phone != null && _on.contains(phone);

  /// Checks the phone and which numbers are set up. Safe to call often.
  Future<void> refresh() async {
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
    available = supported;
    hasBiometrics = bio;
    try {
      final all = await _store.readAll();
      _on
        ..clear()
        ..addAll(all.keys
            .where((k) => k.startsWith('thanal_pin_'))
            .map((k) => k.substring('thanal_pin_'.length)));
    } catch (_) {
      _on.clear();
    }
    notifyListeners();
  }

  /// The system prompt. '' = passed, null = closed by the person,
  /// otherwise a message to show.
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
          'Too many tries. Please type your PIN for now.',
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noCredentialsSet =>
          'This phone has no fingerprint or screen lock set up. Type your PIN.',
        _ => 'Couldn’t check that. Please type your PIN.',
      };
    } catch (_) {
      return 'Couldn’t check that. Please type your PIN.';
    }
  }

  /// Sign-in: after the check passes, the stored PIN for [phone].
  /// Returns (pin, null) on success, (null, message) on a problem, or
  /// (null, null) if the person closed the prompt.
  Future<(String?, String?)> pinFor(String phone) async {
    final r = await _prompt('Sign in to Thanal');
    if (r != '') return (null, r);
    try {
      final pin = await _store.read(key: _key(phone));
      if (pin == null) {
        await forget(phone);
        return (null, 'Please type your PIN.');
      }
      return (pin, null);
    } catch (_) {
      await forget(phone);
      return (null, 'Please type your PIN.');
    }
  }

  /// Turning it on: confirm with the fingerprint / phone lock first.
  /// Returns an error message, or null.
  Future<String?> confirmOwner() async {
    await refresh();
    if (!available) {
      return 'Set up a fingerprint or a screen lock (PIN or pattern) in your phone’s settings first.';
    }
    final r = await _prompt('Use your $methodName to sign in to Thanal');
    return r == '' ? null : (r ?? 'Not turned on.');
  }

  /// Keeps [pin] for [phone] (after it has been checked).
  Future<void> remember(String phone, String pin) async {
    await _store.write(key: _key(phone), value: pin);
    _on.add(phone);
    notifyListeners();
  }

  /// Keeps the stored copy current when the PIN changes.
  Future<void> update(String phone, String pin) async {
    if (_on.contains(phone)) await remember(phone, pin);
  }

  Future<void> forget(String phone) async {
    try {
      await _store.delete(key: _key(phone));
    } catch (_) {}
    _on.remove(phone);
    notifyListeners();
  }
}
