import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/name_match.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../core/widgets/throttled_network_image.dart';
import '../../data/guests/donor.dart';
import '../../data/insights/insights.dart';
import '../../data/models.dart';
import '../../data/staff/staff.dart';
import '../../data/team/team.dart';
import '../../state/app_scope.dart';
import '../donors/donor_parts.dart';
import '../donors/donor_profile_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../shared/page_header.dart';
import '../staff/staff_profile_screen.dart';
import '../team/member_screen.dart';
import '../visitors/visitor_records_screen.dart';

enum _Kind {
  resident('Residents', Icons.people_alt_outlined),
  donor('Donors', Icons.volunteer_activism_outlined),
  visitor('Visitors', Icons.how_to_reg_outlined),
  staff('Staff', Icons.badge_outlined);

  const _Kind(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// One person found by the search.
class _Hit {
  _Hit({
    required this.kind,
    required this.key,
    required this.title,
    required this.subtitle,
    required this.meta,
    required this.score,
    required this.at,
    this.resident,
    this.donor,
    this.visitor,
    this.member,
    this.staff,
  });

  final _Kind kind;
  final String key;
  final String title;
  final String subtitle;
  final String meta;
  final int score;
  final DateTime at;
  final Resident? resident;
  final Donor? donor;
  final VisitorRecord? visitor;

  /// Someone with a login (the team) — or only on the staff list.
  final TeamMember? member;
  final Staff? staff;
}

/// A ready-made list: one tap shows everyone who fits.
class _QuickList {
  const _QuickList(this.id, this.label, this.icon, this.fg, this.bg, this.test,
      {this.rightNow = false});

  final String id;
  final String label;
  final IconData icon;
  final Color fg;
  final Color bg;
  final bool Function(_Hit h, AppState app, DateTime now) test;

  /// Shown as a big card in the tablet's "Right now" panel (and in the
  /// left list only on phones).
  final bool rightNow;
}

final _quickLists = <_QuickList>[
  _QuickList('here', 'In the house now', Icons.door_front_door_outlined,
      AppColors.success, AppColors.successSoft,
      (h, app, now) => h.kind == _Kind.visitor && h.visitor!.hereNow,
      rightNow: true),
  _QuickList('hospital', 'In hospital', Icons.local_hospital_outlined,
      AppColors.attention, AppColors.attentionSoft,
      (h, app, now) =>
          h.kind == _Kind.resident &&
          h.resident!.status == ResidentStatus.hospital,
      rightNow: true),
  _QuickList('leave', 'On leave', Icons.luggage_outlined, AppColors.info,
      AppColors.infoSoft,
      (h, app, now) =>
          h.kind == _Kind.resident && h.resident!.status == ResidentStatus.leave,
      rightNow: true),
  _QuickList('birthdays', 'Birthdays this week', Icons.cake_outlined,
      AppColors.goldDeep, AppColors.sand,
      (h, app, now) =>
          h.kind == _Kind.resident &&
          app.store.upcomingBirthdays(7).any((r) => r.id == h.resident!.id),
      rightNow: true),
  _QuickList('new', 'New this month', Icons.waving_hand_outlined,
      AppColors.forest, AppColors.sage,
      (h, app, now) =>
          h.kind == _Kind.resident &&
          now.difference(h.resident!.admittedOn).inDays <= 30),
  _QuickList('dates', 'Donor dates in 30 days', Icons.event_repeat_outlined,
      AppColors.goldDeep, AppColors.sand,
      (h, app, now) =>
          h.kind == _Kind.donor &&
          h.donor!.remember.any((r) => r.daysFrom(now) <= 30)),
  _QuickList('thank', 'Donors to thank', Icons.favorite_border_rounded,
      AppColors.attention, AppColors.blush,
      (h, app, now) =>
          h.kind == _Kind.donor &&
          (DonorInsight.of(h.donor!, app.guests.recordFor(h.donor!.id), now)
                  .next
                  ?.startsWith('Send a thank-you') ??
              false)),
  _QuickList('enquiries', 'Enquiries to call back', Icons.help_outline_rounded,
      AppColors.info, AppColors.mist,
      (h, app, now) =>
          h.kind == _Kind.visitor &&
          (VisitorInsight.of(h.visitor!, now)
                  .next
                  ?.startsWith('They came to enquire') ??
              false)),
  _QuickList('nologin', 'Staff without the app', Icons.phonelink_off_outlined,
      AppColors.textSecondary, AppColors.neutralSoft,
      (h, app, now) => h.kind == _Kind.staff && h.member == null),
];

/// "Find anyone": residents, donors, visitors and staff in one search — by
/// name, phone, register number, room, place, group, job or a resident's
/// relative.
/// On a tablet the full profile opens beside the results.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key, this.list});

  /// Open straight on a ready-made list (e.g. "hospital").
  final String? list;

  static Future<void> open(BuildContext context,
          {bool fromMenu = false, String? list}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          settings: fromMenu ? menuRoute : null,
          builder: (_) => GlobalSearchScreen(list: list)));

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  _Kind? _scope;
  String? _selected;

  /// A ready-made list instead of typed words.
  _QuickList? _list;

  /// No exact match, so names that sound like it are shown.
  bool _fuzzy = false;

  /// People opened on this tablet, newest first (per login).
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    _list = _quickLists.where((l) => l.id == widget.list).firstOrNull;
    _loadRecent();
  }

  String get _recentKey =>
      'thanal.recent.${AppScope.read(context).auth.current?.id ?? ''}';

  Future<void> _loadRecent() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() => _recent = p.getStringList(_recentKey) ?? const []);
    } catch (_) {}
  }

  void _remember(_Hit h) {
    final next = [h.key, ..._recent.where((k) => k != h.key)].take(8).toList();
    setState(() => _recent = next);
    final key = _recentKey;
    SharedPreferences.getInstance()
        .then((p) => p.setStringList(key, next))
        .catchError((_) => false);
  }

  void _pickList(_QuickList? l) {
    setState(() {
      _list = l;
      _scope = null;
      _selected = null;
      if (l != null) _ctrl.clear();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _q => _ctrl.text.trim().toLowerCase();

  /// 4 = name starts with it, 3 = a word in the name does, 2 = name
  /// contains it, 1 = another field matches, 0 = no match.
  static int _score(bool fuzzy, String q, String name, List<String> other) {
    if (q.isEmpty) return 1;
    if (fuzzy) {
      // Second try, only when nothing matched exactly: names that sound
      // the same ("Kunhikrishnan" finds "Kunjikrishnan").
      if (NameMatch.like(q, name)) return 1;
      for (final o in other) {
        if (o.isNotEmpty && !_hasDigit.hasMatch(o) && NameMatch.like(q, o)) {
          return 1;
        }
      }
      return 0;
    }
    final n = name.toLowerCase();
    if (n.startsWith(q)) return 4;
    if (n.split(RegExp(r'[\s.]+')).any((w) => w.startsWith(q))) return 3;
    if (n.contains(q)) return 2;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    for (final o in other) {
      final l = o.toLowerCase();
      if (l.isEmpty) continue;
      if (l.contains(q)) return 1;
      if (digits.length >= 4 &&
          l.replaceAll(RegExp(r'\D'), '').contains(digits)) {
        return 1;
      }
    }
    return 0;
  }

  static final _hasDigit = RegExp(r'\d');

  List<_Hit> _search(BuildContext context,
      {bool fuzzy = false, bool everyone = false}) {
    final app = AppScope.of(context);
    final role = app.auth.role;
    final now = DateTime.now();
    final q = everyone ? '' : _q;
    final hits = <_Hit>[];
    bool include(_Kind k) => everyone || _in(k);

    if (role.seesResidents && include(_Kind.resident)) {
      for (final r in app.store.items) {
        final s = _score(fuzzy, q, r.fullName, [
          r.id,
          r.room,
          r.nativePlace,
          r.careType.label,
          for (final v in r.approvedVisitors) '${v.name} ${v.relation}',
        ]);
        if (s == 0) continue;
        hits.add(_Hit(
          kind: _Kind.resident,
          key: 'r:${r.id}',
          title: r.displayName,
          subtitle: [
            '${r.dobApproximate ? '~' : ''}${r.age} yrs',
            r.careType.singular,
            if (r.room.isNotEmpty) r.room,
          ].join(' · '),
          meta: 'Here ${_since(r.admittedOn, now)} · ${r.id}',
          score: s,
          at: r.admittedOn,
          resident: r,
        ));
      }
    }

    if (role.seesDonations && include(_Kind.donor)) {
      for (final d in app.guests.donors) {
        final s = _score(fuzzy, q, d.who, [
          d.name,
          d.phone,
          d.place,
          d.email,
          ...d.tags,
        ]);
        if (s == 0) continue;
        final st = app.guests.statsFor(d.id);
        hits.add(_Hit(
          kind: _Kind.donor,
          key: 'd:${d.id}',
          title: d.who,
          subtitle: [
            d.kind.label,
            if (d.place.isNotEmpty) d.place,
            'since ${d.since.year}',
          ].join(' · '),
          meta: [
            if (st.totalGiven > 0) '${Formatters.inr(st.totalGiven)} given',
            if (st.meals > 0) '${st.meals} meals',
            lastSeen(st.lastVisit, now),
          ].join(' · '),
          score: s,
          at: st.lastVisit ?? d.since,
          donor: d,
        ));
      }
    }

    if (role.seesVisitors && include(_Kind.visitor)) {
      final records = VisitorRecord.group(
        guests: app.guests.all,
        residents: role.seesResidents ? app.store.items : const [],
        donors: app.guests.donors,
      );
      for (final v in records) {
        // Donors are found as donors (with their full record).
        if (v.donorId != null && role.seesDonations) continue;
        final s = _score(fuzzy, q, v.name, [
          v.subtitle,
          v.phone,
          v.resident?.fullName ?? '',
          v.mainPurpose,
        ]);
        if (s == 0) continue;
        final n = v.entries.length;
        hits.add(_Hit(
          kind: _Kind.visitor,
          key: 'v:${v.key}',
          title: v.name,
          subtitle: v.subtitle.isNotEmpty ? v.subtitle : v.mainPurpose,
          meta: '$n visit${n == 1 ? '' : 's'} · last ${Formatters.relativeDay(v.last, now: now)}',
          score: s,
          at: v.last,
          visitor: v,
        ));
      }
    }

    if (include(_Kind.staff)) hits.addAll(_staffHits(app, q, now, fuzzy));

    hits.sort((a, b) {
      final s = b.score.compareTo(a.score);
      return s != 0 ? s : b.at.compareTo(a.at);
    });
    return hits;
  }

  bool _in(_Kind k) => _scope == null || _scope == k;

  /// Everyone with a login, plus people only on the staff list (drivers,
  /// cooks… who don't use the app). Each person once.
  static List<(TeamMember?, Staff?)> _people(AppState app) {
    final linked = {
      for (final m in app.team.members)
        if (m.staffId != null) m.staffId!
    };
    return [
      for (final m in app.team.members) (m, app.staff.byId(m.staffId)),
      for (final s in app.staff.all)
        if (!linked.contains(s.id)) (null, s),
    ];
  }

  List<_Hit> _staffHits(AppState app, String q, DateTime now, bool fuzzy) {
    final hits = <_Hit>[];
    for (final (m, st) in _people(app)) {
      final name = m?.name ?? st!.name;
      final job = m?.job ?? st?.role ?? m!.role.label;
      final dept = m?.department ?? st?.department;
      final phone = m?.phone ?? st?.phone ?? '';
      final place = m?.workPlace ?? st?.workPlace ?? '';
      final s = _score(fuzzy, q, name, [
        m?.preferredName ?? '',
        phone,
        m?.whatsapp ?? '',
        job,
        m?.role.label ?? '',
        dept?.label ?? '',
        dept?.short ?? '',
        place,
        ...?m?.languages,
        ...(m?.responsibilities ?? st?.responsibilities ?? const <String>[]),
        m?.qualification ?? st?.qualification ?? '',
      ]);
      if (s == 0) continue;
      final joined = m?.joined ?? st?.joined;
      final isMe = m != null && app.team.isMe(m.userId);
      hits.add(_Hit(
        kind: _Kind.staff,
        key: m != null ? 't:${m.userId}' : 's:${st!.id}',
        title: isMe ? '$name (you)' : name,
        subtitle: [
          job,
          if (dept != null) dept.short,
          if (place.isNotEmpty) place,
        ].join(' · '),
        meta: [
          if (phone.isNotEmpty) phone,
          if (joined != null) 'Since ${joined.year}',
          if (m == null) 'No app login',
        ].join(' · '),
        score: s,
        at: joined ?? DateTime(2000),
        member: m,
        staff: st,
      ));
    }
    return hits;
  }

  static String _since(DateTime d, DateTime now) {
    final days = now.difference(d).inDays;
    if (days < 1) return 'since today';
    if (days < 60) return '$days days';
    if (days < 730) return '${days ~/ 30} months';
    return '${days ~/ 365} years';
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final role = app.auth.role;
    final now = DateTime.now();
    final width = MediaQuery.sizeOf(context).width;
    final split =
        Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);

    // Everyone this person may see — for lists and "recently opened".
    final all = _search(context, everyone: true);
    final byKey = {for (final h in all) h.key: h};

    var hits = const <_Hit>[];
    _fuzzy = false;
    final list = _list;
    if (list != null) {
      hits = all.where((h) => list.test(h, app, now)).toList();
      if (list.id == 'birthdays') {
        hits.sort((a, b) => a.resident!
            .daysToBirthday(now)
            .compareTo(b.resident!.daysToBirthday(now)));
      }
    } else if (_q.isNotEmpty) {
      hits = _search(context);
      if (hits.isEmpty && RegExp('[a-z]{3,}').hasMatch(_q)) {
        hits = _search(context, fuzzy: true);
        _fuzzy = hits.isNotEmpty;
      }
    }
    final searching = list != null || _q.isNotEmpty;
    if (split && searching) {
      if (_selected == null || !hits.any((h) => h.key == _selected)) {
        _selected = hits.isEmpty ? null : hits.first.key;
      }
    }

    final counts = {
      if (role.seesResidents) _Kind.resident: app.store.items.length,
      if (role.seesDonations) _Kind.donor: app.guests.donors.length,
      if (role.seesVisitors)
        _Kind.visitor: all.where((h) => h.kind == _Kind.visitor).length,
      _Kind.staff: _people(app).length,
    };
    final lists = [
      for (final l in _quickLists)
        if (counts.keys.any((k) => all.any((h) => h.kind == k)))
          (l, all.where((h) => l.test(h, app, now)).toList()),
    ].where((e) => e.$2.isNotEmpty).toList();
    final recent = [
      for (final k in _recent)
        if (byKey[k] != null) byKey[k]!
    ];

    void open(_Hit h) {
      _remember(h);
      if (split) {
        setState(() => _selected = h.key);
      } else {
        _openFull(context, h);
      }
    }

    final results = _ResultsList(
      header: _SearchHeader(
        controller: _ctrl,
        focus: _focus,
        scope: _scope,
        counts: counts,
        onChanged: () => setState(() {
          if (_ctrl.text.isNotEmpty) _list = null;
          if (_ctrl.text.isEmpty) _selected = null;
        }),
        onScope: (k) => setState(() {
          _scope = _scope == k ? null : k;
          _list = null;
        }),
      ),
      query: _fuzzy ? '' : _q,
      typed: _q,
      fuzzy: _fuzzy,
      list: list,
      onClearList: () => _pickList(null),
      hits: hits,
      selected: split ? _selected : null,
      start: searching
          ? null
          : _StartView(
              recent: recent,
              lists: [
                for (final e in lists)
                  if (!split || !e.$1.rightNow) e
              ],
              selected: split ? _selected : null,
              onOpen: open,
              onList: _pickList,
              onBack: split && _selected != null
                  ? () => setState(() => _selected = null)
                  : null,
            ),
      onOpen: open,
    );

    if (!split) {
      return Scaffold(backgroundColor: AppColors.ivory, body: results);
    }
    final chosen = (searching ? hits : all)
        .where((h) => h.key == _selected)
        .firstOrNull;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SplitPane(
        nested: true,
        detailKey: ValueKey(chosen?.key ?? 'none'),
        list: results,
        detail: chosen != null
            ? _detailFor(chosen)
            : searching
                ? SplitPlaceholder(
                    icon: Icons.person_search_outlined,
                    title: 'No one found',
                    message: list != null
                        ? 'Nobody is on this list right now.'
                        : 'Try fewer letters, or the last digits of a phone.',
                  )
                : _RightNow(
                    lists: [
                      for (final e in lists)
                        if (e.$1.rightNow) e
                    ],
                    onList: _pickList,
                    onOpen: open,
                  ),
      ),
    );
  }

  Widget _detailFor(_Hit h) => switch (h.kind) {
        _Kind.resident =>
          ResidentProfileScreen(residentId: h.resident!.id, embedded: true),
        _Kind.donor => DonorProfileScreen(donorId: h.donor!.id),
        _Kind.visitor => VisitorRecordView(record: h.visitor!, inPanel: true),
        _Kind.staff => h.member != null
            ? MemberScreen(userId: h.member!.userId)
            : StaffProfileScreen(staffId: h.staff!.id),
      };

  void _openFull(BuildContext context, _Hit h) {
    switch (h.kind) {
      case _Kind.resident:
        ResidentProfileScreen.open(context, h.resident!.id);
      case _Kind.donor:
        DonorProfileScreen.open(context, h.donor!.id);
      case _Kind.visitor:
        Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => Scaffold(
                  backgroundColor: AppColors.ivory,
                  body: VisitorRecordView(record: h.visitor!),
                )));
      case _Kind.staff:
        if (h.member != null) {
          MemberScreen.open(context, h.member!.userId);
        } else {
          StaffProfileScreen.open(context, h.staff!.id);
        }
    }
  }
}

// ------------------------------------------------------------- header

class _SearchHeader extends StatelessWidget {
  const _SearchHeader({
    required this.controller,
    required this.focus,
    required this.scope,
    required this.counts,
    required this.onChanged,
    required this.onScope,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final _Kind? scope;
  final Map<_Kind, int> counts;
  final VoidCallback onChanged;
  final ValueChanged<_Kind> onScope;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final route = ModalRoute.of(context);
    final canBack =
        (route?.canPop ?? false) && route?.settings.name != menuRoute.name;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        gradient: AppColors.greenGradient,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (canBack) ...[
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.1)),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      size: 18, color: AppColors.ivory),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text('Find anyone',
                    style: AppTypography.serif(30, color: AppColors.ivory)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Residents, donors, visitors and staff — one search',
              style: text.bodyMedium?.copyWith(
                  color: AppColors.ivory.withValues(alpha: 0.8))),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 20,
                    offset: Offset(0, 8)),
              ],
            ),
            child: TextField(
              key: const ValueKey('global-search'),
              controller: controller,
              focusNode: focus,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (_) => onChanged(),
              style: text.titleMedium,
              decoration: InputDecoration(
                hintText: 'Name, phone, room or reg. no.',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
                prefixIcon: const Icon(Icons.search_rounded,
                    color: AppColors.forest, size: 26),
                suffixIcon: controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        onPressed: () {
                          controller.clear();
                          onChanged();
                        },
                        icon: const Icon(Icons.close_rounded,
                            color: AppColors.muted),
                      ),
              ),
            ),
          ),
          if (counts.length > 1) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in counts.entries)
                  Pressable(
                    onTap: () => onScope(e.key),
                    semanticLabel: 'Only ${e.key.label}',
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: scope == e.key
                            ? AppColors.sun
                            : Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                            color: scope == e.key
                                ? AppColors.sun
                                : Colors.white.withValues(alpha: 0.22)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(e.key.icon,
                              size: 16,
                              color: scope == e.key
                                  ? AppColors.forest
                                  : AppColors.ivory),
                          const SizedBox(width: 6),
                          Text('${e.key.label} · ${Formatters.number(e.value)}',
                              style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: scope == e.key
                                      ? AppColors.forest
                                      : AppColors.ivory)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ results

class _ResultsList extends StatelessWidget {
  const _ResultsList({
    required this.header,
    required this.query,
    required this.typed,
    required this.fuzzy,
    required this.list,
    required this.onClearList,
    required this.hits,
    required this.selected,
    required this.start,
    required this.onOpen,
  });

  final Widget header;

  /// What to highlight in names ('' when matching by sound).
  final String query;

  /// What was typed.
  final String typed;
  final bool fuzzy;
  final _QuickList? list;
  final VoidCallback onClearList;
  final List<_Hit> hits;
  final String? selected;

  /// What shows before anything is typed.
  final Widget? start;
  final ValueChanged<_Hit> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final groups = <_Kind, List<_Hit>>{};
    for (final h in hits) {
      (groups[h.kind] ??= []).add(h);
    }
    return SafeArea(
      bottom: false,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding:
            EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 40),
        children: [
          header,
          if (start != null)
            start!
          else ...[
            if (list != null)
              _Banner(
                icon: list!.icon,
                fg: list!.fg,
                bg: list!.bg,
                text:
                    '${list!.label} · ${hits.length} ${hits.length == 1 ? 'person' : 'people'}',
                action: ('Clear', onClearList),
              ),
            if (fuzzy)
              _Banner(
                icon: Icons.spellcheck_rounded,
                fg: AppColors.goldDeep,
                bg: AppColors.sand,
                text: 'No exact match for “$typed”. '
                    'Showing names that sound like it.',
              ),
            if (hits.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 40, 24, 0),
                child: Column(
                  children: [
                    const Icon(Icons.person_search_outlined,
                        size: 48, color: AppColors.muted),
                    const SizedBox(height: 12),
                    Text(
                        list != null
                            ? 'Nobody on this list right now'
                            : 'No one found for “$typed”',
                        style: text.titleMedium,
                        textAlign: TextAlign.center),
                    const SizedBox(height: 4),
                    Text('Try fewer letters, or a phone number.',
                        style: text.bodySmall),
                  ],
                ),
              )
            else
              for (final g in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                  child: Row(
                    children: [
                      Icon(g.key.icon, size: 16, color: AppColors.goldDeep),
                      const SizedBox(width: 6),
                      Text('${g.key.label.toUpperCase()} · ${g.value.length}',
                          style: text.labelSmall),
                    ],
                  ),
                ),
                for (final h in g.value.take(40))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _HitCard(
                      hit: h,
                      query: query,
                      selected: h.key == selected,
                      onTap: () => onOpen(h),
                    ),
                  ),
                if (g.value.length > 40)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
                    child: Text(
                        '${g.value.length - 40} more — type a little more to narrow it down.',
                        style: text.bodySmall),
                  ),
              ],
          ],
        ],
      ),
    );
  }
}

/// A coloured strip above results: the list shown, or "sounds like".
class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.fg,
    required this.bg,
    required this.text,
    this.action,
  });

  final IconData icon;
  final Color fg;
  final Color bg;
  final String text;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        padding: EdgeInsets.fromLTRB(14, 10, action == null ? 14 : 4, 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600, color: fg)),
            ),
            if (action != null)
              TextButton.icon(
                onPressed: action!.$2,
                style: TextButton.styleFrom(foregroundColor: fg),
                icon: const Icon(Icons.close_rounded, size: 16),
                label: Text(action!.$1),
              ),
          ],
        ),
      );
}

// ------------------------------------------------------- before typing

/// Before anything is typed: people opened recently, then ready-made lists.
class _StartView extends StatelessWidget {
  const _StartView({
    required this.recent,
    required this.lists,
    required this.selected,
    required this.onOpen,
    required this.onList,
    required this.onBack,
  });

  final List<_Hit> recent;
  final List<(_QuickList, List<_Hit>)> lists;
  final String? selected;
  final ValueChanged<_Hit> onOpen;
  final ValueChanged<_QuickList> onList;

  /// Tablet, a recent person open on the right: back to "Right now".
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onBack != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onBack,
                style:
                    TextButton.styleFrom(foregroundColor: AppColors.primary),
                icon: const Icon(Icons.dashboard_outlined, size: 18),
                label: const Text('Back to Right now'),
              ),
            ),
          ),
        if (recent.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Text('RECENTLY OPENED', style: text.labelSmall),
          ),
          SizedBox(
            height: 104,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: recent.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final h = recent[i];
                final on = h.key == selected;
                return Pressable(
                  onTap: () => onOpen(h),
                  semanticLabel: 'Open ${h.title}',
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 82,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: on ? AppColors.sand : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Column(
                      children: [
                        _avatarFor(h, 52),
                        const SizedBox(height: 6),
                        Text(h.title.split(' ').first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelMedium),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        if (lists.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Text('READY-MADE LISTS', style: text.labelSmall),
          ),
          for (final (l, people) in lists)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Pressable(
                onTap: () => onList(l),
                semanticLabel: '${l.label}, ${people.length}',
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                            color: l.bg,
                            borderRadius: BorderRadius.circular(12)),
                        child: Icon(l.icon, size: 20, color: l.fg),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(l.label,
                              style: text.titleSmall
                                  ?.copyWith(fontSize: 15))),
                      _Faces(people: people),
                      const SizedBox(width: 10),
                      Text('${people.length}',
                          style: AppTypography.stat(20).copyWith(color: l.fg)),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.muted),
                    ],
                  ),
                ),
              ),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Text(
            'Tip: type part of a name, the last digits of a phone, a room, a '
            'job or a relative’s name. Spelling doesn’t have to be exact.',
            style: text.bodySmall?.copyWith(height: 1.45),
          ),
        ),
      ],
    );
  }
}

/// Up to three overlapping faces.
class _Faces extends StatelessWidget {
  const _Faces({required this.people});
  final List<_Hit> people;
  static const size = 28.0;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(3).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: size + (shown.length - 1) * size * 0.62,
      height: size,
      child: Stack(
        children: [
          for (final (i, h) in shown.indexed)
            Positioned(
              left: i * size * 0.62,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
                child: _avatarFor(h, size - 4),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tablet, nothing chosen: what's happening right now, as big cards.
class _RightNow extends StatelessWidget {
  const _RightNow(
      {required this.lists, required this.onList, required this.onOpen});

  final List<(_QuickList, List<_Hit>)> lists;
  final ValueChanged<_QuickList> onList;
  final ValueChanged<_Hit> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    return ColoredBox(
      color: AppColors.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(28, 28, 28, 40),
        children: [
          Text(Formatters.longDate(now).toUpperCase(),
              style: text.labelSmall?.copyWith(color: AppColors.goldDeep)),
          const SizedBox(height: 4),
          Text('Right now', style: AppTypography.serif(30)),
          const SizedBox(height: 4),
          Text('Who is here, who is away, and whose day it is.',
              style: text.bodyMedium),
          const SizedBox(height: 20),
          if (lists.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Row(
                children: [
                  const Icon(Icons.home_rounded, color: AppColors.success),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                        'A quiet moment — everyone is home and no visitors '
                        'are in the house.',
                        style: text.bodyMedium),
                  ),
                ],
              ),
            ),
          for (final (l, people) in lists)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: AppColors.hairline),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x0A1E293B),
                        blurRadius: 18,
                        offset: Offset(0, 8)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                              color: l.bg,
                              borderRadius: BorderRadius.circular(13)),
                          child: Icon(l.icon, color: l.fg),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(l.label, style: text.titleMedium)),
                        Text('${people.length}',
                            style:
                                AppTypography.stat(28).copyWith(color: l.fg)),
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: () => onList(l),
                          style: TextButton.styleFrom(
                              foregroundColor: AppColors.primary),
                          child: const Text('See all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final h in people.take(3))
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onOpen(h),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 6, horizontal: 2),
                          child: Row(
                            children: [
                              _avatarFor(h, 38),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(h.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.labelLarge
                                            ?.copyWith(fontSize: 14)),
                                    Text(_why(l, h, now),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.bodySmall
                                            ?.copyWith(fontSize: 12.5)),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded,
                                  color: AppColors.muted),
                            ],
                          ),
                        ),
                      ),
                    if (people.length > 3)
                      Padding(
                        padding: const EdgeInsets.only(left: 2, top: 2),
                        child: Text('+${people.length - 3} more',
                            style: text.bodySmall),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// One line on why this person is on the list.
  static String _why(_QuickList l, _Hit h, DateTime now) {
    switch (l.id) {
      case 'birthdays':
        final r = h.resident!;
        final days = r.daysToBirthday(now);
        final turns = r.age + (days == 0 ? 0 : 1);
        return days == 0
            ? 'Turns $turns today 🎂'
            : 'Turns $turns ${days == 1 ? 'tomorrow' : 'in $days days'}';
      case 'here':
        final v = h.visitor!;
        final e = v.entries.where((e) => e.active).firstOrNull;
        final since = e == null ? '' : ' · since ${Formatters.time(e.at)}';
        return '${v.subtitle.isNotEmpty ? v.subtitle : v.mainPurpose}$since';
      default:
        return h.subtitle;
    }
  }
}

class _HitCard extends StatelessWidget {
  const _HitCard({
    required this.hit,
    required this.query,
    required this.selected,
    required this.onTap,
  });

  final _Hit hit;
  final String query;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final h = hit;
    final (pillLabel, pillFg, pillBg) = _pill(context, h);
    final avatar = _avatarFor(h, 50);
    return Pressable(
      onTap: onTap,
      semanticLabel: h.title,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.sand.withValues(alpha: 0.75) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
              color: selected ? AppColors.gold : AppColors.hairline,
              width: selected ? 1.5 : 1),
        ),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    _highlight(h.title, query,
                        text.titleSmall!.copyWith(fontSize: 15.5)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text.rich(
                    _highlight(h.subtitle, query,
                        text.bodySmall!.copyWith(fontSize: 13)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(h.meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            if (pillLabel != null) ...[
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(pillLabel,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: pillFg)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Status shown on the card, from the person's summary.
  (String?, Color, Color) _pill(BuildContext context, _Hit h) {
    if (h.kind == _Kind.staff) {
      final m = h.member;
      if (m == null) return (null, AppColors.muted, AppColors.neutralSoft);
      return (m.isHead ? 'Head · ${m.role.label}' : m.role.label,
          m.role.accent, m.role.tint);
    }
    final app = AppScope.of(context);
    final now = DateTime.now();
    final Insight? i = switch (h.kind) {
      _Kind.resident => app.auth.role.seesHealth
          ? ResidentInsight.of(
              h.resident!, app.store.alertsFor(h.resident!.id), now)
          : null,
      _Kind.donor =>
        DonorInsight.of(h.donor!, app.guests.recordFor(h.donor!.id), now),
      _Kind.visitor => VisitorInsight.of(h.visitor!, now),
      _Kind.staff => null,
    };
    if (i == null) {
      final r = h.resident!;
      return (r.status.label, r.status.color, r.status.background);
    }
    return switch (i.tone) {
      InsightTone.good => (i.status, AppColors.success, AppColors.successSoft),
      InsightTone.steady => (i.status, AppColors.info, AppColors.infoSoft),
      InsightTone.watch => (i.status, AppColors.warning, AppColors.warningSoft),
      InsightTone.alert =>
        (i.status, AppColors.attention, AppColors.attentionSoft),
      InsightTone.quiet =>
        (i.status, AppColors.textSecondary, AppColors.neutralSoft),
    };
  }
}

/// The person's picture (or initials), any kind.
Widget _avatarFor(_Hit h, double size) => switch (h.kind) {
      _Kind.resident => ResidentAvatar(resident: h.resident!, size: size),
      _Kind.donor => DonorAvatar(donor: h.donor!, size: size),
      _Kind.visitor => MonogramAvatar(
          name: h.title,
          size: size,
          background: AppColors.mist,
          foreground: AppColors.info),
      _Kind.staff => MonogramAvatar(
          name: h.member?.name ?? h.staff!.name,
          size: size,
          background: h.member?.role.tint ?? AppColors.blush,
          foreground: h.member?.role.accent ?? AppColors.attention,
          image: switch (h.member?.photoUrl ?? h.staff?.photoUrl) {
            final url? => ThrottledNetworkImage(url),
            null => null,
          }),
    };

/// Bold, gold-underlined match inside [text].
TextSpan _highlight(String text, String query, TextStyle base) {
  if (query.isEmpty) return TextSpan(text: text, style: base);
  final i = text.toLowerCase().indexOf(query);
  if (i < 0) return TextSpan(text: text, style: base);
  return TextSpan(style: base, children: [
    TextSpan(text: text.substring(0, i)),
    TextSpan(
      text: text.substring(i, i + query.length),
      style: base.copyWith(
        fontWeight: FontWeight.w800,
        color: AppColors.forest,
        backgroundColor: AppColors.sun.withValues(alpha: 0.45),
      ),
    ),
    TextSpan(text: text.substring(i + query.length)),
  ]);
}
