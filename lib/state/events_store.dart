import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/events/events_api.dart';
import '../data/events/house_event.dart';

/// House events, kept live — a tick on one tablet shows on every other.
class EventsStore extends ChangeNotifier {
  EventsStore({EventsApi? api}) : api = api ?? EventsApi();

  final EventsApi api;
  RealtimeChannel? _live;
  Timer? _debounce;

  List<HouseEvent> events = const [];
  bool loaded = false;
  String? error;

  /// Activity log.
  void Function(String action, [String detail])? audit;

  Future<void> start() async {
    _live ??= api.watch(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 400), load);
    });
    await load();
  }

  void stop() {
    _debounce?.cancel();
    final ch = _live;
    _live = null;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    events = const [];
    loaded = false;
    error = null;
    notifyListeners();
  }

  Future<void> load() async {
    try {
      events = await api.list();
      loaded = true;
      error = null;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  HouseEvent? byId(String? id) =>
      id == null ? null : events.where((e) => e.id == id).firstOrNull;

  /// Still to come or happening now (not cancelled), soonest first.
  List<HouseEvent> upcoming([DateTime? now]) {
    final n = now ?? DateTime.now();
    return [
      for (final e in events)
        if (!e.isPast(n) && e.status != EventStatus.cancelled) e
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  /// Every event (cancelled left out) on [day].
  List<HouseEvent> on(DateTime day) => [
        for (final e in events)
          if (e.status != EventStatus.cancelled &&
              e.day.year == day.year &&
              e.day.month == day.month &&
              e.day.day == day.day)
            e
      ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  /// The next one for Home.
  HouseEvent? next([DateTime? now]) => upcoming(now).firstOrNull;

  /// Over or cancelled, newest first.
  List<HouseEvent> past([DateTime? now]) {
    final n = now ?? DateTime.now();
    return [
      for (final e in events)
        if (e.isPast(n) || e.status == EventStatus.cancelled) e
    ]..sort((a, b) => b.startsAt.compareTo(a.startsAt));
  }

  /// Open checklist items given to [userId] for events still to come.
  List<(HouseEvent, EventTask)> myTasks(String? userId, [DateTime? now]) => [
        if (userId != null)
          for (final e in upcoming(now))
            for (final t in e.tasks)
              if (!t.done && t.assignee == userId) (e, t),
      ];

  Future<String> save(HouseEvent e) async {
    final id = await api.save(e);
    audit?.call(e.isNew ? 'Planned an event' : 'Changed an event', e.title);
    await load();
    return id;
  }

  Future<void> setStatus(HouseEvent e, EventStatus s, String note) async {
    await api.setStatus(e.id, s, note);
    audit?.call(
        s == EventStatus.cancelled
            ? 'Cancelled an event'
            : s == EventStatus.done
                ? 'Marked an event as held'
                : 'Put an event back on',
        e.title);
    await load();
  }

  Future<void> remove(HouseEvent e) async {
    await api.remove(e.id);
    audit?.call('Removed an event', e.title);
    await load();
  }

  Future<void> addTask(HouseEvent e, String title, {String? assignee}) async {
    await api.addTask(e.id, title,
        assignee: assignee, position: e.tasks.length);
    await load();
  }

  Future<void> updateTask(EventTask t, {required String title, String? assignee}) async {
    await api.updateTask(t, title: title, assignee: assignee);
    await load();
  }

  Future<void> removeTask(EventTask t) async {
    await api.removeTask(t.id);
    await load();
  }

  /// Ticks being saved right now — a second tap waits for the first.
  final _ticking = <String>{};

  /// Ticks at once on screen, then saves; undoes the tick if saving fails.
  Future<void> setDone(EventTask t, bool done, {String? me}) async {
    if (!_ticking.add(t.id)) return;
    try {
      await _setDone(t, done, me: me);
    } finally {
      _ticking.remove(t.id);
    }
  }

  Future<void> _setDone(EventTask t, bool done, {String? me}) async {
    final before = events;
    events = [
      for (final e in events)
        e.tasks.any((x) => x.id == t.id)
            ? e.copyWith(tasks: [
                for (final x in e.tasks)
                  x.id == t.id
                      ? EventTask(
                          id: x.id,
                          title: x.title,
                          assignee: x.assignee,
                          position: x.position,
                          doneAt: done ? DateTime.now() : null,
                          doneBy: done ? me : null,
                        )
                      : x
              ])
            : e
    ];
    notifyListeners();
    try {
      await api.setDone(t.id, done);
    } catch (_) {
      events = before;
      notifyListeners();
      rethrow;
    }
  }
}
