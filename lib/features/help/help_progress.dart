import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What this person has read in the Help Centre, on this device: guides
/// read (ticks "Start here"), the last few opened, and 👍 / 👎 answers.
/// Storage errors never get in the way — help still works.
class HelpProgress extends ChangeNotifier {
  HelpProgress._();
  static final instance = HelpProgress._();

  String? _who;
  final Set<String> _read = {};
  final List<String> _recent = [];
  final Map<String, bool> _votes = {};

  bool hasRead(String id) => _read.contains(id);
  List<String> get recent => List.unmodifiable(_recent);
  bool? vote(String id) => _votes[id];

  String _k(String what) => 'thanal.help.$what.$_who';

  Future<void> load(String accountId) async {
    if (_who == accountId) return;
    _who = accountId;
    _read.clear();
    _recent.clear();
    _votes.clear();
    try {
      final p = await SharedPreferences.getInstance();
      _read.addAll(p.getStringList(_k('read')) ?? const []);
      _recent.addAll(p.getStringList(_k('recent')) ?? const []);
      for (final v in p.getStringList(_k('votes')) ?? const <String>[]) {
        final i = v.lastIndexOf(':');
        if (i > 0) _votes[v.substring(0, i)] = v.substring(i + 1) == '1';
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> opened(String id) async {
    _read.add(id);
    _recent
      ..remove(id)
      ..insert(0, id);
    if (_recent.length > 4) _recent.removeRange(4, _recent.length);
    notifyListeners();
    await _save();
  }

  Future<void> setVote(String id, bool helpful) async {
    _votes[id] = helpful;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    if (_who == null) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_k('read'), _read.toList());
      await p.setStringList(_k('recent'), _recent);
      await p.setStringList(_k('votes'),
          [for (final e in _votes.entries) '${e.key}:${e.value ? 1 : 0}']);
    } catch (_) {}
  }
}
