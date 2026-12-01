import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../config/supabase_config.dart';

/// Is Thanal able to reach its server right now?
///
/// Two signals feed it:
/// * the phone's own network state (Wi-Fi / mobile data on or off), and
/// * every real request the app makes ([NetworkAwareClient] reports each
///   success and each network failure).
///
/// Wi-Fi being "on" doesn't mean the internet works (a router with no
/// connection, a captive portal), so when in doubt it asks the server
/// directly — a tiny health check — and keeps asking, with growing gaps,
/// until the server answers.
class NetworkStatus extends ChangeNotifier with WidgetsBindingObserver {
  NetworkStatus._();
  static final instance = NetworkStatus._();

  bool _online = true;
  bool get online => _online;

  /// When the connection was lost (null while online).
  DateTime? offlineSince;

  /// True while a health check is on its way.
  bool checking = false;

  final _backOnline = <VoidCallback>[];
  StreamSubscription<List<ConnectivityResult>>? _conn;
  Timer? _retry;
  int _tries = 0;

  /// A plain client: the health check must not go through the app's
  /// reporting client (it would report on itself).
  final _http = http.Client();

  /// Run [f] every time the connection comes back (to refresh data).
  void onBackOnline(VoidCallback f) => _backOnline.add(f);
  void removeBackOnline(VoidCallback f) => _backOnline.remove(f);

  void start() {
    if (_conn != null) return;
    WidgetsBinding.instance.addObserver(this);
    final c = Connectivity();
    _conn = c.onConnectivityChanged.listen(_onPhoneNetwork);
    c.checkConnectivity().then(_onPhoneNetwork).catchError((_) {});
  }

  void _onPhoneNetwork(List<ConnectivityResult> r) {
    if (r.isEmpty || r.every((x) => x == ConnectivityResult.none)) {
      _set(false);
    } else if (!_online) {
      // A network is back — but is the internet? Ask the server.
      _tries = 0;
      check();
    }
  }

  /// Back from the background: if we were offline, look again now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_online) check();
  }

  /// A request failed because the network did (not because the server
  /// said no).
  void reportFailure() => _set(false);

  /// A request got an answer from the server.
  void reportSuccess() => _set(true);

  /// Asks the server whether it can be reached. Returns the result.
  Future<bool> check() async {
    if (checking) return _online;
    checking = true;
    notifyListeners();
    var reached = false;
    try {
      await _http.get(
        Uri.parse('${SupabaseConfig.url}/auth/v1/health'),
        headers: {'apikey': SupabaseConfig.publishableKey},
      ).timeout(const Duration(seconds: 6));
      reached = true; // Any answer at all means the internet works.
    } catch (_) {
      reached = false;
    }
    checking = false;
    _set(reached, force: true);
    return reached;
  }

  void _set(bool on, {bool force = false}) {
    if (on == _online) {
      // Still offline: keep the next try that is already waiting.
      if (!on && !(_retry?.isActive ?? false)) _scheduleRetry();
      if (force) notifyListeners(); // "checking" changed
      return;
    }
    _online = on;
    if (on) {
      _retry?.cancel();
      _tries = 0;
      offlineSince = null;
      for (final f in List.of(_backOnline)) {
        f();
      }
    } else {
      offlineSince = DateTime.now();
      _tries = 0;
      _scheduleRetry();
    }
    notifyListeners();
  }

  /// Try again after 3, 5, 8, 13, then every 20 seconds.
  void _scheduleRetry() {
    _retry?.cancel();
    const gaps = [3, 5, 8, 13, 20];
    final secs = gaps[math.min(_tries, gaps.length - 1)];
    _tries++;
    _retry = Timer(Duration(seconds: secs), check);
  }
}
