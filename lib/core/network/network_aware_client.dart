import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'network_status.dart';

/// Wraps every Supabase request (database, sign-in, storage, functions):
///
/// * tells [NetworkStatus] whether the server answered, so the offline
///   banner appears and disappears on its own;
/// * gives up on a request that gets no answer in time, instead of leaving
///   a spinner going for minutes on a bad connection. The error reads like
///   any other network error, so screens show "Can't reach the server".
class NetworkAwareClient extends http.BaseClient {
  NetworkAwareClient([http.Client? inner]) : _inner = inner ?? http.Client();

  final http.Client _inner;

  /// Reading is quick; saving can carry a form; uploads carry photos.
  static Duration _limitFor(http.BaseRequest r) {
    if (r.url.path.contains('/storage/v1/object') && r.method != 'GET') {
      return const Duration(minutes: 3);
    }
    if (r.method == 'GET' || r.method == 'HEAD') {
      return const Duration(seconds: 25);
    }
    return const Duration(seconds: 45);
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    try {
      final res = await _inner.send(request).timeout(_limitFor(request));
      NetworkStatus.instance.reportSuccess();
      return res;
    } on TimeoutException {
      NetworkStatus.instance.reportFailure();
      throw http.ClientException(
          'No answer from the server — the connection is too slow.',
          request.url);
    } on SocketException {
      NetworkStatus.instance.reportFailure();
      rethrow;
    } on HandshakeException {
      NetworkStatus.instance.reportFailure();
      rethrow;
    } on http.ClientException {
      NetworkStatus.instance.reportFailure();
      rethrow;
    }
  }

  @override
  void close() => _inner.close();
}
