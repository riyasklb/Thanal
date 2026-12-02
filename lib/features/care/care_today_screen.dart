import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/care/care_models.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../medication/medication_round_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../shared/page_header.dart';
import 'care_sheets.dart';

/// Everything the care team needs for this shift, on one screen:
/// medicine rounds, what the last shift handed over, who is in hospital,
/// today's appointments (and medicines running low, when stock is on).
class CareTodayScreen extends StatelessWidget {
  const CareTodayScreen({super.key});

  static Future<void> open(BuildContext context, {bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          settings: fromMenu ? menuRoute : null,
          builder: (_) => const CareTodayScreen()));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final care = app.care;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final residents = app.residents;
    final bottom = MediaQuery.paddingOf(context).bottom;

    // ---- rounds
    final rounds = <RoundSlot, _Round>{
      for (final s in RoundSlot.values) s: _Round(),
    };
    final exceptions = <(Resident, Medication, DoseRecord)>[];
    for (final r in residents) {
      for (final m in r.medications) {
        final slot =
            RoundSlot.values.where((s) => s.contains(m.time)).firstOrNull;
        if (slot == null) continue;
        final rec = care.dose(r.id, today, m);
        // A dose due while they were out (or will be out) is paused, not
        // missed. One due before they left still counts.
        final dueAt =
            DateTime(today.year, today.month, today.day, m.time.hour, m.time.minute);
        final away = care.wasAwayAt(r.id, dueAt) ||
            (r.status != ResidentStatus.present &&
                care.openTripFor(r.id) == null);
        if (away && rec == null) continue;
        final round = rounds[slot]!;
        round.total++;
        if (rec == null) continue;
        round.recorded++;
        switch (rec.state) {
          case DoseState.given:
            round.given++;
          default:
            round.problems++;
            exceptions.add((r, m, rec));
        }
      }
    }
    final dosesTotal = rounds.values.fold(0, (s, x) => s + x.total);
    final dosesDone = rounds.values.fold(0, (s, x) => s + x.recorded);

    final trips = care.openTrips;
    final todays = care.appointmentsOn(today);
    final upcoming = care.upcoming(now, days: 8);
    final low = care.lowStock(residents);
    final handover = care.forShift(now);
    final shift = Shift.at(now);

    final hero = _Hero(
      shift: shift,
      now: now,
      stats: [
        ('$dosesDone/$dosesTotal', 'doses today', Icons.medication_outlined),
        ('${trips.length}', 'in hospital', Icons.local_hospital_outlined),
        ('${todays.length}', 'appointments today', Icons.event_outlined),
        if (medicineStockEnabled)
          ('${low.length}', 'medicines low', Icons.inventory_2_outlined),
      ],
      onRound: () => MedicationRoundScreen.open(context),
      onHandover: handoverEnabled ? () => showHandoverSheet(context) : null,
      onBook: () => showAppointmentSheet(context),
      roundLabel: 'Start ${RoundSlot.now().label.toLowerCase()} round',
    );

    final roundsCard = _Card(
      title: 'Medicine rounds',
      subtitle: 'Today · every dose saved with who gave it',
      icon: Icons.medication_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (i, s) in RoundSlot.values.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _RoundTile(
                    slot: s,
                    round: rounds[s]!,
                    current: s == RoundSlot.now(),
                    past: s.toHour <= now.hour,
                    onTap: () => MedicationRoundScreen.open(context, slot: s),
                  ),
                ),
              ],
            ],
          ),
          if (exceptions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('NOT GIVEN TODAY', style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 6),
            for (final (r, m, rec) in exceptions)
              _PersonLine(
                resident: r,
                title: '${m.name} · ${rec.state.label.toLowerCase()}',
                detail: [
                  Formatters.timeOfDay(m.time.hour, m.time.minute),
                  if (rec.byName.isNotEmpty) 'by ${rec.byName.split(' ').first}',
                  if (rec.note.isNotEmpty) rec.note,
                ].join(' · '),
                color: rec.state.color,
                icon: rec.state.icon,
              ),
          ],
        ],
      ),
    );

    final handoverCard = _Card(
      title: 'Handover',
      subtitle: handover.isEmpty
          ? 'Nothing from the last shift yet'
          : 'From the ${shift.previous.label.toLowerCase()} shift and since',
      icon: Icons.sync_alt_rounded,
      action: ('Write', () => showHandoverSheet(context)),
      child: handover.isEmpty
          ? const _Quiet('When a shift ends, write what the next one must know — '
              'it shows here for them.')
          : Column(
              children: [
                for (final h in [
                  ...handover.where((h) => h.urgent),
                  ...handover.where((h) => !h.urgent),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _HandoverTile(note: h, now: now),
                  ),
              ],
            ),
    );

    final hospitalCard = _Card(
      title: 'In hospital',
      subtitle: trips.isEmpty
          ? 'Everyone is at home'
          : '${trips.length} away from the home',
      icon: Icons.local_hospital_outlined,
      child: trips.isEmpty
          ? const _Quiet('Send someone to hospital from their profile — '
              'their doses pause until they’re back.')
          : Column(
              children: [
                for (final t in trips)
                  if (app.residentById(t.residentId) case final r?)
                    _TripTile(resident: r, trip: t, now: now),
              ],
            ),
    );

    final apptCard = _Card(
      title: 'Appointments',
      subtitle: upcoming.isEmpty
          ? 'Nothing booked this week'
          : '${todays.length} today · ${upcoming.length} this week',
      icon: Icons.event_outlined,
      action: ('Book', () => showAppointmentSheet(context)),
      child: upcoming.isEmpty
          ? const _Quiet('Doctor visits, hospital OPDs, lab tests and therapy '
              'show here, day by day.')
          : _Agenda(items: upcoming, now: now),
    );

    final stockCard = _Card(
      title: 'Medicines running low',
      subtitle: low.isEmpty ? 'A week or more left for everyone counted'
          : '${low.length} need ordering',
      icon: Icons.inventory_2_outlined,
      child: low.isEmpty
          ? const _Quiet('Count each medicine once from the resident’s Health '
              'tab — every dose given takes one off automatically.')
          : Column(
              children: [
                for (final (r, m, s, days) in low)
                  _PersonLine(
                    resident: r,
                    title: '${m.name} · ${s.count} ${s.unit}',
                    detail: days <= 0
                        ? 'Finished — order today'
                        : '$days day${days == 1 ? '' : 's'} left',
                    color: days <= 3 ? AppColors.attention : AppColors.warning,
                    icon: Icons.inventory_2_outlined,
                    onTap: () => showStockSheet(context, r, m),
                  ),
              ],
            ),
    );

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 980;
          final body = wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 11,
                      child: Column(children: [
                        roundsCard,
                        const SizedBox(height: 16),
                        hospitalCard,
                        if (medicineStockEnabled) ...[
                          const SizedBox(height: 16),
                          stockCard,
                        ],
                      ]),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 10,
                      child: Column(children: [
                        if (handoverEnabled) ...[
                          handoverCard,
                          const SizedBox(height: 16),
                        ],
                        apptCard,
                      ]),
                    ),
                  ],
                )
              : Column(children: [
                  if (handoverEnabled && care.unseen(now) > 0) ...[
                    handoverCard,
                    const SizedBox(height: 16),
                  ],
                  roundsCard,
                  const SizedBox(height: 16),
                  hospitalCard,
                  const SizedBox(height: 16),
                  apptCard,
                  if (handoverEnabled && care.unseen(now) == 0) ...[
                    const SizedBox(height: 16),
                    handoverCard,
                  ],
                  if (medicineStockEnabled) ...[
                    const SizedBox(height: 16),
                    stockCard,
                  ],
                ]);
          return RefreshIndicator(
            onRefresh: () => care.load(quiet: true),
            color: AppColors.primary,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics()),
              padding: EdgeInsets.fromLTRB(16, 12, 16, bottom + 40),
              children: [
                hero,
                const SizedBox(height: 16),
                if (care.error != null && !care.loaded)
                  _Quiet('Couldn’t load: ${care.error}')
                else
                  body,
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _Round {
  int total = 0, recorded = 0, given = 0, problems = 0;
}

// ================================================================ widgets

class _Hero extends StatelessWidget {
  const _Hero({
    required this.shift,
    required this.now,
    required this.stats,
    required this.onRound,
    this.onHandover,
    required this.onBook,
    required this.roundLabel,
  });

  final Shift shift;
  final DateTime now;
  final List<(String, String, IconData)> stats;
  final VoidCallback onRound;
  final VoidCallback? onHandover;
  final VoidCallback onBook;
  final String roundLabel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final route = ModalRoute.of(context);
    final canBack =
        (route?.canPop ?? false) && route?.settings.name != menuRoute.name;
    return Container(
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
                child: Text('Care today',
                    style: AppTypography.serif(32, color: AppColors.ivory)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.sun,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(shift.icon, size: 16, color: AppColors.forest),
                    const SizedBox(width: 6),
                    Text('${shift.label} shift · ${shift.hours}',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.forest)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(Formatters.longDate(now),
              style: text.bodyMedium?.copyWith(
                  color: AppColors.ivory.withValues(alpha: 0.8))),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (v, l, i) in stats)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(i, size: 18, color: AppColors.sun),
                      const SizedBox(width: 8),
                      Text(v,
                          style: AppTypography.stat(20)
                              .copyWith(color: AppColors.ivory)),
                      const SizedBox(width: 6),
                      Text(l,
                          style: text.bodySmall?.copyWith(
                              color: AppColors.ivory.withValues(alpha: 0.8))),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                key: const ValueKey('care-start-round'),
                onPressed: onRound,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: AppColors.charcoal,
                  minimumSize: const Size(0, 50),
                  textStyle: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(roundLabel),
              ),
              if (onHandover case final h?)
                _GhostButton(Icons.sync_alt_rounded, 'Handover', h),
              _GhostButton(
                  Icons.event_available_outlined, 'Book appointment', onBook),
            ],
          ),
        ],
      ),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ivory,
          side: BorderSide(color: AppColors.ivory.withValues(alpha: 0.4)),
          minimumSize: const Size(0, 50),
        ),
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
}

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
    this.action,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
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
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: AppColors.goldDeep),
              ),
              const SizedBox(width: 10),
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
                FilledButton.tonalIcon(
                  onPressed: action!.$2,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(action!.$1),
                ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(height: 1.45)),
      );
}

class _RoundTile extends StatelessWidget {
  const _RoundTile({
    required this.slot,
    required this.round,
    required this.current,
    required this.past,
    required this.onTap,
  });

  final RoundSlot slot;
  final _Round round;
  final bool current;
  final bool past;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = round;
    final pct = r.total == 0 ? 0.0 : r.recorded / r.total;
    final done = r.total > 0 && r.recorded == r.total;
    final (label, color) = r.total == 0
        ? ('No doses', AppColors.muted)
        : done
            ? (r.problems > 0 ? '${r.problems} not given' : 'All given',
                r.problems > 0 ? AppColors.warning : AppColors.success)
            : current
                ? ('Now · ${r.total - r.recorded} left', AppColors.goldDeep)
                : past
                    ? ('${r.total - r.recorded} not recorded', AppColors.attention)
                    : ('Later', AppColors.textSecondary);
    return Pressable(
      key: ValueKey('round-${slot.name}'),
      onTap: onTap,
      semanticLabel: '${slot.label} round, $label',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        decoration: BoxDecoration(
          color: current ? AppColors.sand.withValues(alpha: 0.6) : AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
              color: current ? AppColors.gold : AppColors.hairline,
              width: current ? 1.6 : 1),
        ),
        child: Column(
          children: [
            SizedBox(
              width: 74,
              height: 74,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: pct),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => CustomPaint(
                  painter: _Ring(v,
                      done && r.problems == 0 ? AppColors.success : AppColors.primary),
                  child: Center(
                    child: done && r.problems == 0
                        ? const Icon(Icons.check_rounded,
                            size: 32, color: AppColors.success)
                        : Text('${r.recorded}/${r.total}',
                            style: AppTypography.stat(18)
                                .copyWith(color: AppColors.charcoal)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(slot.label, style: text.titleSmall),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(
                    color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.value, this.color);
  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = AppColors.cream;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = color;
    final r = rect.deflate(4);
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    if (value > 0) {
      canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, fg);
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.value != value || old.color != color;
}

class _PersonLine extends StatelessWidget {
  const _PersonLine({
    required this.resident,
    required this.title,
    required this.detail,
    required this.color,
    required this.icon,
    this.onTap,
  });

  final Resident resident;
  final String title;
  final String detail;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap ??
          () => ResidentProfileScreen.open(context, resident.id, tab: 1),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            ResidentAvatar(resident: resident, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(resident.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(fontSize: 14)),
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: color),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: color)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HandoverTile extends StatelessWidget {
  const _HandoverTile({required this.note, required this.now});
  final HandoverNote note;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final h = note;
    final me = app.auth.current?.name ?? '';
    final mine = h.authorName == me;
    final seen = mine || h.seenBy.contains(me);
    final minutes = now.difference(h.at).inMinutes;
    final ago = minutes < 60
        ? '${minutes < 1 ? 1 : minutes} min ago'
        : minutes < 60 * 24
            ? '${minutes ~/ 60} h ago'
            : Formatters.relativeDay(h.at, now: now);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: h.urgent && !seen ? AppColors.attentionSoft : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
            color: h.urgent ? AppColors.attention : AppColors.hairline,
            width: h.urgent ? 1.4 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(h.shift.icon, size: 16, color: AppColors.goldDeep),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                    '${h.shift.label} · ${h.authorName.isEmpty ? 'Staff' : h.authorName.split(' ').first} · $ago',
                    style: text.labelMedium
                        ?.copyWith(color: AppColors.textSecondary)),
              ),
              if (h.urgent)
                const Text('URGENT',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.attention,
                        letterSpacing: 0.8)),
            ],
          ),
          const SizedBox(height: 6),
          Text(h.body,
              style: text.bodyMedium
                  ?.copyWith(color: AppColors.charcoal, height: 1.45)),
          if (h.residents.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final id in h.residents)
                  if (app.residentById(id) case final r?)
                    ActionChip(
                      avatar: ResidentAvatar(resident: r, size: 22),
                      label: Text(r.displayName),
                      onPressed: () =>
                          ResidentProfileScreen.open(context, r.id),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                    ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  h.seenBy.isEmpty
                      ? (mine ? 'Not read yet' : '')
                      : 'Read by ${h.seenBy.map((n) => n.split(' ').first).join(', ')}',
                  style: text.bodySmall?.copyWith(fontSize: 12),
                ),
              ),
              if (!seen)
                TextButton.icon(
                  key: ValueKey('ack-${h.id}'),
                  style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: () => app.care.markSeen(h),
                  icon: const Icon(Icons.done_all_rounded, size: 18),
                  label: const Text('Got it'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TripTile extends StatelessWidget {
  const _TripTile(
      {required this.resident, required this.trip, required this.now});
  final Resident resident;
  final HospitalTrip trip;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = trip;
    final days = t.daysAway(now);
    final late = t.expectedBack != null &&
        DateTime(now.year, now.month, now.day).isAfter(t.expectedBack!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
              color: t.urgent ? AppColors.attention.withValues(alpha: 0.5) : AppColors.hairline),
        ),
        child: Row(
          children: [
            ResidentAvatar(resident: resident, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(resident.displayName, style: text.titleSmall),
                  Text(
                    '${t.hospital}${t.reason.isEmpty ? '' : ' · ${t.reason}'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      days == 0 ? 'Went today' : 'Day ${days + 1}',
                      if (t.expectedBack != null)
                        late
                            ? 'expected back ${Formatters.shortDate(t.expectedBack!)} — call to check'
                            : 'back ${Formatters.relativeDay(t.expectedBack!, now: now).toLowerCase()}',
                      if (t.escort.isNotEmpty) 'with ${t.escort}',
                    ].join(' · '),
                    style: text.bodySmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: late ? AppColors.attention : AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              key: ValueKey('back-${resident.id}'),
              onPressed: () =>
                  showBackFromHospitalSheet(context, resident, trip),
              icon: const Icon(Icons.home_rounded, size: 18),
              label: const Text('Back home'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Agenda extends StatelessWidget {
  const _Agenda({required this.items, required this.now});
  final List<CareAppointment> items;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final groups = <String, List<CareAppointment>>{};
    for (final a in items) {
      final key = a.overdue(now) &&
              DateTime(a.at.year, a.at.month, a.at.day)
                  .isBefore(DateTime(now.year, now.month, now.day))
          ? 'Not updated'
          : Formatters.relativeDay(a.at, now: now);
      (groups[key] ??= []).add(a);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6, top: 2),
            child: Text(g.key.toUpperCase(),
                style: text.labelSmall?.copyWith(
                    color: g.key == 'Not updated'
                        ? AppColors.attention
                        : null)),
          ),
          for (final a in g.value)
            if (app.residentById(a.residentId) case final r?)
              InkWell(
                key: ValueKey('appt-${a.id}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => showFinishAppointmentSheet(context, a),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 80,
                        child: Text(
                            Formatters.timeOfDay(a.at.hour, a.at.minute),
                            maxLines: 1,
                            softWrap: false,
                            style: text.labelLarge?.copyWith(
                                color: a.overdue(now)
                                    ? AppColors.attention
                                    : AppColors.charcoal)),
                      ),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.infoSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(a.kind.icon, size: 18, color: AppColors.info),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${r.displayName} · ${a.label}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.labelLarge?.copyWith(fontSize: 14)),
                            Text(
                              [
                                if (g.key == 'Not updated')
                                  'Was due ${Formatters.relativeDay(a.at, now: now).replaceFirst('Yesterday', 'yesterday')}',
                                if (a.withWhom.isNotEmpty) a.withWhom,
                                if (a.place.isNotEmpty) a.place,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.muted),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}
