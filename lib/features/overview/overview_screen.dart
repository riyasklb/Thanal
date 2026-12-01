import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/guests/donor.dart';
import '../../data/guests/guest_visit.dart';
import '../../data/insights/insights.dart';
import '../../data/models.dart';
import '../../data/staff/staff.dart';
import '../../state/app_scope.dart';
import '../admin/activity_screen.dart';
import '../donors/donor_profile_screen.dart';
import '../donors/donors_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/residents_screen.dart';
import '../rooms/rooms_screen.dart';
import '../shared/by_line.dart';
import '../search/global_search_screen.dart';
import '../shared/page_header.dart';
import '../staff/staff_screen.dart';
import '../visitors/visitor_records_screen.dart';
import '../visitors/visitors_screen.dart';
import 'mini_charts.dart';
import 'overview_parts.dart';
import 'overview_period.dart';
import 'overview_share.dart';

/// The whole house on one screen, for the super admin and managers:
/// key numbers (for today, this week or this month — always compared like
/// for like), beds, who is away, what needs attention, what is happening
/// now and the trends. Pull down or tap "Updated…" to refresh; "Share"
/// sends the trustees a counts-only summary.
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key});

  static Future<void> open(BuildContext context, {bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          settings: fromMenu ? menuRoute : null,
          builder: (_) => const OverviewScreen()));

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  OverviewPeriod _period = OverviewPeriod.today;
  final _attentionKey = GlobalKey();

  void _toAttention() {
    final c = _attentionKey.currentContext;
    if (c == null) return;
    Scrollable.ensureVisible(c,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        alignment: 0.04);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final now = DateTime.now();
    final d = _Data.collect(app, now, _period);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final cols = w >= 1000 ? 2 : 1;
          final tileCols = w >= 1000 ? 3 : w >= 640 ? 3 : 2;

          Widget grid(List<Widget> items, int n, {double gap = 14}) {
            if (n == 1) {
              return Column(children: [
                for (final (i, x) in items.indexed) ...[
                  if (i > 0) SizedBox(height: gap),
                  x,
                ],
              ]);
            }
            final rows = <Widget>[];
            for (var i = 0; i < items.length; i += n) {
              rows.add(IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < n; j++) ...[
                      if (j > 0) SizedBox(width: gap),
                      Expanded(
                          child: i + j < items.length
                              ? items[i + j]
                              : const SizedBox()),
                    ],
                  ],
                ),
              ));
            }
            return Column(children: [
              for (final (i, r) in rows.indexed) ...[
                if (i > 0) SizedBox(height: gap),
                r,
              ],
            ]);
          }

          final role = app.auth.role;
          final housePanels = <Widget>[
            if (role.seesResidents && app.rooms.loaded)
              _Panel(
                title: 'Beds',
                subtitle: d.bedsTotal == null
                    ? 'Rooms & beds'
                    : '${d.bedsFree} free of ${d.bedsTotal} · by building',
                icon: Icons.bed_outlined,
                action: ('Rooms', () => RoomsScreen.open(context)),
                child: BedsSummary(board: app.beds),
              ),
            _Panel(
              title: 'Out of the house',
              subtitle: d.away.isEmpty
                  ? 'Everyone is home'
                  : [
                      if (d.inHospital > 0) '${d.inHospital} in hospital',
                      if (d.onLeave > 0) '${d.onLeave} on leave',
                    ].join(' · '),
              icon: Icons.directions_walk_rounded,
              child: AwayList(
                items: d.away,
                onOpen: (r) => ResidentProfileScreen.open(context, r.id),
              ),
            ),
          ];

          return RefreshIndicator(
            color: AppColors.forest,
            onRefresh: app.refreshAll,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics()),
              padding: EdgeInsets.fromLTRB(20, 12, 20, bottom + 40),
              children: [
                _Hero(
                  data: d,
                  now: now,
                  updatedAt: app.dataAt,
                  onRefresh: app.refreshAll,
                  onShare: () => showShareSummary(
                      context, d.summary(app, now, _period)),
                ),
                const SizedBox(height: 22),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 10,
                  spacing: 12,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('At a glance', style: AppTypography.serif(24)),
                          Text(
                              'Compared with ${_period.comparedTo} · trends: ${_period.trendSpan}',
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                    PeriodSwitch(
                      value: _period,
                      onChanged: (p) => setState(() => _period = p),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                grid(_tiles(context, d), tileCols, gap: 12),
                const SizedBox(height: 26),
                grid([
                  KeyedSubtree(
                    key: _attentionKey,
                    child: _Panel(
                      title: 'Needs your attention',
                      subtitle: d.attention.isEmpty
                          ? 'Nothing waiting'
                          : '${d.attention.length} thing${d.attention.length == 1 ? '' : 's'} to look at',
                      icon: Icons.priority_high_rounded,
                      child: _AttentionList(items: d.attention),
                    ),
                  ),
                  _Panel(
                    title: 'Happening now',
                    subtitle: 'Today and the last few days',
                    icon: Icons.bolt_rounded,
                    action: role.seesActivity
                        ? ('Full log', () => ActivityScreen.open(context))
                        : null,
                    child: _Feed(items: d.feed, now: now),
                  ),
                ], cols),
                const SizedBox(height: 26),
                const _SectionTitle('The house'),
                const SizedBox(height: 12),
                grid(housePanels, housePanels.length == 1 ? 1 : cols),
                const SizedBox(height: 26),
                const _SectionTitle('Trends'),
                const SizedBox(height: 12),
                grid([
                  _Panel(
                    title: 'Donations',
                    subtitle:
                        '${Formatters.inr(d.yearMoney)} in the last 12 months',
                    icon: Icons.volunteer_activism_outlined,
                    action: ('Open', () => DonorsScreen.open(context)),
                    child: MiniBarChart(
                      data: d.moneyByMonth,
                      color: AppColors.gold,
                    ),
                  ),
                  _Panel(
                    title: 'Visits',
                    subtitle: 'Last 8 weeks · family and guests',
                    icon: Icons.how_to_reg_outlined,
                    action: ('Records', () => VisitorRecordsScreen.open(context)),
                    footer: const _Legend([
                      ('Family', AppColors.primary),
                      ('Guests & groups', AppColors.gold),
                    ]),
                    child: MiniBarChart(data: d.visitsByWeek),
                  ),
                  _Panel(
                    title: 'Who we care for',
                    subtitle:
                        '${Formatters.number(d.residents)} residents by type of care',
                    icon: Icons.diversity_1_outlined,
                    child: d.byCare.isEmpty
                        ? const _Empty('No residents yet.')
                        : ShareBars(rows: d.byCare),
                  ),
                  _Panel(
                    title: 'Admissions',
                    subtitle: '${d.yearAdmissions} in the last 12 months',
                    icon: Icons.person_add_alt_outlined,
                    child: MiniBarChart(
                      data: d.admissionsByMonth,
                      color: AppColors.forest,
                    ),
                  ),
                ], cols),
                const SizedBox(height: 26),
                const _SectionTitle('People'),
                const SizedBox(height: 12),
                grid([
                  _Panel(
                    title: 'New residents',
                    subtitle: 'Last 30 days',
                    icon: Icons.waving_hand_outlined,
                    child: _PeopleList(
                      empty: 'No admissions in the last 30 days.',
                      rows: [
                        for (final r in d.newResidents)
                          _PersonRow.resident(context, r,
                              '${r.careType.singular} · ${Formatters.relativeDay(r.admittedOn, now: now)}'),
                      ],
                    ),
                  ),
                  _Panel(
                    title: 'Top donors this year',
                    subtitle: 'By money given',
                    icon: Icons.emoji_events_outlined,
                    child: _PeopleList(
                      empty: 'No money recorded this year yet.',
                      rows: [
                        for (final (dn, amount) in d.topDonors)
                          _PersonRow.donor(context, dn, Formatters.inr(amount)),
                      ],
                    ),
                  ),
                  _Panel(
                    title: 'With us longest',
                    subtitle: 'Years at Gandhibhavan',
                    icon: Icons.favorite_border_rounded,
                    child: _PeopleList(
                      empty: 'No residents yet.',
                      rows: [
                        for (final r in d.longest)
                          _PersonRow.resident(context, r,
                              'Since ${Formatters.fullDate(r.admittedOn)}'),
                      ],
                    ),
                  ),
                ], w >= 1000 ? 3 : 1),
              ],
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _tiles(BuildContext context, _Data d) {
    final p = _period;
    final role = AppScope.read(context).auth.role;
    return [
      _Tile(
        label: 'Residents in care',
        value: Formatters.number(d.residents),
        detail: [
          if (d.admitted > 0) '+${d.admitted} ${p.phrase}',
          '${d.inHospital} in hospital',
          '${d.onLeave} on leave',
        ].join(' · '),
        icon: Icons.people_alt_outlined,
        tint: AppColors.sage,
        fg: AppColors.forest,
        trend: d.residentsTrend,
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const ResidentsScreen())),
      ),
      _Tile(
        label: d.urgent > 0 ? 'Need you now' : 'Things to look at',
        value: '${d.attention.length}',
        detail: d.attention.isEmpty
            ? 'All clear — nothing waiting'
            : [
                if (d.urgent > 0) '${d.urgent} health alert${d.urgent == 1 ? '' : 's'}',
                if (d.celebrations > 0) '${d.celebrations} birthday${d.celebrations == 1 ? '' : 's'}',
                if (d.followUps > 0) '${d.followUps} to follow up',
              ].join(' · '),
        icon: Icons.notifications_active_outlined,
        tint: d.urgent > 0 ? AppColors.attentionSoft : AppColors.successSoft,
        fg: d.urgent > 0 ? AppColors.attention : AppColors.success,
        emphasis: d.urgent > 0,
        onTap: _toAttention,
      ),
      if (p == OverviewPeriod.today)
        _Tile(
          label: 'In the house now',
          value: '${d.hereNow}',
          detail:
              '${d.visits} visit${d.visits == 1 ? '' : 's'} today${compareText(d.visits, d.visitsBefore, p)}',
          icon: Icons.door_front_door_outlined,
          tint: AppColors.mist,
          fg: AppColors.info,
          trend: d.visitsTrend,
          onTap: () => VisitorsScreen.open(context),
        )
      else
        _Tile(
          label: 'Visits ${p.phrase}',
          value: '${d.visits}',
          detail:
              '${d.hereNow} in the house now${compareText(d.visits, d.visitsBefore, p)}',
          icon: Icons.door_front_door_outlined,
          tint: AppColors.mist,
          fg: AppColors.info,
          trend: d.visitsTrend,
          onTap: () => VisitorRecordsScreen.open(context),
        ),
      if (role.seesDonations) ...[
        _Tile(
          label: 'Received ${p.phrase}',
          value: Formatters.inrShort(d.money),
          detail: d.money == 0 && d.moneyWholeBefore > 0
              ? 'Nothing yet · ${Formatters.inrShort(d.moneyWholeBefore)} ${p.previousName}'
              : '${d.gifts} gift${d.gifts == 1 ? '' : 's'}${compareText(d.money, d.moneyBefore, p)}',
          icon: Icons.currency_rupee_rounded,
          tint: AppColors.sand,
          fg: AppColors.goldDeep,
          trend: d.moneyTrend,
          trendColor: AppColors.gold,
          onTap: () => DonorsScreen.open(context),
        ),
        _Tile(
          label: 'Donors',
          value: Formatters.number(d.donors),
          detail: [
            if (d.newDonors > 0) '+${d.newDonors} new ${p.phrase}',
            '${d.donorsGave} gave ${p.phrase}',
          ].join(' · '),
          icon: Icons.volunteer_activism_outlined,
          tint: AppColors.blush,
          fg: AppColors.attention,
          trend: d.donorsTrend,
          trendColor: AppColors.attention,
          onTap: () => DonorsScreen.open(context),
        ),
      ],
      _Tile(
        label: 'Staff',
        value: Formatters.number(d.staff),
        detail: '${d.departments} department${d.departments == 1 ? '' : 's'}',
        icon: Icons.badge_outlined,
        tint: AppColors.cream,
        fg: AppColors.charcoal,
        onTap: () => StaffScreen.open(context),
      ),
    ];
  }
}

// ================================================================== data

class _AttentionItem {
  const _AttentionItem(this.icon, this.color, this.title, this.detail,
      this.onOpen);
  final IconData icon;
  final Color color;
  final String title;
  final String detail;
  final void Function(BuildContext) onOpen;
}

class _FeedItem {
  const _FeedItem(this.at, this.icon, this.color, this.text,
      {this.live = false, this.by, this.verb = 'By', this.byName});
  final DateTime at;

  /// Who did it (login id), how to say it, or a name kept as text.
  final String? by;
  final String verb;
  final String? byName;
  final IconData icon;
  final Color color;
  final String text;
  final bool live;
}

class _Data {
  _Data();

  int residents = 0,
      inHospital = 0,
      onLeave = 0,
      admittedThisMonth = 0,
      residentsFlagged = 0,
      alerts = 0,
      hereNow = 0,
      visitsWeek = 0,
      visitsLastWeek = 0,
      moneyMonth = 0,
      moneyLastMonth = 0,
      giftsMonth = 0,
      yearMoney = 0,
      donors = 0,
      donorsThisYear = 0,
      staff = 0,
      departments = 0,
      yearAdmissions = 0;

  // The chosen period, like for like.
  int admitted = 0,
      urgent = 0,
      celebrations = 0,
      followUps = 0,
      visits = 0,
      visitsBefore = 0,
      money = 0,
      moneyBefore = 0,
      moneyWholeBefore = 0,
      gifts = 0,
      newDonors = 0,
      donorsGave = 0;
  int? bedsTotal, bedsFree;
  List<double> residentsTrend = [],
      visitsTrend = [],
      moneyTrend = [],
      donorsTrend = [];
  List<AwayEntry> away = [];

  List<BarDatum> moneyByMonth = [];
  List<BarDatum> visitsByWeek = [];
  List<BarDatum> admissionsByMonth = [];
  List<(String, int, Color, IconData)> byCare = [];
  List<_AttentionItem> attention = [];
  List<_FeedItem> feed = [];
  List<Resident> newResidents = [];
  List<Resident> longest = [];
  List<(Donor, int)> topDonors = [];

  static const _mon = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

  static _Data collect(AppState app, DateTime now, OverviewPeriod period) {
    final d = _Data();
    final role = app.auth.role;
    final rs = app.store.items;
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month);
    final lastMonthStart = DateTime(now.year, now.month - 1);

    // ---- residents
    d.residents = rs.length;
    d.inHospital = rs.where((r) => r.status == ResidentStatus.hospital).length;
    d.onLeave = rs.where((r) => r.status == ResidentStatus.leave).length;
    d.admittedThisMonth =
        rs.where((r) => !r.admittedOn.isBefore(monthStart)).length;
    final alerts = app.store.alerts;
    d.alerts = alerts.length;
    d.residentsFlagged = alerts
        .where((a) => a.severity.rank <= AlertSeverity.high.rank)
        .map((a) => a.residentId)
        .toSet()
        .length;

    final care = <CareType, int>{};
    for (final r in rs) {
      care[r.careType] = (care[r.careType] ?? 0) + 1;
    }
    d.byCare = [
      for (final e in (care.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value))))
        (e.key.label, e.value, e.key.accent, e.key.icon)
    ];

    // Months: 12 buckets ending this month.
    final months = [
      for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i)
    ];
    int monthIndex(DateTime t) {
      final m = (t.year - months.first.year) * 12 + t.month - months.first.month;
      return m;
    }

    final adm = List.filled(12, 0);
    for (final r in rs) {
      final i = monthIndex(r.admittedOn);
      if (i >= 0 && i < 12) adm[i]++;
    }
    d.yearAdmissions = adm.fold(0, (s, x) => s + x);
    d.admissionsByMonth = [
      for (final (i, m) in months.indexed)
        BarDatum(_mon[m.month - 1], adm[i].toDouble(), tip: '${adm[i]}')
    ];

    // ---- gifts
    final gifts = role.seesDonations ? app.guests.gifts : <GuestVisit>[];
    final money = List.filled(12, 0);
    for (final g in gifts) {
      final i = monthIndex(g.checkIn!);
      if (i >= 0 && i < 12) money[i] += g.amount;
      if (!g.checkIn!.isBefore(monthStart)) {
        d.moneyMonth += g.amount;
        d.giftsMonth++;
      } else if (!g.checkIn!.isBefore(lastMonthStart)) {
        d.moneyLastMonth += g.amount;
      }
    }
    d.yearMoney = money.fold(0, (s, x) => s + x);
    d.moneyByMonth = [
      for (final (i, m) in months.indexed)
        BarDatum(_mon[m.month - 1], money[i].toDouble(),
            tip: _short(money[i]))
    ];

    // ---- donors
    final yearAgo = now.subtract(const Duration(days: 365));
    if (role.seesDonations) {
      d.donors = app.guests.donors.length;
      final byDonor = <String, int>{};
      for (final g in gifts) {
        if (g.donorId != null && g.checkIn!.isAfter(yearAgo)) {
          byDonor[g.donorId!] = (byDonor[g.donorId!] ?? 0) + g.amount;
        }
      }
      d.donorsThisYear = byDonor.length;
      d.topDonors = [
        for (final e in (byDonor.entries.where((e) => e.value > 0).toList()
              ..sort((a, b) => b.value.compareTo(a.value)))
            .take(5))
          if (app.guests.donorById(e.key) != null)
            (app.guests.donorById(e.key)!, e.value)
      ];
    }

    // ---- visits by week (Monday start), family + guests
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final weeks = [for (var i = 7; i >= 0; i--) monday.subtract(Duration(days: 7 * i))];
    final fam = List.filled(8, 0), gst = List.filled(8, 0);
    int weekIndex(DateTime t) {
      final day = DateTime(t.year, t.month, t.day);
      final diff = day.difference(weeks.first).inDays;
      return diff < 0 ? -1 : diff ~/ 7;
    }

    for (final r in rs) {
      for (final v in r.visits) {
        final i = weekIndex(v.checkIn);
        if (i >= 0 && i < 8) fam[i]++;
      }
    }
    final guestVisits = role.seesVisitors
        ? app.guests.all.where((g) =>
            g.inPerson &&
            g.checkIn != null &&
            (g.status == GuestStatus.done || g.status == GuestStatus.inHouse))
        : const <GuestVisit>[];
    for (final g in guestVisits) {
      final i = weekIndex(g.checkIn!);
      if (i >= 0 && i < 8) gst[i]++;
    }
    d.visitsWeek = fam[7] + gst[7];
    d.visitsLastWeek = fam[6] + gst[6];
    d.visitsByWeek = [
      for (var i = 0; i < 8; i++)
        BarDatum(
          i == 7 ? 'This wk' : '${weeks[i].day}/${weeks[i].month}',
          fam[i].toDouble(),
          second: gst[i].toDouble(),
          tip: '${fam[i] + gst[i]}',
        )
    ];
    d.hereNow = app.guests.peopleInHouse + app.store.visitsInProgress.length;

    // ---- staff
    d.staff = app.staff.total;
    d.departments =
        Department.values.where((x) => app.staff.countIn(x) > 0).length;

    // ---- people
    d.newResidents = (rs
            .where((r) => now.difference(r.admittedOn).inDays <= 30)
            .toList()
          ..sort((a, b) => b.admittedOn.compareTo(a.admittedOn)))
        .take(5)
        .toList();
    d.longest = (rs.toList()
          ..sort((a, b) => a.admittedOn.compareTo(b.admittedOn)))
        .take(5)
        .toList();

    // ---- needs attention
    final att = <_AttentionItem>[];
    final serious = alerts
        .where((a) => a.severity.rank <= AlertSeverity.medium.rank)
        .toList()
      ..sort((a, b) => a.severity.rank.compareTo(b.severity.rank));
    for (final a in serious.take(5)) {
      final r = app.store.byId(a.residentId);
      if (r == null) continue;
      att.add(_AttentionItem(
        a.kind.icon,
        a.severity.color,
        '${r.displayName}: ${a.title}',
        a.severity.label,
        (c) => ResidentProfileScreen.open(c, r.id),
      ));
    }
    d.urgent = att.length;
    for (final r in app.store.upcomingBirthdays(7)) {
      final days = r.daysToBirthday(now);
      att.add(_AttentionItem(
        Icons.cake_outlined,
        AppColors.attention,
        '${r.displayName} turns ${r.age + (days == 0 ? 0 : 1)}',
        days == 0 ? 'Today' : 'In $days day${days == 1 ? '' : 's'}',
        (c) => ResidentProfileScreen.open(c, r.id),
      ));
    }
    d.celebrations = att.length - d.urgent;
    for (final r in rs) {
      final fam = r.visits.where((v) => v.purpose == VisitPurpose.family);
      if (fam.isEmpty) continue;
      final last = fam
          .map((v) => v.checkIn)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      final days = now.difference(last).inDays;
      if (days >= 60) {
        att.add(_AttentionItem(
          Icons.family_restroom_outlined,
          AppColors.warning,
          'No family visit for ${r.displayName}',
          '$days days since the last one',
          (c) => ResidentProfileScreen.open(c, r.id, tab: 2),
        ));
      }
    }
    if (role.seesDonations) {
      for (final dn in app.guests.donors) {
        final i = DonorInsight.of(dn, app.guests.recordFor(dn.id), now);
        final soon =
            dn.remember.where((x) => x.daysFrom(now) <= 7).firstOrNull;
        if (soon != null) {
          final days = soon.daysFrom(now);
          att.add(_AttentionItem(
            Icons.event_repeat_outlined,
            AppColors.goldDeep,
            '${dn.who}: ${soon.label}',
            days == 0 ? 'Today' : 'In $days day${days == 1 ? '' : 's'}',
            (c) => DonorProfileScreen.open(c, dn.id),
          ));
        } else if (i.next != null && i.next!.startsWith('Send a thank-you')) {
          att.add(_AttentionItem(
            Icons.favorite_border_rounded,
            AppColors.goldDeep,
            'Thank ${dn.who}',
            i.next!.replaceFirst('Send a thank-you for the ', 'For the '),
            (c) => DonorProfileScreen.open(c, dn.id),
          ));
        }
      }
      for (final g in app.guests.gifts.where((g) =>
          g.donorId == null &&
          !g.thanked &&
          g.phone.length == 10 &&
          now.difference(g.checkIn!).inDays <= 14)) {
        att.add(_AttentionItem(
          Icons.favorite_border_rounded,
          AppColors.goldDeep,
          'Thank ${g.who.isEmpty ? 'a donor' : g.who}',
          '${g.amount > 0 ? Formatters.inr(g.amount) : g.purpose.label} · ${Formatters.relativeDay(g.checkIn!, now: now)}',
          (c) => DonorsScreen.open(c),
        ));
      }
    }
    if (role.seesVisitors) {
      final records = VisitorRecord.group(
          guests: app.guests.all, residents: const [], donors: app.guests.donors);
      for (final v in records) {
        final i = VisitorInsight.of(v, now);
        if (i.next != null && i.next!.startsWith('They came to enquire')) {
          att.add(_AttentionItem(
            Icons.help_outline_rounded,
            AppColors.info,
            'Follow up ${v.name}’s enquiry',
            'Came ${Formatters.relativeDay(v.last, now: now)}',
            (c) => VisitorRecordsScreen.open(c),
          ));
        }
      }
    }
    d.attention = att;
    d.followUps = att.length - d.urgent - d.celebrations;

    // ---- happening now / recently
    final feed = <_FeedItem>[];
    final since = today.subtract(const Duration(days: 3));
    for (final g in app.guests.inHouse) {
      feed.add(_FeedItem(g.checkIn ?? now, g.purpose.icon, AppColors.success,
          '${g.who} is here · ${g.purpose.label.toLowerCase()}${g.groupSize > 1 ? ' · ${g.groupSize} people' : ''}',
          live: true, by: g.checkedInBy ?? g.by, verb: 'Let in by'));
    }
    for (final (r, v) in app.store.visitsInProgress) {
      feed.add(_FeedItem(v.checkIn, Icons.family_restroom_outlined,
          AppColors.success,
          '${v.visitorName} is with ${r.displayName} (${v.relation.toLowerCase()})',
          live: true, by: v.by, verb: 'Let in by'));
    }
    for (final r in rs.where((r) => r.admittedOn.isAfter(since))) {
      feed.add(_FeedItem(r.admittedOn, Icons.person_add_alt_outlined,
          AppColors.forest, '${r.displayName} was admitted · ${r.careType.singular}',
          by: r.admittedBy, verb: 'Admitted by'));
    }
    for (final g in gifts.where((g) => g.checkIn!.isAfter(since))) {
      feed.add(_FeedItem(
          g.checkIn!,
          g.purpose.icon,
          AppColors.goldDeep,
          '${g.who.isEmpty ? 'A well-wisher' : g.who} gave '
          '${g.amount > 0 ? Formatters.inr(g.amount) : g.summary.toLowerCase()}',
          by: g.receivedBy ?? g.by, verb: 'Received by'));
    }
    for (final g in guestVisits.where((g) =>
        g.status == GuestStatus.done &&
        !g.purpose.gives &&
        g.checkIn!.isAfter(since))) {
      feed.add(_FeedItem(g.checkIn!, g.purpose.icon, AppColors.info,
          '${g.who} visited · ${g.purpose.label.toLowerCase()}',
          by: g.checkedInBy ?? g.by, verb: 'Let in by'));
    }
    for (final r in rs) {
      for (final v in r.visits.where((v) => !v.isActive && v.checkIn.isAfter(since))) {
        feed.add(_FeedItem(v.checkIn, Icons.family_restroom_outlined,
            AppColors.primary, '${v.visitorName} visited ${r.displayName}',
            by: v.by, verb: 'Let in by'));
      }
      for (final n in r.timeline.where((t) =>
          t.kind != ActivityKind.admission && t.at.isAfter(since))) {
        feed.add(_FeedItem(n.at, n.kind.icon, AppColors.textSecondary,
            '${r.displayName}: ${n.title}', by: n.by));
      }
      for (final v in r.vitalsHistory.where((v) => v.takenAt.isAfter(since))) {
        feed.add(_FeedItem(v.takenAt, Icons.monitor_heart_outlined,
            AppColors.info, 'Vitals for ${r.displayName} · BP ${v.bloodPressure}',
            by: v.by, verb: 'Taken by', byName: v.takenBy));
      }
    }
    feed.sort((a, b) {
      if (a.live != b.live) return a.live ? -1 : 1;
      return b.at.compareTo(a.at);
    });
    d.feed = feed.take(14).toList();

    // ---- the chosen period, always compared like for like
    final pStart = period.start(now);
    final (bStart, bEnd) = period.sameStretchBefore(now);
    final (wStart, wEnd) = period.wholePrevious(now);
    final buckets = period.buckets(now);
    List<double> perBucket(Iterable<DateTime> times, [List<int>? weights]) {
      final out = List<double>.filled(buckets.length, 0);
      for (final (i, t) in times.indexed) {
        for (final (j, (a, b)) in buckets.indexed) {
          if (inRange(t, a, b)) {
            out[j] += weights == null ? 1 : weights[i];
            break;
          }
        }
      }
      return out;
    }

    d.admitted = rs.where((r) => !r.admittedOn.isBefore(pStart)).length;
    final everyone = [...rs, ...app.store.former];
    d.residentsTrend = [
      for (final (_, e) in buckets)
        everyone.where((r) {
          final end = e.isAfter(now) ? now : e;
          return r.admittedOn.isBefore(end) &&
              (!r.hasLeft || (r.leftOn != null && r.leftOn!.isAfter(end)));
        }).length.toDouble()
    ];

    final visitTimes = <DateTime>[
      for (final r in rs)
        for (final v in r.visits) v.checkIn,
      for (final g in guestVisits) g.checkIn!,
    ];
    d.visits = visitTimes.where((t) => !t.isBefore(pStart)).length;
    d.visitsBefore = visitTimes.where((t) => inRange(t, bStart, bEnd)).length;
    d.visitsTrend = perBucket(visitTimes);

    if (role.seesDonations) {
      for (final g in gifts) {
        final t = g.checkIn!;
        if (!t.isBefore(pStart)) {
          d.money += g.amount;
          d.gifts++;
        }
        if (inRange(t, bStart, bEnd)) d.moneyBefore += g.amount;
        if (inRange(t, wStart, wEnd)) d.moneyWholeBefore += g.amount;
      }
      d.moneyTrend = perBucket(
          [for (final g in gifts) g.checkIn!], [for (final g in gifts) g.amount]);
      d.newDonors =
          app.guests.donors.where((x) => !x.since.isBefore(pStart)).length;
      String giver(GuestVisit g) => g.donorId ?? 'visit-${g.id}';
      d.donorsGave = {
        for (final g in gifts)
          if (!g.checkIn!.isBefore(pStart)) giver(g)
      }.length;
      d.donorsTrend = [
        for (final (a, b) in buckets)
          {
            for (final g in gifts)
              if (inRange(g.checkIn!, a, b)) giver(g)
          }.length.toDouble()
      ];
    }

    // ---- who is away, and beds
    d.away = AwayEntry.collect(
        rs, role.seesHealth && app.care.loaded ? app.care.openTripFor : null);
    if (role.seesResidents && app.rooms.loaded) {
      final board = app.beds;
      if (board.sleeping.isNotEmpty) {
        d.bedsTotal = board.beds;
        d.bedsFree = board.free;
      }
    }
    return d;
  }

  /// Counts only, for the trustees.
  DailySummary summary(AppState app, DateTime now, OverviewPeriod p) {
    final buildings = <String, (int, int, int)>{};
    if (bedsTotal != null) {
      for (final u in app.beds.sleeping) {
        final name = u.room.block.trim().isEmpty ? u.room.name : u.room.block.trim();
        final (b, used, free) = buildings[name] ?? (0, 0, 0);
        buildings[name] = (b + u.beds, used + u.inUse, free + u.free);
      }
    }
    final soon = now.add(const Duration(days: 7));
    return DailySummary(
      at: now,
      periodLabel: p.label,
      periodPhrase: p.phrase,
      residents: residents,
      inHospital: inHospital,
      onLeave: onLeave,
      admitted: admitted,
      bedsTotal: bedsTotal,
      bedsFree: bedsFree,
      buildings: [
        for (final e in (buildings.entries.toList()
          ..sort((a, b) => b.value.$1.compareTo(a.value.$1))))
          (e.key, e.value.$1, e.value.$2, e.value.$3)
      ],
      hereNow: hereNow,
      visits: visits,
      money: money,
      gifts: gifts,
      donors: donors,
      newDonors: newDonors,
      staff: staff,
      departments: departments,
      comingUp: [
        for (final e in app.events.upcoming(now))
          if (e.startsAt.isBefore(soon)) (e.startsAt, e.title)
      ],
      preparedBy: app.auth.current?.name ?? 'Thanal',
      showMoney: app.auth.role.seesDonations,
    );
  }

  static String _short(int v) {
    if (v == 0) return '';
    if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(v >= 1000000 ? 0 : 1)}L';
    if (v >= 1000) return '₹${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}k';
    return '₹$v';
  }
}

// ================================================================ widgets

class _Hero extends StatelessWidget {
  const _Hero({
    required this.data,
    required this.now,
    required this.updatedAt,
    required this.onRefresh,
    required this.onShare,
  });
  final _Data data;
  final DateTime now;
  final DateTime? updatedAt;
  final Future<void> Function() onRefresh;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final route = ModalRoute.of(context);
    final canBack =
        (route?.canPop ?? false) && route?.settings.name != menuRoute.name;
    final d = data;
    final line = [
      '${Formatters.number(d.residents)} residents',
      if (d.hereNow > 0) '${d.hereNow} visiting now',
      if (d.attention.isNotEmpty) '${d.attention.length} things need you',
    ].join(' · ');
    final wide = MediaQuery.sizeOf(context).width >= 640;
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        UpdatedChip(at: updatedAt, onRefresh: onRefresh),
        Semantics(
          button: true,
          label: 'Share today’s summary',
          excludeSemantics: true,
          child: Material(
            color: AppColors.sun,
            shape: const StadiumBorder(),
            child: InkWell(
              key: const ValueKey('overview-share'),
              customBorder: const StadiumBorder(),
              onTap: onShare,
              child: const Padding(
                padding: EdgeInsets.fromLTRB(12, 8, 14, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.ios_share_rounded,
                        size: 16, color: AppColors.forest),
                    SizedBox(width: 6),
                    Text('Share today',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.forest)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(Formatters.longDate(now).toUpperCase(),
                        style: text.labelSmall?.copyWith(
                            color: AppColors.sun, letterSpacing: 1.2)),
                    const SizedBox(height: 4),
                    Text('Gandhibhavan today',
                        style:
                            AppTypography.serif(32, color: AppColors.ivory)),
                  ],
                ),
              ),
              if (wide) actions,
            ],
          ),
          const SizedBox(height: 6),
          Text(line,
              style: text.bodyMedium?.copyWith(
                  color: AppColors.ivory.withValues(alpha: 0.85))),
          if (!wide) ...[const SizedBox(height: 12), actions],
          const SizedBox(height: 16),
          Pressable(
            key: const ValueKey('overview-search'),
            onTap: () => GlobalSearchScreen.open(context),
            semanticLabel: 'Find anyone',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: AppColors.forest),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Find a resident, donor or visitor…',
                        style: text.bodyLarge
                            ?.copyWith(color: AppColors.textSecondary)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(text, style: AppTypography.serif(24)),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    required this.tint,
    required this.fg,
    this.onTap,
    this.trend,
    this.trendColor,
    this.emphasis = false,
  });

  final String label;
  final String value;
  final String detail;
  final IconData icon;
  final Color tint;
  final Color fg;
  final VoidCallback? onTap;

  /// Small trend line beside the number.
  final List<double>? trend;
  final Color? trendColor;

  /// Something urgent: a coloured edge so it stands out.
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final body = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
            color: emphasis
                ? AppColors.attention.withValues(alpha: 0.45)
                : AppColors.hairline,
            width: emphasis ? 1.4 : 1),
        boxShadow: emphasis
            ? [
                BoxShadow(
                    color: AppColors.attention.withValues(alpha: 0.10),
                    blurRadius: 18,
                    offset: const Offset(0, 6)),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    color: tint, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 20, color: fg),
              ),
              const Spacer(),
              if (onTap != null)
                const Icon(Icons.arrow_outward_rounded,
                    size: 18, color: AppColors.muted),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(value,
                        key: ValueKey(value),
                        style: AppTypography.stat(30)
                            .copyWith(color: AppColors.charcoal)),
                  ),
                ),
              ),
              if (trend != null && trend!.length > 1) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 96,
                  child: Sparkline(values: trend!, color: trendColor ?? fg),
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(label, style: text.titleSmall),
          const SizedBox(height: 4),
          Text(detail,
              style: text.bodySmall?.copyWith(fontSize: 12.5, height: 1.35)),
        ],
      ),
    );
    return onTap == null
        ? body
        : Pressable(onTap: onTap, semanticLabel: label, child: body);
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
    this.action,
    this.footer,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;
  final (String, VoidCallback)? action;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.hairline),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A1E293B), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.goldDeep),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    Text(subtitle, style: text.bodySmall),
                  ],
                ),
              ),
              if (action != null)
                TextButton(
                  onPressed: action!.$2,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary),
                  child: Text(action!.$1),
                ),
            ],
          ),
          const SizedBox(height: 16),
          child,
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.items);
  final List<(String, Color)> items;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 14,
        children: [
          for (final (l, c) in items)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                        color: c, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 6),
                Text(l,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
        ],
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(text, style: Theme.of(context).textTheme.bodySmall),
      );
}

class _AttentionList extends StatelessWidget {
  const _AttentionList({required this.items});
  final List<_AttentionItem> items;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (items.isEmpty) {
      return Row(
        children: [
          const Icon(Icons.verified_outlined, color: AppColors.success),
          const SizedBox(width: 10),
          Expanded(
            child: Text('All clear — nothing needs you right now.',
                style: text.bodyMedium),
          ),
        ],
      );
    }
    return Column(
      children: [
        for (final i in items.take(8))
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => i.onOpen(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: i.color.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(i.icon, size: 18, color: i.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelLarge?.copyWith(fontSize: 14)),
                        Text(i.detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.muted),
                ],
              ),
            ),
          ),
        if (items.length > 8)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('+${items.length - 8} more', style: text.bodySmall),
          ),
      ],
    );
  }
}

class _Feed extends StatelessWidget {
  const _Feed({required this.items, required this.now});
  final List<_FeedItem> items;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (items.isEmpty) {
      return const _Empty('Quiet — nothing recorded in the last few days.');
    }
    return Column(
      children: [
        for (final f in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Icon(f.icon, size: 18, color: f.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(
                              color: AppColors.charcoal, fontSize: 13.5)),
                      ByLine(f.by,
                          verb: f.verb, at: f.at, fallback: f.byName),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (f.live)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.successSoft,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: const Text('NOW',
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.success)),
                  )
                else
                  Text(_ago(f.at),
                      style: text.bodySmall?.copyWith(fontSize: 12)),
              ],
            ),
          ),
      ],
    );
  }

  String _ago(DateTime t) {
    final m = now.difference(t).inMinutes;
    if (m < 60) return '${m < 1 ? 1 : m}m';
    if (m < 60 * 24) return '${m ~/ 60}h';
    return Formatters.relativeDay(t, now: now);
  }
}

class _PeopleList extends StatelessWidget {
  const _PeopleList({required this.rows, required this.empty});
  final List<Widget> rows;
  final String empty;

  @override
  Widget build(BuildContext context) =>
      rows.isEmpty ? _Empty(empty) : Column(children: rows);
}

class _PersonRow extends StatelessWidget {
  const _PersonRow(
      {required this.avatar,
      required this.name,
      required this.detail,
      required this.onTap});

  factory _PersonRow.resident(BuildContext context, Resident r, String detail) =>
      _PersonRow(
        avatar: ResidentAvatar(resident: r, size: 38),
        name: r.displayName,
        detail: detail,
        onTap: () => ResidentProfileScreen.open(context, r.id),
      );

  factory _PersonRow.donor(BuildContext context, Donor d, String detail) =>
      _PersonRow(
        avatar: CircleAvatar(
          radius: 19,
          backgroundColor: AppColors.sand,
          child: Text(d.initials,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.goldDeep)),
        ),
        name: d.who,
        detail: detail,
        onTap: () => DonorProfileScreen.open(context, d.id),
      );

  final Widget avatar;
  final String name;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelLarge?.copyWith(fontSize: 14)),
            ),
            Text(detail, style: text.bodySmall?.copyWith(fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}
