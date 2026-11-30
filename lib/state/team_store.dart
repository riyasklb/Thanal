import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/auth/app_role.dart';
import '../data/team/team.dart';
import '../data/team/team_api.dart';

/// The team (everyone with a login) and requests between colleagues.
/// Started after sign-in, follows request changes live, cleared on
/// sign-out.
class TeamStore extends ChangeNotifier {
  TeamStore({TeamApi? api}) : api = api ?? TeamApi();

  final TeamApi api;

  String? _me;
  AppRole? _myRole;
  RealtimeChannel? _live;
  Timer? _debounce;

  List<TeamMember> members = const [];

  /// Everyone who has ever had a login, by user id — for "who did it".
  Map<String, Who> people = const {};
  List<TeamRequest> requests = const [];

  /// Birthdays (month, day) by user id — only people who share them.
  Map<String, (int, int)> birthdays = const {};
  bool loaded = false;
  String? error;

  /// Called after each send / answer (activity log).
  void Function(String action, [String detail])? audit;

  String? get myId => _me;

  Future<void> start(String userId, AppRole role) async {
    _me = userId;
    _myRole = role;
    _live ??= api.watch(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 500), loadRequests);
    });
    await load();
  }

  void stop() {
    _debounce?.cancel();
    final ch = _live;
    _live = null;
    if (ch != null) api.unwatch(ch).catchError((_) {});
    _me = null;
    _myRole = null;
    members = const [];
    people = const {};
    birthdays = const {};
    requests = const [];
    loaded = false;
    error = null;
    notifyListeners();
  }

  Future<void> load() async {
    if (_me == null) return;
    try {
      final results = await Future.wait([
        api.directory(),
        api.requests(),
        // Names are a nicety: a failure here must not hide the team.
        api.people().catchError((_) => people),
        // Before the database knows about birthdays, just show none.
        api.birthdays().catchError((_) => birthdays),
      ]);
      members = results[0] as List<TeamMember>;
      requests = results[1] as List<TeamRequest>;
      people = results[2] as Map<String, Who>;
      birthdays = results[3] as Map<String, (int, int)>;
      loaded = true;
      error = null;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  /// Days until [userId]'s next birthday (0 = today), or null if not shared.
  int? daysToBirthday(String userId, [DateTime? now]) {
    final md = birthdays[userId];
    if (md == null) return null;
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    // 29 Feb celebrates on 28 Feb in other years.
    DateTime on(int y) {
      final leap = y % 4 == 0 && (y % 100 != 0 || y % 400 == 0);
      return md == (2, 29) && !leap ? DateTime(y, 2, 28) : DateTime(y, md.$1, md.$2);
    }

    var next = on(today.year);
    if (next.isBefore(today)) next = on(today.year + 1);
    return next.difference(today).inDays;
  }

  /// Colleagues (still working here) with a birthday within [days], soonest first.
  List<(Who, int)> upcomingBirthdays(int days, [DateTime? now]) {
    final out = <(Who, int)>[];
    for (final id in birthdays.keys) {
      final who = people[id];
      final d = daysToBirthday(id, now);
      if (who == null || !who.active || d == null || d > days) continue;
      out.add((who, d));
    }
    return out..sort((a, b) => a.$2.compareTo(b.$2));
  }

  Future<void> loadRequests() async {
    if (_me == null) return;
    try {
      requests = await api.requests();
      notifyListeners();
    } catch (_) {
      // Keep what's on screen; the next change or pull will retry.
    }
  }

  // ------------------------------------------------------------- Lookups

  TeamMember? byId(String? id) {
    if (id == null) return null;
    for (final m in members) {
      if (m.userId == id) return m;
    }
    return null;
  }

  TeamMember? get me => byId(_me);

  /// Who a record's user id belongs to (null for old records without one).
  Who? who(String? id) => id == null ? null : people[id];

  bool isMe(String? id) => id != null && id == _me;

  /// Everyone except me, A–Z.
  List<TeamMember> get colleagues =>
      [for (final m in members) if (m.userId != _me) m];

  int countOf(AppRole role) => members.where((m) => m.role == role).length;

  List<TeamMember> search(String query, {AppRole? role}) {
    final q = query.trim().toLowerCase();
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return [
      for (final m in members)
        if ((role == null || m.role == role) &&
            (q.isEmpty ||
                m.name.toLowerCase().contains(q) ||
                (m.preferredName?.toLowerCase().contains(q) ?? false) ||
                m.role.label.toLowerCase().contains(q) ||
                (m.job?.toLowerCase().contains(q) ?? false) ||
                (m.department?.label.toLowerCase().contains(q) ?? false) ||
                (m.workPlace?.toLowerCase().contains(q) ?? false) ||
                (digits.length >= 3 && m.phone.contains(digits))))
          m
    ];
  }

  // ------------------------------------------------------------ Requests

  bool _forMe(TeamRequest r) =>
      r.fromUser != _me &&
      (r.toUser == _me ||
          r.takenBy == _me ||
          (r.toRole != null && r.toRole == _myRole));

  /// Requests to me (or my role), newest first; open ones on top.
  List<TeamRequest> get incoming {
    final list = [for (final r in requests) if (_forMe(r)) r];
    list.sort(_openFirst);
    return list;
  }

  List<TeamRequest> get sent {
    final list = [for (final r in requests) if (r.fromUser == _me) r];
    list.sort(_openFirst);
    return list;
  }

  static int _openFirst(TeamRequest a, TeamRequest b) {
    if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
    if (a.isOpen && a.urgent != b.urgent) return a.urgent ? -1 : 1;
    return b.createdAt.compareTo(a.createdAt);
  }

  /// Waiting for my answer: new requests to me or my role.
  List<TeamRequest> get waitingForMe => [
        for (final r in incoming)
          if (r.status == RequestStatus.open) r
      ];

  /// I said I'm on it, not done yet.
  List<TeamRequest> get onMyList => [
        for (final r in incoming)
          if (r.status == RequestStatus.accepted && r.takenBy == _me) r
      ];

  /// The badge number: new requests waiting for me.
  int get badge => waitingForMe.length;

  /// Between me and one colleague, newest first.
  List<TeamRequest> between(String otherId) => [
        for (final r in requests)
          if ((r.fromUser == _me && r.toUser == otherId) ||
              (r.fromUser == otherId &&
                  (r.toUser == _me || r.takenBy == _me)))
            r
      ];

  TeamRequest? requestById(int id) {
    for (final r in requests) {
      if (r.id == id) return r;
    }
    return null;
  }

  // ------------------------------------------------------------- Actions

  Future<void> send({
    String? toUser,
    AppRole? toRole,
    required RequestKind kind,
    String message = '',
    String place = '',
    bool urgent = false,
  }) async {
    final me = _me;
    if (me == null) throw 'Please sign in again.';
    await api.send(
        fromUser: me,
        toUser: toUser,
        toRole: toRole,
        kind: kind,
        message: message,
        place: place,
        urgent: urgent);
    final to = toRole != null
        ? 'all ${_plural(toRole)}'
        : byId(toUser)?.name ?? 'a colleague';
    audit?.call('Sent a request', '${kind.label} → $to');
    await loadRequests();
  }

  Future<void> respond(TeamRequest r, String action, {String reply = ''}) async {
    await api.respond(r.id, action, reply: reply);
    audit?.call(
        switch (action) {
          'accept' => 'Took a request',
          'decline' => 'Declined a request',
          'done' => 'Finished a request',
          _ => 'Cancelled a request',
        },
        '${r.kind.label} · from ${r.fromName}');
    await loadRequests();
  }

  static String _plural(AppRole r) => switch (r) {
        AppRole.superAdmin => 'admins',
        AppRole.manager => 'managers',
        AppRole.nurse => 'nurses',
        AppRole.frontOffice => 'front office',
        AppRole.staff => 'staff',
      };

  /// List heading: "Nurses", "Front office"…
  static String sectionName(AppRole r) => switch (r) {
        AppRole.superAdmin => 'Admins',
        AppRole.manager => 'Managers',
        AppRole.nurse => 'Nurses',
        AppRole.frontOffice => 'Front office',
        AppRole.staff => 'Staff',
      };

  static String groupName(AppRole r) => switch (r) {
        AppRole.superAdmin => 'Any admin',
        AppRole.manager => 'Any manager',
        AppRole.nurse => 'Any nurse',
        AppRole.frontOffice => 'Front office',
        AppRole.staff => 'Any staff',
      };

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
