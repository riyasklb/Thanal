import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/assets/asset.dart';
import '../data/assets/assets_api.dart';

/// What the home owns, kept live — a problem reported on one tablet shows on
/// every other at once.
class AssetsStore extends ChangeNotifier {
  AssetsStore({AssetsApi? api}) : api = api ?? AssetsApi();

  final AssetsApi api;
  RealtimeChannel? _live;
  Timer? _debounce;

  List<Asset> assets = const [];
  bool loaded = false;
  String? error;

  /// Activity log.
  void Function(String action, [String detail])? audit;

  bool _started = false;

  /// Loads on first use (opening Assets or a room), then stays live.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _live ??= api.watch(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 400), load);
    });
    await load();
  }

  void stop() {
    _started = false;
    _debounce?.cancel();
    final ch = _live;
    _live = null;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    assets = const [];
    loaded = false;
    error = null;
    notifyListeners();
  }

  Future<void> load() async {
    try {
      final fresh = await api.list();
      // Signed photo links change every load: keep the old ones so photos
      // don't flicker.
      final old = {for (final a in assets) a.id: a};
      assets = [
        for (final a in fresh)
          if (a.photoPath != null && old[a.id]?.photoPath == a.photoPath && old[a.id]?.photoUrl != null)
            a.copyWith(photoUrl: old[a.id]!.photoUrl)
          else
            a
      ];
      loaded = true;
      error = null;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  Asset? byId(String? id) => id == null ? null : assets.where((a) => a.id == id).firstOrNull;

  /// In use (not disposed).
  List<Asset> get active => [for (final a in assets) if (!a.disposed) a];

  List<Asset> inRoom(String roomId) =>
      [for (final a in active) if (a.roomId == roomId) a];

  /// Open problems across everything, urgent and oldest first.
  List<AssetIssue> get openIssues {
    final list = [for (final a in assets) ...a.openIssues];
    list.sort((a, b) {
      final u = b.urgency.index.compareTo(a.urgency.index);
      return u != 0 ? u : a.reportedAt.compareTo(b.reportedAt);
    });
    return list;
  }

  /// For the menu badge: problems waiting, urgent ones count the same.
  int get badge => openIssues.length;

  List<Asset> serviceDue([DateTime? now]) {
    final list = [for (final a in active) if (a.serviceDue(now)) a];
    list.sort((a, b) => a.nextServiceOn!.compareTo(b.nextServiceOn!));
    return list;
  }

  /// Problems this person reported that are still being dealt with.
  List<AssetIssue> mine(String? userId) => userId == null
      ? const []
      : [for (final i in openIssues) if (i.reportedBy == userId) i];

  AssetSummary summary([DateTime? now]) {
    final a = active;
    final open = openIssues;
    return AssetSummary(
      things: a.fold(0, (s, x) => s + x.quantity),
      openIssues: open.length,
      urgent: open.where((i) => i.urgency == IssueUrgency.urgent).length,
      serviceDue: a.where((x) => x.serviceDue(now)).length,
      notWorking: a.where((x) => x.condition == AssetCondition.broken).length,
      value: a.fold<num>(0, (s, x) => s + (x.cost ?? 0)),
    );
  }

  /// Places typed before, for the "where" suggestions.
  List<String> get places {
    final seen = <String>{};
    for (final a in assets) {
      if (a.place.trim().isNotEmpty) seen.add(a.place.trim());
    }
    return seen.toList()..sort();
  }

  // ------------------------------------------------------------ Changes

  Future<String> save(Asset a, {XFile? photo, bool removePhoto = false}) async {
    final id = await api.save(a, photo: photo, removePhoto: removePhoto);
    audit?.call(a.isNew ? 'Added an asset' : 'Changed an asset',
        [a.name.trim(), if (a.where.isNotEmpty) a.where].join(' · '));
    await load();
    return id;
  }

  Future<void> setCondition(Asset a, AssetCondition c, {String reason = ''}) async {
    await api.setCondition(a.id, c, reason: reason);
    audit?.call(c == AssetCondition.disposed ? 'Disposed of an asset' : 'Changed an asset',
        '${a.name} (${a.tag}) — ${c.label}${reason.trim().isEmpty ? '' : ': ${reason.trim()}'}');
    await load();
  }

  Future<void> move(Asset a, {String? roomId, String place = ''}) async {
    await api.move(a.id, roomId: roomId, place: place);
    await load();
    audit?.call('Moved an asset', '${a.name} (${a.tag}) → ${byId(a.id)?.where ?? place}');
  }

  Future<void> remove(Asset a) async {
    await api.remove(a);
    audit?.call('Removed an asset', '${a.name} (${a.tag})');
    await load();
  }

  Future<void> report(Asset a,
      {required String problem, required IssueUrgency urgency, XFile? photo}) async {
    await api.report(a.id, problem: problem, urgency: urgency, photo: photo);
    audit?.call('Reported a problem',
        '${a.name} (${a.tag})${urgency == IssueUrgency.urgent ? ' — urgent' : ''}');
    await load();
  }

  Future<void> updateIssue(Asset a, AssetIssue i,
      {required IssueStatus status,
      String assignedTo = '',
      num? cost,
      String note = '',
      IssueUrgency? urgency}) async {
    await api.updateIssue(i,
        status: status, assignedTo: assignedTo, cost: cost, note: note, urgency: urgency);
    if (status != i.status) {
      audit?.call(
          switch (status) {
            IssueStatus.fixed => 'Fixed a problem',
            IssueStatus.cantFix => 'Closed a problem (can’t fix)',
            IssueStatus.inProgress => 'Started on a problem',
            IssueStatus.open => 'Reopened a problem',
          },
          '${a.name} (${a.tag})');
    }
    await load();
  }

  Future<void> removeIssue(Asset a, AssetIssue i) async {
    await api.removeIssue(i);
    audit?.call('Took back a problem report', '${a.name} (${a.tag})');
    await load();
  }

  Future<void> logService(Asset a,
      {required DateTime doneOn,
      required ServiceKind kind,
      String doneBy = '',
      num? cost,
      String note = ''}) async {
    await api.logService(a.id, doneOn: doneOn, kind: kind, doneBy: doneBy, cost: cost, note: note);
    audit?.call('Logged a service', '${a.name} (${a.tag}) — ${kind.label}');
    await load();
  }

  Future<void> removeService(Asset a, AssetService s) async {
    await api.removeService(s);
    audit?.call('Removed a service entry', '${a.name} (${a.tag})');
    await load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final ch = _live;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    super.dispose();
  }
}
