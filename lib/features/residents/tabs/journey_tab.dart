import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/insights/insights.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../widgets/profile_parts.dart';

/// A resident's journey: how they came to Gandhibhavan, how they were on
/// arrival compared with today, and the milestones in between. The full
/// record (every note, visit and reading) follows below it.
List<Widget> journeyTab(BuildContext context, Resident r) {
  final now = DateTime.now();
  final alerts = AppScope.of(context).store.alertsFor(r.id);
  final arrival = _Arrival.of(r);
  final today = ResidentInsight.of(r, alerts, now,
            givenToday: AppScope.of(context).care.givenToday(r, now));
  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: _JourneyHero(resident: r, arrival: arrival, now: now),
    ),
    ProfileSection(
      title: 'Then and now',
      subtitle: 'On arrival compared with today',
      child: _ThenNow(resident: r, arrival: arrival, today: today, now: now),
    ),
    ProfileSection(
      title: 'Milestones',
      subtitle: 'The road so far',
      child: _Milestones(
          steps: _milestones(r, arrival, today, now), now: now),
    ),
  ];
}

// ---------------------------------------------------------------- arrival

/// What the admission recorded, read from the admission note.
class _Arrival {
  const _Arrival({
    required this.at,
    this.condition = '',
    this.lines = const [],
    this.medicines = '',
  });

  final DateTime at;

  /// "Stable", "Needs a doctor today", "Send to hospital now".
  final String condition;

  /// "Brought by Police · SI Rajesh", "Ref GD 12/26", reasons…
  final List<String> lines;
  final String medicines;

  static _Arrival of(Resident r) {
    final note = r.timeline
        .where((t) => t.kind == ActivityKind.admission)
        .fold<ActivityItem?>(
            null, (a, b) => a == null || b.at.isBefore(a.at) ? b : a);
    final meds = r.timeline
        .where((t) =>
            t.kind == ActivityKind.medication &&
            t.title.toLowerCase().contains('arrival'))
        .map((t) => t.detail)
        .firstOrNull;
    if (note == null) return _Arrival(at: r.admittedOn, medicines: meds ?? '');
    final title = note.title.split(' · ');
    final parts = note.detail
        .split(' · ')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    // "Brought by Police" and the person who brought them read as one
    // line; anything that isn't a reference or approval is the reason.
    final lines = <String>[];
    for (final (i, p) in parts.indexed) {
      if (p.startsWith('Brought by') ||
          p.startsWith('Ref ') ||
          p.startsWith('Approved by')) {
        lines.add(p);
      } else if (i == 1 && parts.first.startsWith('Brought by')) {
        lines[0] = '${lines[0]} — $p';
      } else {
        lines.add('Why: $p');
      }
    }
    return _Arrival(
      at: note.at,
      condition: title.length > 1 ? title.skip(1).join(' · ') : '',
      lines: lines,
      medicines: meds ?? '',
    );
  }

  /// 0 = stable, 1 = needed a doctor, 2 = went to hospital.
  int get severity => switch (condition) {
        'Send to hospital now' => 2,
        'Needs a doctor today' => 1,
        _ => 0,
      };
}

// ------------------------------------------------------------------- hero

class _JourneyHero extends StatelessWidget {
  const _JourneyHero(
      {required this.resident, required this.arrival, required this.now});
  final Resident resident;
  final _Arrival arrival;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    final day = DateTime(now.year, now.month, now.day)
            .difference(DateTime(r.admittedOn.year, r.admittedOn.month,
                r.admittedOn.day))
            .inDays +
        1;
    final family =
        r.visits.where((v) => v.purpose == VisitPurpose.family).length;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        gradient: AppColors.greenGradient,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Day ${Formatters.number(day)}',
                  style: AppTypography.stat(44).copyWith(color: AppColors.sun)),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('at Gandhibhavan',
                    style: text.titleMedium?.copyWith(color: AppColors.ivory)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Arrived ${Formatters.fullDate(arrival.at)} · '
            '${Formatters.timeOfDay(arrival.at.hour, arrival.at.minute)}',
            style: text.bodyMedium
                ?.copyWith(color: AppColors.ivory.withValues(alpha: 0.85)),
          ),
          if (arrival.lines.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final l in arrival.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 8),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(
                            color: AppColors.sun, shape: BoxShape.circle),
                      ),
                    ),
                    Expanded(
                      child: Text(l,
                          style: text.bodySmall?.copyWith(
                              color: AppColors.ivory, height: 1.4)),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeroChip(Icons.family_restroom_outlined,
                  '$family family visit${family == 1 ? '' : 's'}'),
              _HeroChip(Icons.monitor_heart_outlined,
                  '${r.vitalsHistory.length} health check${r.vitalsHistory.length == 1 ? '' : 's'}'),
              _HeroChip(Icons.edit_note_rounded,
                  '${r.timeline.length} note${r.timeline.length == 1 ? '' : 's'}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppColors.sun),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ivory)),
          ],
        ),
      );
}

// --------------------------------------------------------- then and now

enum _Change { better, worse, same, info }

class _Row {
  const _Row(this.icon, this.label, this.then, this.now, this.change,
      [this.note = '']);
  final IconData icon;
  final String label;
  final String then;
  final String now;
  final _Change change;
  final String note;
}

class _ThenNow extends StatelessWidget {
  const _ThenNow({
    required this.resident,
    required this.arrival,
    required this.today,
    required this.now,
  });

  final Resident resident;
  final _Arrival arrival;
  final Insight today;
  final DateTime now;

  List<_Row> _rows() {
    final r = resident;
    final rows = <_Row>[];

    // How they were
    if (arrival.condition.isNotEmpty) {
      final nowRank = switch (today.tone) {
        InsightTone.alert => 2,
        InsightTone.watch => 1,
        _ => 0,
      };
      rows.add(_Row(
        Icons.favorite_border_rounded,
        'Overall',
        arrival.condition,
        today.status,
        nowRank < arrival.severity
            ? _Change.better
            : nowRank > arrival.severity
                ? _Change.worse
                : _Change.same,
      ));
    }

    // Health problems
    final cutoff = r.admittedOn.add(const Duration(days: 3));
    final atArrival = r.conditions.where((c) => !c.since.isAfter(cutoff));
    final active = r.activeConditions.length;
    final resolved = r.conditions.where((c) => !c.active).length;
    if (r.conditions.isNotEmpty) {
      final n = atArrival.length;
      rows.add(_Row(
        Icons.health_and_safety_outlined,
        'Health problems',
        n == 0 ? 'None noted' : '$n noted',
        active == 0 ? 'None active' : '$active active',
        active < n
            ? _Change.better
            : active > n
                ? _Change.worse
                : _Change.same,
        [
          if (resolved > 0) '$resolved resolved',
          if (r.conditions.length > n) '${r.conditions.length - n} found later',
        ].join(' · '),
      ));
    }

    // Readings: first recorded vs latest
    final v = r.vitalsHistory;
    if (v.length >= 2) {
      final w = [for (final x in v) if (x.weight != null) x];
      if (w.length >= 2 && w.first.weight != w.last.weight) {
        final d = w.last.weight! - w.first.weight!;
        rows.add(_Row(
          Icons.monitor_weight_outlined,
          'Weight',
          '${_kg(w.first.weight!)} kg',
          '${_kg(w.last.weight!)} kg',
          _Change.info,
          '${d > 0 ? '+' : '−'}${_kg(d.abs())} kg',
        ));
      }
      final bp = [for (final x in v) if (x.systolic != null) x];
      if (bp.length >= 2) {
        int off(Vitals x) => (x.systolic! - 120).abs();
        rows.add(_Row(
          Icons.favorite_rounded,
          'Blood pressure',
          bp.first.bloodPressure,
          bp.last.bloodPressure,
          off(bp.last) + 5 < off(bp.first)
              ? _Change.better
              : off(bp.last) > off(bp.first) + 5
                  ? _Change.worse
                  : _Change.same,
        ));
      }
      final sugar = [for (final x in v) if (x.sugar != null) x];
      if (sugar.length >= 2) {
        int off(Vitals x) => (x.sugar! - 110).abs();
        rows.add(_Row(
          Icons.water_drop_outlined,
          'Sugar',
          '${sugar.first.sugar}',
          '${sugar.last.sugar}',
          off(sugar.last) + 10 < off(sugar.first)
              ? _Change.better
              : off(sugar.last) > off(sugar.first) + 10
                  ? _Change.worse
                  : _Change.same,
        ));
      }
    }

    // Family
    final contacts0 = r.approvedVisitors
        .where((a) => !a.approvedOn.isAfter(r.admittedOn.add(const Duration(days: 1))))
        .length;
    final visits =
        r.visits.where((x) => x.purpose == VisitPurpose.family).length;
    rows.add(_Row(
      Icons.family_restroom_outlined,
      'Family',
      contacts0 == 0 ? 'No contact' : '$contacts0 contact${contacts0 == 1 ? '' : 's'}',
      '${r.approvedVisitors.length} contact${r.approvedVisitors.length == 1 ? '' : 's'} · $visits visit${visits == 1 ? '' : 's'}',
      r.approvedVisitors.length > contacts0 || visits > 0
          ? _Change.better
          : _Change.same,
    ));

    // Where they are
    rows.add(_Row(
      Icons.home_outlined,
      'Where',
      arrival.severity == 2 ? 'Sent to hospital' : 'Settling in',
      r.status.label,
      arrival.severity == 2 && r.status == ResidentStatus.present
          ? _Change.better
          : r.status == ResidentStatus.hospital
              ? _Change.worse
              : _Change.same,
    ));

    if (arrival.medicines.isNotEmpty || r.medications.isNotEmpty) {
      rows.add(_Row(
        Icons.medication_outlined,
        'Medicines',
        arrival.medicines.isEmpty ? 'None noted' : arrival.medicines,
        r.medications.isEmpty
            ? 'None'
            : '${r.medications.length} a day',
        _Change.info,
      ));
    }
    return rows;
  }

  static String _kg(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final rows = _rows();
    final better = rows.where((x) => x.change == _Change.better).length;
    final worse = rows.where((x) => x.change == _Change.worse).length;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const SizedBox(width: 112),
                Expanded(
                  child: Text(
                      'ON ARRIVAL\n${Formatters.shortDate(arrival.at)} ${arrival.at.year}',
                      style: text.labelSmall?.copyWith(height: 1.4)),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Text('TODAY\n${Formatters.shortDate(now)}',
                      style: text.labelSmall?.copyWith(
                          height: 1.4, color: AppColors.forest)),
                ),
              ],
            ),
          ),
          for (final row in rows)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.hairline)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 112,
                    child: Row(
                      children: [
                        Icon(row.icon, size: 18, color: AppColors.goldDeep),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(row.label,
                              style: text.labelMedium
                                  ?.copyWith(color: AppColors.textSecondary)),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Text(row.then,
                        style: text.bodyMedium
                            ?.copyWith(color: AppColors.textSecondary)),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(Icons.arrow_forward_rounded,
                        size: 16, color: AppColors.muted),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row.now,
                            style: text.bodyMedium?.copyWith(
                                color: AppColors.charcoal,
                                fontWeight: FontWeight.w700)),
                        if (row.note.isNotEmpty || row.change != _Change.info)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: _ChangeChip(row.change, row.note),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadius.lg)),
              border: const Border(top: BorderSide(color: AppColors.hairline)),
            ),
            child: Text(
              better == 0 && worse == 0
                  ? 'Much the same as when ${resident.firstName} arrived.'
                  : [
                      if (better > 0) '$better thing${better == 1 ? '' : 's'} better',
                      if (worse > 0) '$worse to watch',
                    ].join(' · ') +
                      ' since ${resident.firstName} arrived.',
              style: text.bodySmall?.copyWith(
                  color: AppColors.charcoal, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangeChip extends StatelessWidget {
  const _ChangeChip(this.change, this.note);
  final _Change change;
  final String note;

  @override
  Widget build(BuildContext context) {
    final (label, icon, fg, bg) = switch (change) {
      _Change.better => ('Better', Icons.trending_up_rounded,
          AppColors.success, AppColors.successSoft),
      _Change.worse => ('Watch', Icons.trending_down_rounded,
          AppColors.attention, AppColors.attentionSoft),
      _Change.same => ('Same', Icons.trending_flat_rounded,
          AppColors.textSecondary, AppColors.neutralSoft),
      _Change.info => ('', Icons.swap_vert_rounded, AppColors.info,
          AppColors.infoSoft),
    };
    final words = [if (label.isNotEmpty) label, if (note.isNotEmpty) note];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(words.join(' · '),
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ milestones

class _Step {
  const _Step(this.at, this.icon, this.color, this.title, this.detail,
      {this.big = false});
  final DateTime at;
  final IconData icon;
  final Color color;
  final String title;
  final String detail;
  final bool big;
}

List<_Step> _milestones(
    Resident r, _Arrival arrival, Insight today, DateTime now) {
  final steps = <_Step>[
    _Step(
      arrival.at,
      Icons.home_rounded,
      AppColors.forest,
      'Arrived at Gandhibhavan',
      [
        if (arrival.condition.isNotEmpty) arrival.condition,
        if (arrival.lines.isNotEmpty) arrival.lines.first,
      ].join(' · '),
      big: true,
    ),
  ];

  final family = r.visits
      .where((v) => v.purpose == VisitPurpose.family)
      .toList()
    ..sort((a, b) => a.checkIn.compareTo(b.checkIn));
  if (family.isNotEmpty) {
    final f = family.first;
    final days = f.checkIn.difference(r.admittedOn).inDays;
    steps.add(_Step(
      f.checkIn,
      Icons.family_restroom_outlined,
      AppColors.goldDeep,
      'First family visit',
      '${f.visitorName} (${f.relation.toLowerCase()})'
      '${days <= 0 ? ' · the same day' : ' · $days day${days == 1 ? '' : 's'} after arriving'}',
    ));
  }

  final cutoff = r.admittedOn.add(const Duration(days: 3));
  for (final c in r.conditions.where((c) => c.since.isAfter(cutoff))) {
    steps.add(_Step(
      c.since,
      Icons.health_and_safety_outlined,
      c.severity.color,
      'Diagnosed: ${c.name}',
      '${c.severity.label}${c.active ? '' : ' · now resolved'}',
    ));
  }

  for (final n in r.timeline.where((t) =>
      t.kind != ActivityKind.admission &&
      RegExp(r'hospital|discharg|surgery|operation', caseSensitive: false)
          .hasMatch('${t.title} ${t.detail}'))) {
    steps.add(_Step(n.at, Icons.local_hospital_outlined, AppColors.attention,
        n.title, n.detail));
  }

  // Birthdays celebrated here (only when the date of birth is known).
  if (!r.dobApproximate) {
    for (var y = r.admittedOn.year; y <= now.year; y++) {
      final b = DateTime(y, r.dateOfBirth.month, r.dateOfBirth.day);
      if (b.isAfter(r.admittedOn) && !b.isAfter(now)) {
        steps.add(_Step(b, Icons.cake_outlined, AppColors.attention,
            'Turned ${y - r.dateOfBirth.year} at Gandhibhavan', ''));
      }
    }
  }

  // Time at home.
  final hundred = r.admittedOn.add(const Duration(days: 100));
  if (!hundred.isAfter(now)) {
    steps.add(_Step(hundred, Icons.emoji_events_outlined, AppColors.gold,
        '100 days at Gandhibhavan', ''));
  }
  for (var y = 1;; y++) {
    final a = DateTime(
        r.admittedOn.year + y, r.admittedOn.month, r.admittedOn.day);
    if (a.isAfter(now)) break;
    steps.add(_Step(a, Icons.emoji_events_outlined, AppColors.gold,
        '$y year${y == 1 ? '' : 's'} at Gandhibhavan', ''));
  }

  steps.sort((a, b) => a.at.compareTo(b.at));
  steps.add(_Step(now, Icons.wb_sunny_outlined, AppColors.primary, 'Today',
      '${today.status}${today.next == null ? '' : ' · ${today.next}'}',
      big: true));
  return steps;
}

class _Milestones extends StatelessWidget {
  const _Milestones({required this.steps, required this.now});
  final List<_Step> steps;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        children: [
          for (final (i, s) in steps.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 64,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        s.big && i == steps.length - 1
                            ? 'Now'
                            : '${Formatters.shortDate(s.at)}\n${s.at.year}',
                        style: text.labelSmall?.copyWith(
                            height: 1.35,
                            color: i == steps.length - 1
                                ? AppColors.forest
                                : AppColors.textSecondary),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Column(
                      children: [
                        Container(
                          width: s.big ? 36 : 28,
                          height: s.big ? 36 : 28,
                          decoration: BoxDecoration(
                            color: s.big ? s.color : AppColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: s.color, width: 2),
                          ),
                          child: Icon(s.icon,
                              size: s.big ? 18 : 14,
                              color: s.big ? AppColors.ivory : s.color),
                        ),
                        if (i < steps.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              margin: const EdgeInsets.symmetric(vertical: 2),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    s.color.withValues(alpha: 0.5),
                                    steps[i + 1].color.withValues(alpha: 0.5),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: s.big ? 7 : 4, bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.title,
                              style: s.big
                                  ? text.titleMedium
                                  : text.labelLarge?.copyWith(fontSize: 14)),
                          if (s.detail.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(s.detail,
                                style: text.bodySmall
                                    ?.copyWith(fontSize: 12.5, height: 1.4)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
