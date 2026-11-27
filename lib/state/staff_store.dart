import 'package:flutter/foundation.dart';

import '../data/staff/staff.dart';
import '../data/staff/staff_api.dart';

/// Cache over [StaffApi] — the house team, department by department.
class StaffStore extends ChangeNotifier {
  StaffStore({StaffApi? api}) : api = api ?? StaffApi();

  final StaffApi api;
  final _items = <String, Staff>{};
  bool loaded = false;

  Future<void> load() async {
    final list = await api.list();
    _items
      ..clear()
      ..addEntries(list.map((s) => MapEntry(s.id, s)));
    loaded = true;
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

  Future<Staff> add(Staff s) async {
    final saved = await api.add(s);
    _items[saved.id] = saved;
    notifyListeners();
    return saved;
  }

  Future<Staff> update(Staff s) async {
    final saved = await api.update(s);
    _items[saved.id] = saved;
    notifyListeners();
    return saved;
  }

  Future<void> remove(String id) async {
    await api.remove(id);
    _items.remove(id);
    notifyListeners();
  }
}
