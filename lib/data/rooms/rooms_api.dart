import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import 'room.dart';

/// Rooms & beds in Supabase. The rules (no overfilling, men and women
/// apart, closed rooms…) are enforced by the database; its messages are
/// written for staff and passed on as they are.
class RoomsApi {
  RoomsApi({SupabaseClient? client}) : _client = client;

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
      if (e.code == '23505') {
        throw ApiException(
            'There is already a room with this name in this building.');
      }
      if (e.code == '42501') {
        throw ApiException('Your role can’t make this change.');
      }
      if (e.code == '23514') {
        throw ApiException('Please check the number of beds or seats.');
      }
    }
    throw ApiException(fallback);
  }

  Future<List<Room>> list() async {
    try {
      final rows = await _db
          .from('rooms')
          .select()
          .order('floor', nullsFirst: false)
          .order('block', ascending: true)
          .order('name', ascending: true);
      return [for (final r in rows) Room.fromRow(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load the rooms.');
    }
  }

  /// Adds the room, or saves changes to it. Returns the saved room.
  Future<Room> save(Room room) async {
    try {
      final row = room.id.isEmpty
          ? await _db.from('rooms').insert(room.toRow()).select().single()
          : await _db
              .from('rooms')
              .update(room.toRow())
              .eq('id', room.id)
              .select()
              .single();
      return Room.fromRow(row);
    } catch (e) {
      _fail(e, 'Couldn’t save the room. Please try again.');
    }
  }

  /// Several rooms at once (all or none).
  Future<void> addMany(List<Room> rooms) async {
    try {
      await _db.from('rooms').insert([for (final r in rooms) r.toRow()]);
    } catch (e) {
      _fail(e, 'Couldn’t add the rooms. Please try again.');
    }
  }

  Future<void> delete(String id) async {
    try {
      await _db.from('rooms').delete().eq('id', id);
    } catch (e) {
      _fail(e, 'Couldn’t remove the room.');
    }
  }

  /// Give a resident a bed, or move them. [bed] null = first free bed.
  /// Returns the new label, e.g. "First floor · Dormitory 1 · Bed 23".
  Future<String> move(String residentDbId, String roomId,
      {int? bed, String reason = ''}) async {
    try {
      final res = await _db.rpc('move_resident', params: {
        'p_resident': residentDbId,
        'p_room': roomId,
        'p_bed': bed,
        'p_reason': reason,
      });
      return res as String;
    } catch (e) {
      _fail(e, 'Couldn’t move them. Please try again.');
    }
  }

  /// Calls [onChange] when someone adds or changes a room.
  RealtimeChannel watch(void Function() onChange) {
    final ch = _db.channel('rooms')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'rooms',
        callback: (_) => onChange(),
      );
    return ch..subscribe();
  }

  Future<void> unwatch(RealtimeChannel ch) => _db.removeChannel(ch);
}
