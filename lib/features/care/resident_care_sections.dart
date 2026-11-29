import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../data/care/care_models.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../residents/widgets/profile_parts.dart';
import 'care_sheets.dart';

/// Care sections on a resident's Health tab: appointments and hospital
/// trips. (The medicine record lives in the Medicines card.)
List<Widget> residentCareSections(BuildContext context, Resident r) {
  final app = AppScope.of(context);
  final care = app.care;
  final now = DateTime.now();
  final trips = care.tripsFor(r.id);
  final appts = care.appointmentsFor(r.id);
  final upcoming = appts
      .where((a) => a.status == AppointmentStatus.planned)
      .toList()
    ..sort((a, b) => a.at.compareTo(b.at));
  // Done and missed visits; cancelled ones stay on the Journey only.
  final past = appts
      .where((a) =>
          a.status == AppointmentStatus.done ||
          a.status == AppointmentStatus.missed)
      .take(5)
      .toList();

  return [
    ProfileSection(
      title: 'Appointments',
      subtitle: upcoming.isEmpty
          ? (past.isEmpty ? 'Nothing booked' : 'Nothing booked · recent visits below')
          : [
              if (upcoming.any((a) => !a.overdue(now)))
                '${upcoming.where((a) => !a.overdue(now)).length} coming up',
              if (upcoming.any((a) => a.overdue(now)))
                '${upcoming.where((a) => a.overdue(now)).length} to update',
            ].join(' · '),
      actionLabel: 'Book',
      actionIcon: Icons.event_available_outlined,
      onAction: r.hasLeft
          ? null
          : () => showAppointmentSheet(context, resident: r),
      child: upcoming.isEmpty && past.isEmpty
          ? const SoftEmpty(
              icon: Icons.event_outlined,
              text: 'Doctor visits, tests and therapy will show here.')
          : InfoCard(children: [
              for (final (i, a) in [...upcoming, ...past].indexed)
                _ApptRow(
                    appointment: a,
                    now: now,
                    last: i == upcoming.length + past.length - 1),
            ]),
    ),
    if (trips.isNotEmpty)
      ProfileSection(
        title: 'Hospital trips',
        subtitle: '${trips.length} in the last 6 months',
        child: InfoCard(children: [
          for (final (i, t) in trips.indexed)
            _TripRow(trip: t, now: now, last: i == trips.length - 1),
        ]),
      ),
  ];
}

class _ApptRow extends StatelessWidget {
  const _ApptRow(
      {required this.appointment, required this.now, required this.last});
  final CareAppointment appointment;
  final DateTime now;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final a = appointment;
    final planned = a.status == AppointmentStatus.planned;
    return InkWell(
      onTap: planned ? () => showFinishAppointmentSheet(context, a) : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: AppColors.hairline)),
        ),
        child: Row(
          children: [
            Icon(a.kind.icon, size: 20, color: AppColors.info),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.label, style: text.labelLarge?.copyWith(fontSize: 14)),
                  Text(
                    [
                      '${Formatters.dayDate(a.at)}, ${Formatters.timeOfDay(a.at.hour, a.at.minute)}',
                      if (a.withWhom.isNotEmpty) a.withWhom,
                      if (a.outcome.isNotEmpty) a.outcome,
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: a.overdue(now)
                    ? AppColors.attentionSoft
                    : a.status.background,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(a.overdue(now) ? 'Update' : a.status.label,
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: a.overdue(now)
                          ? AppColors.attention
                          : a.status.color)),
            ),
          ],
        ),
      ),
    );
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({required this.trip, required this.now, required this.last});
  final HospitalTrip trip;
  final DateTime now;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = trip;
    final d = t.daysAway(now);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        children: [
          Icon(
              t.open
                  ? Icons.local_hospital_rounded
                  : Icons.local_hospital_outlined,
              size: 20,
              color: t.open ? AppColors.attention : AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.hospital, style: text.labelLarge?.copyWith(fontSize: 14)),
                Text(
                  [
                    Formatters.dayDate(t.leftAt),
                    t.open
                        ? 'still there · day ${d + 1}'
                        : d == 0
                            ? 'same day'
                            : '$d day${d == 1 ? '' : 's'}',
                    if (t.reason.isNotEmpty) t.reason,
                    if (t.outcome.isNotEmpty) t.outcome,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (t.urgent)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Text('EMERGENCY',
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.attention)),
            ),
        ],
      ),
    );
  }
}
