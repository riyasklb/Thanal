import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import '../models.dart';

/// Latest updates (`public.house_updates`). Who posted or changed one is
/// stamped by the database.
class UpdatesApi {
  UpdatesApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  Never _fail(Object e, String fallback) {
    if (e is ApiException) throw e;
    final s = e.toString();
    if (s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException')) {
      throw ApiException(
          'Can’t reach the server. Check the internet and try again.');
    }
    if (e is PostgrestException) {
      if (e.code == 'P0001') throw ApiException(e.message);
      if (e.code == '42501') {
        throw ApiException(
            'Only the person who posted it, or a manager, can change this.');
      }
      if (e.code == '23514') {
        throw ApiException('Add a title and a few words.');
      }
    }
    throw ApiException(fallback);
  }

  static DateTime? _t(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();

  /// Pinned first, then newest. The last 100 are plenty for Home and the list.
  Future<List<HouseUpdate>> list() async {
    try {
      final rows = await _db
          .from('house_updates')
          .select()
          .order('pinned', ascending: false)
          .order('created_at', ascending: false)
          .limit(100);
      return [
        for (final r in (rows as List).cast<Map<String, dynamic>>())
          HouseUpdate(
            id: r['id'] as String,
            title: r['title'] as String,
            body: r['body'] as String,
            at: _t(r['created_at'])!,
            kind: UpdateKind.from(r['kind']),
            pinned: r['pinned'] as bool? ?? false,
            by: r['created_by'] as String?,
            updatedBy: r['updated_by'] as String?,
            updatedAt: _t(r['updated_at']),
          ),
      ];
    } catch (e) {
      _fail(e, 'Couldn’t load the updates.');
    }
  }

  Future<void> save(HouseUpdate u) async {
    final row = {
      'title': u.title.trim(),
      'body': u.body.trim(),
      'kind': u.kind.name,
      'pinned': u.pinned,
    };
    try {
      if (u.id.isEmpty) {
        await _db.from('house_updates').insert(row);
      } else {
        await _db.from('house_updates').update(row).eq('id', u.id);
      }
    } catch (e) {
      _fail(e, 'Couldn’t post the update.');
    }
  }

  Future<void> remove(String id) async {
    try {
      await _db.from('house_updates').delete().eq('id', id);
    } catch (e) {
      _fail(e, 'Couldn’t remove the update.');
    }
  }

  RealtimeChannel watch(void Function() onChange) => _db
      .channel('house-updates')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'house_updates',
        callback: (_) => onChange(),
      )
      .subscribe();

  Future<void> unwatch(RealtimeChannel ch) => _db.removeChannel(ch);
}
