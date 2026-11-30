import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/models.dart';
import '../data/rooms/room.dart';
import '../data/rooms/rooms_api.dart';

/// Rooms & beds: the house's rooms, kept live. Who sleeps where comes from
/// the residents (room_id / bed_no); [BedBoard] puts the two together.
class RoomsStore extends ChangeNotifier {
  RoomsStore({RoomsApi? api}) : api = api ?? RoomsApi();

  final RoomsApi api;
  RealtimeChannel? _live;
  Timer? _debounce;

  List<Room> rooms = const [];
  bool loaded = false;
  String? error;

  /// Activity log.
  void Function(String action, [String detail])? audit;

  /// Residents' database ids (moves are made by id).
  String Function(String registerNo)? dbIdOf;

  /// Reload residents after a move, so their labels and beds update.
  Future<void> Function()? onResidentsChanged;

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
    rooms = const [];
    loaded = false;
    error = null;
    notifyListeners();
  }

  Future<void> load() async {
    try {
      rooms = await api.list();
      loaded = true;
      error = null;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  Room? byId(String? id) =>
      id == null ? null : rooms.where((r) => r.id == id).firstOrNull;

  /// Building / wing names already in use, for quick picking.
  List<String> get blocks {
    final seen = <String>{};
    return [
      for (final r in rooms)
        if (r.block.trim().isNotEmpty && seen.add(r.block.trim())) r.block.trim()
    ];
  }

  Future<Room> save(Room room) async {
    final saved = await api.save(room);
    audit?.call(room.id.isEmpty ? 'Added a room' : 'Changed a room', saved.label);
    await load();
    return saved;
  }

  Future<void> addMany(List<Room> list) async {
    await api.addMany(list);
    audit?.call('Added rooms', '${list.length} · ${list.first.label} …');
    await load();
  }

  Future<void> delete(Room room) async {
    await api.delete(room.id);
    audit?.call('Removed a room', room.label);
    await load();
  }

  Future<Room> setClosed(Room room, bool closed, [String reason = '']) =>
      save(room.copyWith(closed: closed, closedReason: reason));

  /// Give [resident] a bed in [room] (or move them there).
  Future<String> move(Resident resident, Room room,
      {int? bed, String reason = ''}) async {
    final label = await api.move(dbIdOf!(resident.id), room.id,
        bed: bed, reason: reason);
    audit?.call(resident.roomId == null ? 'Gave a bed' : 'Moved room',
        '${resident.displayName} → $label');
    await onResidentsChanged?.call();
    return label;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final ch = _live;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    super.dispose();
  }
}
