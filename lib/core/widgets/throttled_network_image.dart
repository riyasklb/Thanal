import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A network image that queues requests (a few at a time) and retries with
/// back-off. The illustrated-avatar service rate-limits bursts, so a plain
/// [NetworkImage] for a list of 15 residents drops several of them.
@immutable
class ThrottledNetworkImage extends ImageProvider<ThrottledNetworkImage> {
  const ThrottledNetworkImage(this.url);

  final String url;

  static const _maxParallel = 3;
  static const _maxAttempts = 5;
  static int _running = 0;

  /// Raw bytes per URL, so the same portrait at different sizes
  /// (list tile, profile header) is downloaded once.
  static final _bytes = <String, Future<Uint8List>>{};
  static final _queue = <Completer<void>>[];
  static final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);

  static Future<void> _acquire() async {
    if (_running < _maxParallel) {
      _running++;
      return;
    }
    final c = Completer<void>();
    _queue.add(c);
    await c.future;
  }

  static void _release() {
    if (_queue.isNotEmpty) {
      _queue.removeAt(0).complete();
    } else {
      _running--;
    }
  }

  @override
  Future<ThrottledNetworkImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
      ThrottledNetworkImage key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _load(decode),
      scale: 1,
      debugLabel: url,
    );
  }

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final pending = _bytes[url] ??= _fetch();
    try {
      final bytes = await pending;
      return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } catch (_) {
      _bytes.remove(url); // allow a later retry
      rethrow;
    }
  }

  Future<Uint8List> _fetch() async {
    Object? lastError;
    for (var attempt = 1; attempt <= _maxAttempts; attempt++) {
      await _acquire();
      try {
        final request = await _client.getUrl(Uri.parse(url));
        final response = await request.close();
        if (response.statusCode == HttpStatus.ok) {
          final bytes = await consolidateHttpClientResponseBytes(response);
          if (bytes.isNotEmpty) return bytes;
        } else {
          await response.drain<void>();
          lastError = HttpException('HTTP ${response.statusCode}');
        }
      } catch (e) {
        lastError = e;
      } finally {
        _release();
      }
      await Future<void>.delayed(Duration(milliseconds: 700 * attempt));
    }
    throw lastError ?? StateError('Could not load $url');
  }

  @override
  bool operator ==(Object other) =>
      other is ThrottledNetworkImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}
