import 'package:flutter/foundation.dart';

import '../data/staff/staff.dart';
import '../data/staff/staff_api.dart';

/// Cache over [StaffApi] (Supabase) — the house team, department by
/// department. Loaded after sign-in; cleared on sign-out.
class StaffStore extends ChangeNotifier {
  StaffStore({StaffApi? api}) : api = api ?? StaffApi();

  final StaffApi api;
  final _items = <String, Staff>{};
  bool loaded = false;

  /// Why the last load failed (shown with a "Try again" button).
  String? error;

  Future<void> load() async {
    try {
      final list = await api.list();
      _items
        ..clear()
        ..addEntries(list.map((s) => MapEntry(s.id, s)));
      loaded = true;
      error = null;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  /// Signed out: forget the list on this phone.
  void clear() {
    _items.clear();
    loaded = false;
    error = null;
    notifyListeners();
  }

  List<Staff> get all => _items.values.toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  Staff? byId(String? id) => id == null ? null : _items[id];

  int get total => _items.length;

  int countIn(Department d) =>
      _items.values.where((s) => s.department == d).length;

  Staff? headOf(Department d) =>
      _items.values.where((s) => s.department == d && s.isHead).firstOrNull;

  /// Head first, then by job in the department's order, then by name.
  List<Staff> inDepartment(Department d) {
    int rank(Staff s) {
      final i = d.roles.indexOf(s.role);
      return i < 0 ? 99 : i;
    }

    return _items.values.where((s) => s.department == d).toList()
      ..sort((a, b) {
        if (a.isHead != b.isHead) return a.isHead ? -1 : 1;
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : a.name.compareTo(b.name);
      });
  }

  /// "Nurse" → 20, "Driver" → 3 … biggest first.
  List<MapEntry<String, int>> roleCounts() {
    final m = <String, int>{};
    for (final s in _items.values) {
      m[s.role] = (m[s.role] ?? 0) + 1;
    }
    return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  /// Name, job, department, place or phone digits; optionally one job only.
  List<Staff> search(String q, {String? role}) {
    final t = q.trim().toLowerCase();
    final digits = t.replaceAll(RegExp(r'\D'), '');
    return all.where((s) {
      if (role != null && s.role != role) return false;
      if (t.isEmpty) return true;
      return s.name.toLowerCase().contains(t) ||
          s.role.toLowerCase().contains(t) ||
          s.workPlace.toLowerCase().contains(t) ||
          s.department.label.toLowerCase().contains(t) ||
          (digits.length >= 3 && s.phone.contains(digits));
    }).toList();
  }

  /// Set by AppState: records who did what in the activity log.
  void Function(String action, String detail)? audit;

  Future<Staff> add(Staff s) async {
    final saved = await api.add(s);
    audit?.call('Added staff', '${saved.name} · ${saved.role}');
    _items[saved.id] = saved;
    notifyListeners();
    return saved;
  }

  Future<Staff> update(Staff s) async {
    final saved = await api.update(s);
    audit?.call('Updated staff', '${saved.name} · ${saved.role}');
    _items[saved.id] = saved;
    notifyListeners();
    return saved;
  }

  Future<void> remove(String id) async {
    final name = _items[id]?.name ?? id;
    await api.remove(id);
    audit?.call('Removed staff', name);
    _items.remove(id);
    notifyListeners();
  }
}
