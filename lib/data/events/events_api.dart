import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import '../models.dart';
import 'house_event.dart';

/// House events and their checklists (`public.house_events`,
/// `public.event_tasks`). Who made or ticked what is stamped by the database.
class EventsApi {
  EventsApi({SupabaseClient? client}) : _client = client;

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
            'Only the person who planned it, the person in charge or a manager can change this.');
      }
      if (e.code == '23514') {
        throw ApiException('Check the title, times and numbers.');
      }
    }
    throw ApiException(fallback);
  }

  static String _snake(String camel) => camel.replaceAllMapped(
      RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  static DateTime? _t(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();

  HouseEvent _event(Map<String, dynamic> r) {
    final tasks = [
      for (final t in (r['event_tasks'] as List? ?? const []).cast<Map<String, dynamic>>())
        EventTask(
          id: t['id'] as String,
          title: t['title'] as String,
          assignee: t['assignee'] as String?,
          position: (t['position'] as num?)?.toInt() ?? 0,
          doneAt: _t(t['done_at']),
          doneBy: t['done_by'] as String?,
        ),
    ]..sort((a, b) => a.position.compareTo(b.position));
    return HouseEvent(
      id: r['id'] as String,
      title: r['title'] as String,
      kind: EventType.from(r['kind']),
      startsAt: _t(r['starts_at'])!,
      endsAt: _t(r['ends_at']),
      allDay: r['all_day'] as bool? ?? false,
      place: r['place'] as String? ?? '',
      forCareTypes: {
        for (final c in (r['for_care_types'] as List? ?? const []))
          ...CareType.values.where((t) => _snake(t.name) == c),
      },
      inCharge: r['in_charge'] as String?,
      guests: r['guests'] as String? ?? '',
      expectedGuests: (r['expected_guests'] as num?)?.toInt() ?? 0,
      sponsor: r['sponsor'] as String? ?? '',
      notes: r['notes'] as String? ?? '',
      status: EventStatus.from(r['status']),
      statusNote: r['status_note'] as String? ?? '',
      tasks: tasks,
      createdBy: r['created_by'] as String?,
      createdAt: _t(r['created_at']),
      updatedBy: r['updated_by'] as String?,
      updatedAt: _t(r['updated_at']),
    );
  }

  /// Events from 6 months ago onwards (the past ones for "how it went").
  Future<List<HouseEvent>> list() async {
    try {
      final from = DateTime.now().subtract(const Duration(days: 183));
      final rows = await _db
          .from('house_events')
          .select('*, event_tasks(*)')
          .gte('starts_at', from.toUtc().toIso8601String())
          // Note: in supabase-dart `order` is newest-first unless told.
          .order('starts_at', ascending: true);
      return [for (final r in (rows as List).cast<Map<String, dynamic>>()) _event(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load events.');
    }
  }

  Map<String, dynamic> _row(HouseEvent e) => {
        'title': e.title.trim(),
        'kind': e.kind.db,
        'starts_at': e.startsAt.toUtc().toIso8601String(),
        'ends_at': e.allDay ? null : e.endsAt?.toUtc().toIso8601String(),
        'all_day': e.allDay,
        'place': e.place.trim(),
        'for_care_types': [for (final c in e.forCareTypes) _snake(c.name)],
        'in_charge': e.inCharge,
        'guests': e.guests.trim(),
        'expected_guests': e.expectedGuests,
        'sponsor': e.sponsor.trim(),
        'notes': e.notes.trim(),
        'status': e.status.name,
        'status_note': e.statusNote.trim(),
      };

  /// Adds or updates the event. New tasks (no id) are added with it.
  Future<String> save(HouseEvent e) async {
    try {
      final String id;
      if (e.isNew) {
        final r = await _db
            .from('house_events')
            .insert(_row(e))
            .select('id')
            .single();
        id = r['id'] as String;
        final tasks = [
          for (final (i, t) in e.tasks.indexed)
            {'event_id': id, 'title': t.title, 'assignee': t.assignee, 'position': i},
        ];
        if (tasks.isNotEmpty) await _db.from('event_tasks').insert(tasks);
      } else {
        id = e.id;
        await _db.from('house_events').update(_row(e)).eq('id', id);
      }
      return id;
    } catch (err) {
      _fail(err, 'Couldn’t save the event.');
    }
  }

  Future<void> setStatus(String id, EventStatus status, String note) async {
    try {
      await _db
          .from('house_events')
          .update({'status': status.name, 'status_note': note.trim()}).eq('id', id);
    } catch (e) {
      _fail(e, 'Couldn’t update the event.');
    }
  }

  Future<void> remove(String id) async {
    try {
      await _db.from('house_events').delete().eq('id', id);
    } catch (e) {
      _fail(e, 'Couldn’t remove the event.');
    }
  }

  Future<void> addTask(String eventId, String title,
      {String? assignee, int position = 0}) async {
    try {
      await _db.from('event_tasks').insert({
        'event_id': eventId,
        'title': title.trim(),
        'assignee': assignee,
        'position': position,
      });
    } catch (e) {
      _fail(e, 'Couldn’t add that.');
    }
  }

  Future<void> updateTask(EventTask t, {required String title, String? assignee}) async {
    try {
      await _db
          .from('event_tasks')
          .update({'title': title.trim(), 'assignee': assignee}).eq('id', t.id);
    } catch (e) {
      _fail(e, 'Couldn’t change that.');
    }
  }

  /// Ticks or unticks — the database records who and when.
  Future<void> setDone(String taskId, bool done) async {
    try {
      await _db.from('event_tasks').update({
        'done_at': done ? DateTime.now().toUtc().toIso8601String() : null,
      }).eq('id', taskId);
    } catch (e) {
      _fail(e, 'Couldn’t tick that off.');
    }
  }

  Future<void> removeTask(String taskId) async {
    try {
      await _db.from('event_tasks').delete().eq('id', taskId);
    } catch (e) {
      _fail(e, 'Couldn’t remove that.');
    }
  }

  RealtimeChannel watch(void Function() onChange) {
    final ch = _db.channel('house-events');
    for (final table in ['house_events', 'event_tasks']) {
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => onChange(),
      );
    }
    return ch..subscribe();
  }

  Future<void> unwatch(RealtimeChannel ch) => _db.removeChannel(ch);
}
