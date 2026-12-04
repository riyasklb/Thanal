import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/guests/guest_visit.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../donors/donor_profile_screen.dart';
import '../donors/donors_screen.dart';
import '../shared/by_line.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/sheets/visitor_sheets.dart';
import '../residents/widgets/profile_parts.dart';
import '../shared/page_header.dart';
import 'guest_sheets.dart';
import 'visitor_records_screen.dart';
import 'auto_checkout.dart';

/// Gate & reception: everyone who comes in — family visiting a resident,
/// and guests visiting the house (donors, meal sponsors, groups, volunteers).
class VisitorsScreen extends StatefulWidget {
  const VisitorsScreen({super.key, this.initialTab = 0, this.asTab = false});

  final int initialTab;

  /// Shown as a bottom-nav tab (front office): no back button, and room
  /// for the nav bar.
  final bool asTab;

  /// [fromMenu]: opened from the tablet side menu (no back arrow).
  static Future<void> open(BuildContext context,
          {int tab = 0, bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          settings: fromMenu ? menuRoute : null,
          builder: (_) => VisitorsScreen(initialTab: tab)));

  @override
  State<VisitorsScreen> createState() => _VisitorsScreenState();
}

enum _HistoryFilter { all, family, guests, gifts }

class _VisitorsScreenState extends State<VisitorsScreen> {
  late int _tab = widget.initialTab;
  _HistoryFilter _filter = _HistoryFilter.all;
  late final Timer _tick =
      Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final guests = app.guests;
    final store = app.store;
    final now = DateTime.now();

    final liveFamily = store.visitsInProgress;
    final liveGuests = guests.inHouse;
    final people = guests.peopleInHouse + liveFamily.length;
    final expectedToday = guests.expectedOn(now);
    final givenToday =
        guests.doneOn(now).where((g) => g.purpose.gives).length;

    final navSpace =
        widget.asTab ? FloatingNavBar.occupiedHeight(context) - 8 : 0.0;
    // Wide tablet page: Now and Expected side by side.
    final board = Breakpoints.useSidebar(context) &&
        MediaQuery.sizeOf(context).width - 140 >= 860;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: navSpace),
        child: FloatingActionButton.extended(
        key: const ValueKey('visitor-check-in'),
        onPressed: () async {
          await showCheckInChooser(context);
          if (mounted) setState(() => _tab = 0);
        },
        backgroundColor: AppColors.forest,
        foregroundColor: AppColors.ivory,
        icon: const Icon(Icons.login_rounded),
        label: const Text('Check in'),
      ),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 100 + navSpace),
          children: [
            PageHeader(
              showBack: !widget.asTab,
              title: 'Visitors',
              subtitle: 'Gate & reception · ${Formatters.dayDate(now)}',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (app.auth.role.seesDonations) ...[
                  IconButton(
                    tooltip: 'Donors',
                    onPressed: () => DonorsScreen.open(context),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.cream,
                      minimumSize:
                          const Size(AppSpacing.minTouch, AppSpacing.minTouch),
                    ),
                    icon: const Icon(Icons.volunteer_activism_outlined,
                        color: AppColors.forest),
                  ),
                  const SizedBox(width: 8),
                  ],
                  IconButton(
                    key: const ValueKey('open-visitor-records'),
                    tooltip: 'Visitor records',
                    onPressed: () => VisitorRecordsScreen.open(context),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.cream,
                      minimumSize:
                          const Size(AppSpacing.minTouch, AppSpacing.minTouch),
                    ),
                    icon: const Icon(Icons.manage_search_rounded,
                        color: AppColors.forest),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Book a visit',
                    onPressed: () => showGuestSheet(context, booking: true),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.cream,
                      minimumSize:
                          const Size(AppSpacing.minTouch, AppSpacing.minTouch),
                    ),
                    icon: const Icon(Icons.event_available_outlined,
                        color: AppColors.forest),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Row(
                children: [
                  _Stat(
                      value: '$people',
                      label: 'In the house',
                      icon: Icons.groups_2_outlined,
                      onTap: () => setState(() => _tab = 0)),
                  const SizedBox(width: 10),
                  _Stat(
                      value: '${expectedToday.length}',
                      label: 'Expected today',
                      icon: Icons.schedule_rounded,
                      onTap: () => setState(() => _tab = 1)),
                  const SizedBox(width: 10),
                  _Stat(
                      value: '$givenToday',
                      label: 'Gifts today',
                      icon: Icons.volunteer_activism_outlined,
                      onTap: () => setState(() {
                            _tab = 2;
                            _filter = _HistoryFilter.gifts;
                          })),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: AutoCheckoutBar(),
            ),
            if (board) ...[
              // Tablet: today's gate as a board — who is in, who is coming.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: _Tabs(
                  index: _tab == 2 ? 1 : 0,
                  labels: const ['Today', 'History'],
                  onChanged: (i) => setState(() => _tab = i == 1 ? 2 : 0),
                ),
              ),
              if (_tab == 2)
                ..._history(context, now)
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _BoardTitle(
                              title: 'In the house now',
                              count: liveGuests.length + liveFamily.length,
                              icon: Icons.groups_2_outlined),
                          ..._now(context, liveGuests, liveFamily),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _BoardTitle(
                              title: 'Expected',
                              count: guests.expected.length,
                              icon: Icons.schedule_rounded),
                          ..._expected(context, guests.expected, now),
                        ],
                      ),
                    ),
                  ],
                ),
            ] else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: _Tabs(
                index: _tab,
                labels: [
                  'Now${liveGuests.length + liveFamily.length > 0 ? ' · ${liveGuests.length + liveFamily.length}' : ''}',
                  'Expected${guests.expected.isNotEmpty ? ' · ${guests.expected.length}' : ''}',
                  'History',
                ],
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),
            ...switch (_tab) {
              0 => _now(context, liveGuests, liveFamily),
              1 => _expected(context, guests.expected, now),
              _ => _history(context, now),
            },
            ],
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ Now

  List<Widget> _now(BuildContext context, List<GuestVisit> guests,
      List<(Resident, Visit)> family) {
    if (guests.isEmpty && family.isEmpty) {
      return [
        const _Pad(SoftEmpty(
            icon: Icons.door_front_door_outlined,
            text: 'Nobody is visiting right now. Tap “Check in” when someone arrives.')),
      ];
    }
    return [
      if (guests.isNotEmpty) ...[
        _SectionLabel('Guests & well-wishers', guests.length),
        for (final g in guests)
          _Pad(_GuestNowCard(guest: g), bottom: 10),
      ],
      if (family.isNotEmpty) ...[
        _SectionLabel('Visiting residents', family.length),
        _Pad(InfoCard(children: [
          for (var i = 0; i < family.length; i++)
            _LiveRow(
                resident: family[i].$1,
                visit: family[i].$2,
                last: i == family.length - 1),
        ])),
      ],
    ];
  }

  // ------------------------------------------------------------- Expected

  List<Widget> _expected(
      BuildContext context, List<GuestVisit> list, DateTime now) {
    if (list.isEmpty) {
      return [
        _Pad(Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SoftEmpty(
                icon: Icons.event_busy_outlined,
                text: 'No visits booked. When a sponsor or group calls ahead, book them here.'),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => showGuestSheet(context, booking: true),
              icon: const Icon(Icons.event_available_outlined),
              label: const Text('Book a visit'),
            ),
          ],
        )),
      ];
    }
    final groups = <String, List<GuestVisit>>{};
    for (final g in list) {
      (groups[Formatters.relativeDay(g.expectedAt!, now: now)] ??= []).add(g);
    }
    return [
      for (final e in groups.entries) ...[
        _SectionLabel(e.key, e.value.length),
        for (final g in e.value)
          _Pad(_ExpectedCard(guest: g, now: now), bottom: 10),
      ],
    ];
  }

  // -------------------------------------------------------------- History

  List<Widget> _history(BuildContext context, DateTime now) {
    final app = AppScope.of(context);
    final weekAgo = now.subtract(const Duration(days: 7));
    final guests = app.guests.history
        .where((g) => g.checkIn!.isAfter(weekAgo))
        .toList();
    final family = <(Resident, Visit)>[
      for (var d = 0; d < 7; d++)
        ...app.store
            .visitsOn(now.subtract(Duration(days: d)))
            .where((e) => !e.$2.isActive),
    ];

    final gifts = guests.where((g) => g.purpose.gives).toList();
    final total = gifts.fold(0, (s, g) => s + g.amount);
    final meals = gifts.where((g) => g.purpose == GuestPurpose.sponsorMeal).length;

    final entries = <(DateTime, Widget)>[
      if (_filter != _HistoryFilter.family)
        for (final g in guests)
          if (_filter != _HistoryFilter.gifts || g.purpose.gives)
            (g.checkIn!, _GuestHistoryTile(guest: g)),
      if (_filter == _HistoryFilter.all || _filter == _HistoryFilter.family)
        for (final (r, v) in family)
          (v.checkIn, _FamilyHistoryTile(resident: r, visit: v)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    final byDay = <String, List<Widget>>{};
    for (final (t, w) in entries) {
      (byDay[Formatters.relativeDay(t, now: now)] ??= []).add(w);
    }

    return [
      _Pad(_WeekSummary(
          gifts: gifts.length, total: total, meals: meals,
          visits: guests.length + family.length)),
      SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          children: [
            for (final (f, label) in const [
              (_HistoryFilter.all, 'All'),
              (_HistoryFilter.family, 'Family'),
              (_HistoryFilter.guests, 'Guests'),
              (_HistoryFilter.gifts, 'Gifts & meals'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _filter == f,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _filter = f),
                  selectedColor: AppColors.forest,
                  backgroundColor: AppColors.surface,
                  labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _filter == f ? AppColors.ivory : AppColors.charcoal),
                  side: BorderSide(
                      color: _filter == f ? AppColors.forest : AppColors.hairline),
                  shape: const StadiumBorder(),
                ),
              ),
          ],
        ),
      ),
      _Pad(
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: OutlinedButton.icon(
            onPressed: () => VisitorRecordsScreen.open(context),
            icon: const Icon(Icons.manage_search_rounded),
            label: const Text('Older visits & every visitor’s record'),
          ),
        ),
      ),
      if (entries.isEmpty)
        const _Pad(SoftEmpty(
            icon: Icons.history_rounded, text: 'Nothing in the last 7 days.')),
      for (final e in byDay.entries) ...[
        _SectionLabel(e.key, e.value.length),
        _Pad(InfoCard(children: e.value)),
      ],
    ];
  }
}

// ------------------------------------------------------------------ Parts

class _Pad extends StatelessWidget {
  const _Pad(this.child, {this.bottom = 0});
  final Widget child;
  final double bottom;

  @override
  Widget build(BuildContext context) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottom), child: child);
}

/// Column heading on the tablet gate board.
class _BoardTitle extends StatelessWidget {
  const _BoardTitle(
      {required this.title, required this.count, required this.icon});

  final String title;
  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
                gradient: AppColors.greenGradient, shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: AppColors.sun),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: AppTypography.serif(22, height: 1.1)),
          ),
          if (count > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.sand,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text('$count',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.goldDeep)),
            ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label, this.count);
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
      child: Text('${label.toUpperCase()} · $count', style: text.labelSmall),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(
      {required this.value,
      required this.label,
      required this.icon,
      required this.onTap});

  final String value;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Pressable(
        onTap: onTap,
        semanticLabel: '$value $label',
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: AppColors.goldDeep),
              const SizedBox(height: 6),
              Text(value,
                  style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800, height: 1.1)),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs(
      {required this.index, required this.labels, required this.onChanged});

  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                selected: i == index,
                button: true,
                child: GestureDetector(
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == index ? AppColors.forest : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(labels[i],
                        style: text.labelLarge?.copyWith(
                            fontSize: 13.5,
                            color: i == index
                                ? AppColors.ivory
                                : AppColors.textSecondary)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PurposeBadge extends StatelessWidget {
  const _PurposeBadge(this.purpose, {this.size = 44});
  final GuestPurpose purpose;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: purpose.tint, shape: BoxShape.circle),
        child: Icon(purpose.icon, size: size * 0.48, color: purpose.accent),
      );
}

/// A guest in the house now — who, what for, escort, pass, check out.
class _GuestNowCard extends StatelessWidget {
  const _GuestNowCard({required this.guest});
  final GuestVisit guest;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final g = guest;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PurposeBadge(g.purpose),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: g.donorId == null
                      ? null
                      : () => DonorProfileScreen.open(context, g.donorId!),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DonorName(g,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700, fontSize: 15)),
                    Text(
                        '${g.purpose.label}${g.groupSize > 1 ? ' · ${g.groupSize} people' : ''}',
                        style: text.bodySmall?.copyWith(fontSize: 12.5)),
                    ByLine(g.checkedInBy ?? g.by,
                        verb: 'Let in by', at: g.checkIn, timeOnly: true),
                  ],
                ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  gradient: AppColors.greenGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text('PASS',
                        style: text.labelSmall?.copyWith(
                            color: AppColors.goldLight,
                            fontSize: 9,
                            letterSpacing: 1)),
                    Text('${g.passNo}',
                        style: AppTypography.figure(20, color: AppColors.sun)),
                  ],
                ),
              ),
            ],
          ),
          if (g.summary != g.purpose.label) ...[
            const SizedBox(height: 10),
            Text(g.summary,
                style: text.bodyMedium?.copyWith(color: AppColors.charcoal)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                    color: AppColors.success, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                    'In since ${Formatters.time(g.checkIn!)} · ${Formatters.duration(g.duration)}${g.escort.isEmpty ? '' : ' · with ${g.escort}'}',
                    style: text.labelMedium?.copyWith(
                        fontSize: 12, color: AppColors.forest)),
              ),
              if (g.photoConsent)
                const Tooltip(
                  message: 'Photos allowed (no faces)',
                  child: Icon(Icons.photo_camera_outlined,
                      size: 16, color: AppColors.muted),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 13),
            child: AutoOutHint(checkIn: g.checkIn!),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: ValueKey('checkout-${g.id}'),
              onPressed: () => showGuestCheckOutSheet(context, g),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: Text(g.purpose.gives ? 'Check out & thank' : 'Check out'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.sun,
                foregroundColor: AppColors.charcoal,
                minimumSize: const Size.fromHeight(44),
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A booked visit — time, who, what, and the "Arrived" action.
class _ExpectedCard extends StatelessWidget {
  const _ExpectedCard({required this.guest, required this.now});
  final GuestVisit guest;
  final DateTime now;

  Future<void> _more(BuildContext context) async {
    final g = guest;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.ivory,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (g.phone.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.call_outlined, color: AppColors.forest),
                title: Text('Call ${g.name.isEmpty ? g.who : g.name}'),
                subtitle: Text(g.phone),
                onTap: () => Navigator.pop(c, 'call'),
              ),
            ListTile(
              leading: const Icon(Icons.event_busy_outlined,
                  color: AppColors.attention),
              title: const Text('Cancel this booking',
                  style: TextStyle(color: AppColors.attention)),
              onTap: () => Navigator.pop(c, 'cancel'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    final guests = AppScope.read(context).guests;
    if (choice == 'call') await callGuest(g);
    if (choice == 'cancel') {
      await guests.cancel(g.id);
      if (context.mounted) {
        showToast('The booking for ${g.who} is cancelled.',
            title: 'Booking cancelled', tone: ToastTone.info);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final g = guest;
    final at = g.expectedAt!;
    final mins = at.difference(now).inMinutes;
    final today = at.year == now.year && at.month == now.month && at.day == now.day;
    final status = !today
        ? null
        : mins < -10
            ? ('Running late · ${-mins} min', AppColors.attention)
            : mins <= 15
                ? ('Arriving now', AppColors.success)
                : mins < 120
                    ? ('In $mins min', AppColors.goldDeep)
                    : null;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 64,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(Formatters.time(at).split(' ').first,
                        style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800, height: 1.1)),
                    Text(Formatters.time(at).split(' ').last,
                        style: text.bodySmall),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.who,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(g.purpose.icon, size: 14, color: g.purpose.accent),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                              '${g.purpose.label}${g.groupSize > 1 ? ' · ${g.groupSize} people' : ''}',
                              style: text.bodySmall?.copyWith(fontSize: 12.5)),
                        ),
                      ],
                    ),
                    if (g.summary != g.purpose.label) ...[
                      const SizedBox(height: 6),
                      Text(g.summary,
                          style: text.bodyMedium
                              ?.copyWith(color: AppColors.charcoal, fontSize: 13.5)),
                    ],
                    if (g.amount > 0) ...[
                      const SizedBox(height: 4),
                      Text('${Formatters.inr(g.amount)} pledged',
                          style: text.labelMedium
                              ?.copyWith(color: AppColors.goldDeep)),
                    ],
                    ByLine(g.by, verb: 'Booked by'),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'More',
                onPressed: () => _more(context),
                icon: const Icon(Icons.more_horiz_rounded,
                    color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (status != null)
                Expanded(
                  child: Text(status.$1,
                      style: text.labelMedium?.copyWith(color: status.$2)),
                )
              else
                const Spacer(),
              if (today)
                FilledButton.icon(
                  onPressed: () => showArriveSheet(context, g),
                  icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                  label: const Text('Arrived'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.forest,
                    foregroundColor: AppColors.ivory,
                    minimumSize: const Size(0, 42),
                    shape: const StadiumBorder(),
                  ),
                )
              else if (g.phone.isNotEmpty)
                TextButton.icon(
                  onPressed: () => callGuest(g),
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: const Text('Call to confirm'),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GuestHistoryTile extends StatelessWidget {
  const _GuestHistoryTile({required this.guest});
  final GuestVisit guest;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final g = guest;
    final canThank = g.phone.length == 10 && !g.thanked;
    return InkWell(
      onTap: g.donorId == null
          ? null
          : () => DonorProfileScreen.open(context, g.donorId!),
      child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PurposeBadge(g.purpose, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DonorName(g,
                    style: text.labelLarge?.copyWith(fontSize: 14)),
                Text(g.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(fontSize: 12.5)),
                const SizedBox(height: 2),
                Text(
                    [
                      Formatters.time(g.checkIn!),
                      if (g.groupSize > 1) '${g.groupSize} people',
                      if (g.amount > 0) Formatters.inr(g.amount),
                      if (g.receiptNo.isNotEmpty) g.receiptNo,
                    ].join(' · '),
                    style: text.bodySmall?.copyWith(
                        fontSize: 11.5, color: AppColors.textSecondary)),
                if (g.receivedBy != null)
                  ByLine(g.receivedBy, verb: 'Received by')
                else
                  ByLine(g.checkedInBy ?? g.by, verb: 'Let in by'),
                if (g.autoCheckedOut && g.checkOut != null)
                  AutoCheckedOutLine(checkIn: g.checkIn!, checkOut: g.checkOut!)
                else if (g.checkOut != null &&
                    g.checkedOutBy != null &&
                    g.checkedOutBy != (g.receivedBy ?? g.checkedInBy ?? g.by))
                  ByLine(g.checkedOutBy,
                      verb: 'Seen out by', at: g.checkOut, timeOnly: true),
              ],
            ),
          ),
          if (g.thanked)
            const Padding(
              padding: EdgeInsets.only(top: 4, left: 6),
              child: Tooltip(
                message: 'Thanked',
                child: Icon(Icons.favorite_rounded,
                    size: 18, color: AppColors.gold),
              ),
            )
          else if (canThank && g.purpose.gives)
            TextButton(
              onPressed: () async {
                final guests = AppScope.read(context).guests;
                if (await sendThankYou(g)) await guests.markThanked(g.id);
              },
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  visualDensity: VisualDensity.compact),
              child: const Text('Thank'),
            ),
        ],
      ),
    ),
    );
  }
}

class _FamilyHistoryTile extends StatelessWidget {
  const _FamilyHistoryTile({required this.resident, required this.visit});
  final Resident resident;
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = visit;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => ResidentProfileScreen.open(context, resident.id, tab: 2),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            children: [
              ResidentAvatar(resident: resident, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${v.visitorName} → ${resident.displayName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelLarge?.copyWith(fontSize: 14)),
                    Text(
                        '${v.relation} · ${v.purpose.label} · ${Formatters.time(v.checkIn)}${v.checkOut == null ? '' : ' · ${Formatters.duration(v.duration)}'}',
                        style: text.bodySmall?.copyWith(fontSize: 12.5)),
                    ByLine(v.by, verb: 'Let in by'),
                    if (v.autoCheckedOut && v.checkOut != null)
                      AutoCheckedOutLine(checkIn: v.checkIn, checkOut: v.checkOut!),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekSummary extends StatelessWidget {
  const _WeekSummary(
      {required this.gifts,
      required this.total,
      required this.meals,
      required this.visits});

  final int gifts;
  final int total;
  final int meals;
  final int visits;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget cell(String v, String l, {int flex = 1}) => Expanded(
          flex: flex,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(v,
                  style: text.titleMedium?.copyWith(
                      color: AppColors.ivory, fontWeight: FontWeight.w800)),
              Text(l,
                  style: text.bodySmall?.copyWith(
                      color: AppColors.ivory.withValues(alpha: 0.75),
                      fontSize: 11.5)),
            ],
          ),
        );
    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.greenGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('LAST 7 DAYS',
              style: text.labelSmall?.copyWith(color: AppColors.goldLight)),
          const SizedBox(height: 10),
          Row(
            children: [
              cell('$visits', 'Visits', flex: 4),
              cell('$gifts', 'Gifts', flex: 4),
              cell('$meals', 'Meals', flex: 4),
              cell(total > 0 ? Formatters.inr(total) : '—', 'Received',
                  flex: 6),
            ],
          ),
        ],
      ),
    );
  }
}

/// A family member / official with a resident right now.
class _LiveRow extends StatelessWidget {
  const _LiveRow(
      {required this.resident, required this.visit, required this.last});

  final Resident resident;
  final Visit visit;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              GestureDetector(
                onTap: () =>
                    ResidentProfileScreen.open(context, resident.id, tab: 2),
                child: ResidentAvatar(resident: resident, size: 44),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(visit.visitorName,
                        style: text.titleSmall?.copyWith(fontSize: 14.5)),
                    Text(
                        '${visit.relation} · visiting ${resident.displayName}',
                        style: text.bodySmall?.copyWith(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Text(
                        'In since ${Formatters.time(visit.checkIn)} · ${Formatters.duration(visit.duration)}',
                        style: text.labelMedium?.copyWith(
                            fontSize: 11.5, color: AppColors.forest)),
                    AutoOutHint(checkIn: visit.checkIn),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () => showCheckOutSheet(context, resident, visit),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.forest,
                  side: const BorderSide(color: AppColors.forest),
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: text.labelMedium,
                ),
                child: const Text('Check out'),
              ),
            ],
          ),
        ),
        if (!last) const Divider(indent: 70, endIndent: 14),
      ],
    );
  }
}

/// Guest name, with a small marker when they have a donor profile.
class _DonorName extends StatelessWidget {
  const _DonorName(this.guest, {this.style});
  final GuestVisit guest;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (guest.donorId == null) return Text(guest.who, style: style);
    // Their birthday or anniversary today: say so, so the gate can wish them.
    final donor = AppScope.of(context).guests.donorById(guest.donorId);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final occasion = donor?.occasions(now).where((o) =>
        o.date.difference(today).inDays == 0 && o.kind != 'remember').firstOrNull;
    return Row(
      children: [
        Flexible(
          child: Text(guest.who,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
        ),
        if (occasion != null) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: '${occasion.title} today',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.sun,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(occasion.kind == 'anniversary' ? '💐 Anniversary' : '🎂 ${occasion.kind == 'family' ? 'Family' : 'Birthday'}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.forest)),
            ),
          ),
        ],
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right_rounded,
            size: 18, color: AppColors.primary),
      ],
    );
  }
}
