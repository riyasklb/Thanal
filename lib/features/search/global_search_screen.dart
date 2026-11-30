import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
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

/// "Find anyone": residents, donors, visitors and staff in one search — by
/// name, phone, register number, room, place, group, job or a resident's
/// relative.
/// On a tablet the full profile opens beside the results.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  static Future<void> open(BuildContext context, {bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          settings: fromMenu ? menuRoute : null,
          builder: (_) => const GlobalSearchScreen()));

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  _Kind? _scope;
  String? _selected;

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _q => _ctrl.text.trim().toLowerCase();

  /// 4 = name starts with it, 3 = a word in the name does, 2 = name
  /// contains it, 1 = another field matches, 0 = no match.
  static int _score(String q, String name, List<String> other) {
    if (q.isEmpty) return 1;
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

  List<_Hit> _search(BuildContext context) {
    final app = AppScope.of(context);
    final role = app.auth.role;
    final now = DateTime.now();
    final q = _q;
    final hits = <_Hit>[];

    if (role.seesResidents && _in(_Kind.resident)) {
      for (final r in app.store.items) {
        final s = _score(q, r.fullName, [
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

    if (role.seesDonations && _in(_Kind.donor)) {
      for (final d in app.guests.donors) {
        final s = _score(q, d.who, [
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

    if (role.seesVisitors && _in(_Kind.visitor)) {
      final records = VisitorRecord.group(
        guests: app.guests.all,
        residents: role.seesResidents ? app.store.items : const [],
        donors: app.guests.donors,
      );
      for (final v in records) {
        // Donors are found as donors (with their full record).
        if (v.donorId != null && role.seesDonations) continue;
        final s = _score(q, v.name, [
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

    if (_in(_Kind.staff)) hits.addAll(_staffHits(app, q, now));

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

  List<_Hit> _staffHits(AppState app, String q, DateTime now) {
    final hits = <_Hit>[];
    for (final (m, st) in _people(app)) {
      final name = m?.name ?? st!.name;
      final job = m?.job ?? st?.role ?? m!.role.label;
      final dept = m?.department ?? st?.department;
      final phone = m?.phone ?? st?.phone ?? '';
      final place = m?.workPlace ?? st?.workPlace ?? '';
      final s = _score(q, name, [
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
    final hits = _q.isEmpty ? const <_Hit>[] : _search(context);
    final width = MediaQuery.sizeOf(context).width;
    final split =
        Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);
    if (split && _q.isNotEmpty) {
      if (_selected == null || !hits.any((h) => h.key == _selected)) {
        _selected = hits.isEmpty ? null : hits.first.key;
      }
    }

    final counts = {
      if (role.seesResidents) _Kind.resident: app.store.items.length,
      if (role.seesDonations) _Kind.donor: app.guests.donors.length,
      if (role.seesVisitors)
        _Kind.visitor: VisitorRecord.group(
          guests: app.guests.all,
          residents: role.seesResidents ? app.store.items : const [],
          donors: app.guests.donors,
        ).where((v) => v.donorId == null || !role.seesDonations).length,
      _Kind.staff: _people(app).length,
    };

    final list = _ResultsList(
      header: _SearchHeader(
        controller: _ctrl,
        focus: _focus,
        scope: _scope,
        counts: counts,
        onChanged: () => setState(() {}),
        onScope: (k) => setState(() => _scope = _scope == k ? null : k),
      ),
      query: _q,
      hits: hits,
      counts: counts,
      selected: split ? _selected : null,
      onBrowse: (k) {
        setState(() => _scope = k);
        _focus.requestFocus();
      },
      onOpen: (h) => split
          ? setState(() => _selected = h.key)
          : _openFull(context, h),
    );

    if (!split) {
      return Scaffold(backgroundColor: AppColors.ivory, body: list);
    }
    final chosen = hits.where((h) => h.key == _selected).firstOrNull;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SplitPane(
        nested: true,
        detailKey: ValueKey(chosen?.key ?? 'none'),
        list: list,
        detail: chosen == null
            ? const SplitPlaceholder(
                icon: Icons.manage_search_rounded,
                title: 'Find anyone',
                message:
                    'Type a name, phone, room or register number. Their full profile opens here.',
              )
            : _detailFor(chosen),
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
                hintText: 'Name, phone, room, job or register no.',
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
    required this.hits,
    required this.counts,
    required this.selected,
    required this.onBrowse,
    required this.onOpen,
  });

  final Widget header;
  final String query;
  final List<_Hit> hits;
  final Map<_Kind, int> counts;
  final String? selected;
  final ValueChanged<_Kind> onBrowse;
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
          if (query.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Text('BROWSE', style: text.labelSmall),
            ),
            for (final e in counts.entries)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: _BrowseTile(
                    kind: e.key, count: e.value, onTap: () => onBrowse(e.key)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                'Tips: type part of a name (“thank”), the last digits of a phone, '
                'a room (“Block D”), a register number, a job (“nurse”, “driver”), '
                'or a relative’s name to find who they visit.',
                style: text.bodySmall?.copyWith(height: 1.45),
              ),
            ),
          ] else if (hits.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 0),
              child: Column(
                children: [
                  const Icon(Icons.person_search_outlined,
                      size: 48, color: AppColors.muted),
                  const SizedBox(height: 12),
                  Text('No one found for “$query”',
                      style: text.titleMedium, textAlign: TextAlign.center),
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
      ),
    );
  }
}

class _BrowseTile extends StatelessWidget {
  const _BrowseTile(
      {required this.kind, required this.count, required this.onTap});
  final _Kind kind;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (tint, fg, hint) = switch (kind) {
      _Kind.resident => (
          AppColors.sage,
          AppColors.forest,
          'Search by name, room, register no. or a relative'
        ),
      _Kind.donor => (
          AppColors.sand,
          AppColors.goldDeep,
          'Profiles, totals given, dates to remember'
        ),
      _Kind.visitor => (
          AppColors.mist,
          AppColors.info,
          'Family, groups, volunteers and enquiries'
        ),
      _Kind.staff => (
          AppColors.blush,
          AppColors.attention,
          'Name, phone, job, department or ward'
        ),
    };
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Search ${kind.label}',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: tint, borderRadius: BorderRadius.circular(14)),
              child: Icon(kind.icon, color: fg),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kind.label, style: text.titleMedium),
                  Text(hint, style: text.bodySmall),
                ],
              ),
            ),
            Text(Formatters.number(count),
                style: AppTypography.stat(26).copyWith(color: fg)),
          ],
        ),
      ),
    );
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
    final avatar = switch (h.kind) {
      _Kind.resident => ResidentAvatar(resident: h.resident!, size: 50),
      _Kind.donor => DonorAvatar(donor: h.donor!, size: 50),
      _Kind.visitor => MonogramAvatar(
          name: h.title,
          size: 50,
          background: AppColors.mist,
          foreground: AppColors.info),
      _Kind.staff => MonogramAvatar(
          name: h.member?.name ?? h.staff!.name,
          size: 50,
          background: h.member?.role.tint ?? AppColors.blush,
          foreground: h.member?.role.accent ?? AppColors.attention,
          image: switch (h.member?.photoUrl ?? h.staff?.photoUrl) {
            final url? => ThrottledNetworkImage(url),
            null => null,
          }),
    };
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
