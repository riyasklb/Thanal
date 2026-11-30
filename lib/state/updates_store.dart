import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/models.dart';
import '../data/updates/updates_api.dart';

/// Latest updates, kept live — a new post shows on every tablet's Home.
class UpdatesStore extends ChangeNotifier {
  UpdatesStore({UpdatesApi? api}) : api = api ?? UpdatesApi();

  final UpdatesApi api;
  RealtimeChannel? _live;
  Timer? _debounce;

  /// Pinned first, then newest.
  List<HouseUpdate> updates = const [];
  bool loaded = false;
  String? error;

  /// Activity log.
  void Function(String action, [String detail])? audit;

  HouseUpdate? get latest => updates.firstOrNull;

  HouseUpdate? byId(String? id) =>
      id == null ? null : updates.where((u) => u.id == id).firstOrNull;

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
    updates = const [];
    loaded = false;
    error = null;
    notifyListeners();
  }

  Future<void> load() async {
    try {
      updates = await api.list();
      loaded = true;
      error = null;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  Future<void> save(HouseUpdate u) async {
    await api.save(u);
    audit?.call(u.id.isEmpty ? 'Posted an update' : 'Changed an update', u.title);
    await load();
  }

  Future<void> remove(HouseUpdate u) async {
    await api.remove(u.id);
    audit?.call('Removed an update', u.title);
    await load();
  }
}
