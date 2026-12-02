import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import 'account.dart';
import 'app_role.dart';

/// Logins on Supabase.
///
/// * A person signs in with their mobile number and a 6-digit PIN. In
///   Supabase Auth they are `<mobile>@login.thanal.app` and the PIN is their
///   password (stored hashed by Supabase).
/// * New logins and PIN resets come from the `admin-users` Edge Function,
///   which returns a one-time code. The person signs in with that code once
///   and then chooses their own PIN.
/// * Who sees what is enforced by the database (row level security); this
///   class only talks to it.
class AuthApi {
  AuthApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  /// Photo for a login, looked up in the staff list by phone.
  String? Function(String phone)? photoFor;

  static const maxTries = 5;
  static const lockFor = Duration(minutes: 5);
  final _fails = <String, (int, DateTime?)>{};

  static String emailFor(String phone) => '$phone@login.thanal.app';

  static AppRole roleFrom(Object? key) => AppRole.values
      .firstWhere((r) => r.key == key, orElse: () => AppRole.staff);

  static String? weakPin(String pin, String phone) {
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) return 'PIN should be 6 digits.';
    if (pin.split('').toSet().length == 1) return 'Too easy — all the same digit.';
    const up = '0123456789012';
    const down = '9876543210987';
    if (up.contains(pin) || down.contains(pin)) {
      return 'Too easy — numbers in a row.';
    }
    if (phone.endsWith(pin)) return 'Don’t use your mobile number.';
    return null;
  }

  // ------------------------------------------------------------- Helpers

  static const _offline =
      'Can’t reach the server. Check the internet and try again.';

  static bool _isOffline(Object e) {
    if (e is AuthRetryableFetchException || e is FunctionsFetchException) {
      return true;
    }
    final s = e.toString();
    return s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException');
  }

  Never _fail(Object e,
      [String fallback = 'Something went wrong. Please try again.']) {
    if (e is ApiException) throw e;
    if (_isOffline(e)) throw ApiException(_offline);
    throw ApiException(fallback);
  }

  DateTime? _date(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();

  Account _account(Map<String, dynamic> row) {
    final phone = row['phone'] as String;
    return Account(
      id: row['user_id'] as String,
      name: row['display_name'] as String,
      phone: phone,
      role: roleFrom(row['role']),
      active: row['active'] as bool? ?? true,
      mustSetPin: row['must_set_pin'] as bool? ?? false,
      createdBy: row['created_by'] as String?,
      createdAt: _date(row['created_at']) ?? DateTime.now(),
      lastSignIn: _date(row['last_sign_in']),
      photoUrl: photoFor?.call(phone),
    );
  }

  // ------------------------------------------------------------- Session

  bool get hasSession => _db.auth.currentSession != null;

  /// The signed-in user's id (kept on the phone with the session).
  String? get userId => _db.auth.currentUser?.id;

  /// Fires when the session ends elsewhere (expired, turned off).
  Stream<AuthState> get changes => _db.auth.onAuthStateChange;

  /// The signed-in person's own login row, or null if they have none.
  Future<Account?> me() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return null;
    try {
      final row =
          await _db.from('logins').select().eq('user_id', uid).maybeSingle();
      return row == null ? null : _account(row);
    } catch (e) {
      _fail(e);
    }
  }

  void _checkLock(String phone) {
    final (_, until) = _fails[phone] ?? (0, null);
    if (until != null && DateTime.now().isBefore(until)) {
      final mins = until.difference(DateTime.now()).inMinutes + 1;
      throw ApiException(
          'Too many wrong tries. Please wait $mins min or ask your manager to reset your PIN.');
    }
  }

  Never _wrong(String phone) {
    final (n, _) = _fails[phone] ?? (0, null);
    final fails = n + 1;
    if (fails >= maxTries) {
      _fails[phone] = (0, DateTime.now().add(lockFor));
      throw ApiException(
          'Too many wrong tries. Locked for ${lockFor.inMinutes} minutes.');
    }
    _fails[phone] = (fails, null);
    final left = maxTries - fails;
    throw ApiException(
        'Wrong mobile number or PIN. $left ${left == 1 ? 'try' : 'tries'} left.');
  }

  /// [secret] is their PIN — or, the first time, the one-time code.
  Future<Account> signIn(String phone, String secret) async {
    if (phone.length != 10) {
      throw ApiException('Mobile number should be 10 digits.');
    }
    _checkLock(phone);
    try {
      await _db.auth
          .signInWithPassword(email: emailFor(phone), password: secret);
    } on AuthException catch (e) {
      if (_isOffline(e)) throw ApiException(_offline);
      if (e.code == 'user_banned') {
        throw ApiException(
            'Your login is turned off. Please talk to your manager.');
      }
      _wrong(phone);
    } catch (e) {
      _fail(e);
    }
    _fails.remove(phone);

    final a = await me();
    if (a == null || !a.active) {
      await signOut();
      throw ApiException(a == null
          ? 'This number doesn’t have a login yet. Ask your manager to add you.'
          : 'Your login is turned off. Please talk to your manager.');
    }
    if (!a.mustSetPin) {
      // Not essential — just keeps "last signed in" fresh for admins.
      _db.rpc('touch_sign_in').then((_) {}).catchError((_) {});
    }
    return a;
  }

  /// After signing in with a one-time code: their own PIN from now on.
  Future<Account> setPin(String pin, String phone) async {
    final weak = weakPin(pin, phone);
    if (weak != null) throw ApiException(weak);
    try {
      await _db.auth.updateUser(UserAttributes(password: pin));
      await _db.rpc('finish_pin_setup');
    } on AuthException catch (e) {
      if (e.code == 'same_password') {
        throw ApiException('Choose a PIN that isn’t the one-time code.');
      }
      _fail(e, 'Couldn’t save your PIN. Please try again.');
    } catch (e) {
      _fail(e, 'Couldn’t save your PIN. Please try again.');
    }
    final a = await me();
    if (a == null) throw ApiException('Please sign in again.');
    log('Set their PIN', 'First sign-in');
    return a;
  }

  /// Lock screen: checks the PIN (counts wrong tries like sign-in does).
  Future<void> checkPin(String phone, String pin) async {
    _checkLock(phone);
    try {
      await _db.auth.signInWithPassword(email: emailFor(phone), password: pin);
    } on AuthException catch (e) {
      if (_isOffline(e)) throw ApiException(_offline);
      if (e.code == 'user_banned') {
        throw ApiException(
            'Your login is turned off. Please talk to your manager.');
      }
      final (n, _) = _fails[phone] ?? (0, null);
      final fails = n + 1;
      if (fails >= maxTries) {
        _fails[phone] = (0, DateTime.now().add(lockFor));
        throw ApiException(
            'Too many wrong tries. Locked for ${lockFor.inMinutes} minutes.');
      }
      _fails[phone] = (fails, null);
      final left = maxTries - fails;
      throw ApiException('Wrong PIN. $left ${left == 1 ? 'try' : 'tries'} left.');
    } catch (e) {
      _fail(e);
    }
    _fails.remove(phone);
  }

  Future<void> changePin(String phone, String oldPin, String newPin) async {
    final weak = weakPin(newPin, phone);
    if (weak != null) throw ApiException(weak);
    if (oldPin == newPin) throw ApiException('Choose a different PIN.');
    try {
      // Re-check the current PIN before changing it.
      await _db.auth
          .signInWithPassword(email: emailFor(phone), password: oldPin);
    } on AuthException catch (e) {
      if (_isOffline(e)) throw ApiException(_offline);
      throw ApiException('Your current PIN is wrong.');
    }
    try {
      await _db.auth.updateUser(UserAttributes(password: newPin));
    } catch (e) {
      _fail(e, 'Couldn’t change your PIN. Please try again.');
    }
    log('Changed their PIN', '');
  }

  Future<void> signOut() async {
    try {
      await _db.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Signing out on this phone never needs the network to succeed.
    }
  }

  // ------------------------------------------------------- Admin actions

  Future<List<Account>> list() async {
    try {
      final rows = await _db.from('logins').select().order('display_name', ascending: true);
      return [for (final r in rows) _account(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load the logins.');
    }
  }

  /// Calls the admin-users Edge Function; it checks the caller's role.
  Future<Map<String, dynamic>> _admin(Map<String, dynamic> body) async {
    try {
      final res = await _db.functions.invoke('admin-users', body: body);
      final data = res.data;
      return data is Map<String, dynamic> ? data : const {};
    } on FunctionException catch (e) {
      if (_isOffline(e)) throw ApiException(_offline);
      final d = e.details;
      final msg = d is Map ? d['error'] : null;
      throw ApiException(msg is String && msg.isNotEmpty
          ? msg
          : 'Something went wrong. Please try again.');
    } catch (e) {
      _fail(e);
    }
  }

  /// Returns the new login's id and its one-time code.
  Future<(String, String)> create({
    required String name,
    required String phone,
    required AppRole role,
  }) async {
    if (name.trim().length < 2) throw ApiException('Please add their name.');
    if (phone.length != 10) {
      throw ApiException('Mobile number should be 10 digits.');
    }
    final r = await _admin({
      'action': 'create',
      'name': name.trim(),
      'phone': phone,
      'role': role.key,
    });
    return (r['userId'] as String, r['code'] as String);
  }

  Future<String> resetPin(String userId) async {
    final r = await _admin({'action': 'reset_pin', 'userId': userId});
    return r['code'] as String;
  }

  Future<void> setRole(String userId, AppRole role) =>
      _admin({'action': 'set_role', 'userId': userId, 'role': role.key});

  Future<void> setActive(String userId, bool active) =>
      _admin({'action': 'set_active', 'userId': userId, 'active': active});

  // -------------------------------------------------------- Activity log

  /// Who did what. The database stamps the name and role; never blocks.
  void log(String action, String detail) {
    if (!hasSession) return;
    _db
        .from('activity_log')
        .insert({
          'action': action.length > 80 ? action.substring(0, 80) : action,
          'detail': detail.length > 300 ? detail.substring(0, 300) : detail,
        })
        .then((_) {})
        .catchError((_) {});
  }

  /// Newest first. [from] / [to] narrow it to a period (to is exclusive).
  Future<List<ActivityEntry>> activity(
      {DateTime? from, DateTime? to, int limit = 1500}) async {
    try {
      var q = _db.from('activity_log').select();
      if (from != null) q = q.gte('at', from.toUtc().toIso8601String());
      if (to != null) q = q.lt('at', to.toUtc().toIso8601String());
      final rows = await q.order('at', ascending: false).limit(limit);
      return [
        for (final r in rows)
          ActivityEntry(
            id: (r['id'] as num?)?.toInt(),
            actorId: r['actor'] as String?,
            at: (_date(r['at']) ?? DateTime.now()).toLocal(),
            actorName: (r['actor_name'] as String?)?.isNotEmpty == true
                ? r['actor_name'] as String
                : 'System',
            actorRole:
                r['actor_role'] == null ? null : roleFrom(r['actor_role']),
            action: r['action'] as String,
            detail: r['detail'] as String? ?? '',
          ),
      ];
    } catch (e) {
      _fail(e, 'Couldn’t load the activity log.');
    }
  }

  /// Calls [onChange] when someone does something (Super Admin only —
  /// the table's read rule applies to live updates too).
  RealtimeChannel watchActivity(void Function() onChange) {
    final ch = _db.channel('activity-log');
    ch.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'activity_log',
      callback: (_) => onChange(),
    );
    return ch..subscribe();
  }

  Future<void> unwatch(RealtimeChannel ch) => _db.removeChannel(ch);
}
