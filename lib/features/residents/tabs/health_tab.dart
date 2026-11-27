import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models.dart';
import '../sheets/health_sheets.dart';
import '../widgets/profile_parts.dart';
import '../widgets/vitals_chart.dart';

List<Widget> healthTab(BuildContext context, Resident r) {
  final text = Theme.of(context).textTheme;
  final active = r.activeConditions;
  final resolved = r.conditions.where((c) => !c.active).toList();

  return [
    ProfileSection(
      title: 'Vitals',
      subtitle: r.vitals == null
          ? 'Nothing recorded yet'
          : 'Last recorded ${Formatters.relativeDay(r.vitals!.takenAt).toLowerCase()} by ${r.vitals!.takenBy}',
      actionLabel: 'Record',
      onAction: () => showRecordVitalsSheet(context, r),
      child: r.vitals == null
          ? const SoftEmpty(
              icon: Icons.monitor_heart_outlined,
              text: 'Record the first set of vitals to start tracking trends.')
          : _VitalsSection(resident: r),
    ),
    ProfileSection(
      title: 'Medical conditions',
      actionLabel: 'Add',
      onAction: () => showConditionSheet(context, r),
      child: active.isEmpty
          ? const SoftEmpty(
              icon: Icons.health_and_safety_outlined,
              text: 'No known conditions.')
          : Column(
              children: [
                for (final c in active)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ConditionCard(
                      condition: c,
                      onTap: () => showConditionSheet(context, r, c),
                    ),
                  ),
                if (resolved.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                          'Resolved: ${resolved.map((c) => c.name).join(', ')}',
                          style: text.bodySmall),
                    ),
                  ),
              ],
            ),
    ),
    ProfileSection(
      title: 'Medicines',
      subtitle: r.medications.isEmpty
          ? null
          : '${r.medications.length} doses a day',
      child: r.medications.isEmpty
          ? const SoftEmpty(
              icon: Icons.medication_outlined,
              text: 'No regular medicines.')
          : InfoCard(children: [
              for (var i = 0; i < r.medications.length; i++)
                _MedRow(
                    med: r.medications[i],
                    allergies: r.allergies,
                    last: i == r.medications.length - 1),
            ]),
    ),
  ];
}

class _VitalsSection extends StatefulWidget {
  const _VitalsSection({required this.resident});

  final Resident resident;

  @override
  State<_VitalsSection> createState() => _VitalsSectionState();
}

class _VitalsSectionState extends State<_VitalsSection> {
  VitalMetric _metric = VitalMetric.bp;

  @override
  Widget build(BuildContext context) {
    final r = widget.resident;
    final v = r.vitals!;
    final text = Theme.of(context).textTheme;
    final metrics = VitalMetric.values
        .where((m) => m.primary(r.vitalsHistory).whereType<double>().length >= 2)
        .toList();
    if (!metrics.contains(_metric) && metrics.isNotEmpty) _metric = metrics.first;

    Color tone(num? value, num low, num high) => value == null
        ? AppColors.charcoal
        : value < low || value > high
            ? AppColors.attention
            : AppColors.charcoal;

    final tiles = [
      ('BP', v.bloodPressure, 'mmHg', tone(v.systolic, 90, 150), VitalMetric.bp),
      if (v.sugar != null)
        ('Sugar', '${v.sugar}', 'mg/dL', tone(v.sugar, 70, 180), VitalMetric.sugar),
      ('SpO₂', v.spo2 == null ? '—' : '${v.spo2}', '%', tone(v.spo2, 94, 100), VitalMetric.spo2),
      ('Pulse', v.pulse == null ? '—' : '${v.pulse}', 'bpm', tone(v.pulse, 50, 110), null),
      if (v.weight != null)
        ('Weight', '${v.weight}', 'kg', AppColors.charcoal, VitalMetric.weight),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFAF6),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [
          BoxShadow(color: Color(0x14173D32), blurRadius: 18, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (label, value, unit, color, metric) in tiles)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Pressable(
                      onTap: metric == null || !metrics.contains(metric)
                          ? null
                          : () => setState(() => _metric = metric),
                      semanticLabel: '$label $value $unit',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 84,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                          color: metric == _metric
                              ? AppColors.forest
                              : AppColors.cream,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label,
                                style: text.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                    color: metric == _metric
                                        ? AppColors.gold
                                        : AppColors.textSecondary)),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(value,
                                  style: AppTypography.serif(19,
                                      color: metric == _metric
                                          ? AppColors.ivory
                                          : color)),
                            ),
                            Text(unit,
                                style: text.bodySmall?.copyWith(
                                    fontSize: 10.5,
                                    color: metric == _metric
                                        ? AppColors.ivory.withValues(alpha: 0.7)
                                        : AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (metrics.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Text('${_metric.label} · last ${r.vitalsHistory.length > 14 ? 14 : r.vitalsHistory.length} readings',
                    style: text.labelMedium),
                const Spacer(),
                if (_metric.low != null)
                  Row(
                    children: [
                      Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: AppColors.successSoft,
                              borderRadius: BorderRadius.circular(2))),
                      const SizedBox(width: 4),
                      Text('Normal range',
                          style: text.bodySmall?.copyWith(fontSize: 11)),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            VitalsChart(history: r.vitalsHistory, metric: _metric),
          ],
        ],
      ),
    );
  }
}

class _ConditionCard extends StatelessWidget {
  const _ConditionCard({required this.condition, required this.onTap});

  final MedicalCondition condition;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = condition;
    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel: '${c.name}, ${c.severity.label}. Edit',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(top: 6, right: 10),
              decoration: BoxDecoration(
                  color: c.severity.color, shape: BoxShape.circle),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(c.name,
                              style: text.titleSmall?.copyWith(fontSize: 15))),
                      Tag(
                          label: c.severity.label,
                          color: c.severity.color,
                          background: c.severity.background),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('Since ${Formatters.shortDate(c.since)} ${c.since.year} · ${Formatters.since(c.since)}',
                      style: text.bodySmall?.copyWith(fontSize: 12)),
                  if (c.notes.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(c.notes,
                        style: text.bodySmall
                            ?.copyWith(color: AppColors.charcoal, fontSize: 12.5)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedRow extends StatelessWidget {
  const _MedRow({required this.med, required this.allergies, required this.last});

  final Medication med;
  final List<String> allergies;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              SizedBox(
                width: 66,
                child: Text(
                    Formatters.timeOfDay(med.time.hour, med.time.minute),
                    style: text.labelLarge?.copyWith(fontSize: 13)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${med.name} · ${med.dose}',
                        style: text.labelLarge?.copyWith(fontSize: 13.5)),
                    if (med.purpose != null)
                      Text(med.purpose!,
                          style: text.bodySmall?.copyWith(fontSize: 12)),
                  ],
                ),
              ),
              Icon(
                med.given
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: med.given ? AppColors.primary : AppColors.muted,
              ),
            ],
          ),
        ),
        if (!last) const Divider(indent: 80, endIndent: 14),
      ],
    );
  }
}
