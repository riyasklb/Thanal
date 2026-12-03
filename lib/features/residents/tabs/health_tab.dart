import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models.dart';
import '../../care/resident_care_sections.dart';
import '../sheets/document_sheets.dart';
import '../sheets/health_sheets.dart';
import '../sheets/medicine_sheets.dart';
import '../widgets/medicine_chart.dart';
import '../../shared/by_line.dart';
import '../widgets/profile_parts.dart';
import '../widgets/vitals_chart.dart';

/// The Health tab, in the order a nurse works: who they are medically,
/// their medicines, readings, conditions, visits out, and papers.
List<Widget> healthTab(BuildContext context, Resident r) {
  final text = Theme.of(context).textTheme;
  final active = r.activeConditions;
  final resolved = r.conditions.where((c) => !c.active).toList();
  final editable = !r.hasLeft;
  final meds = r.currentMedicines;
  final doses = r.medications.length;

  return [
    ProfileSection(
      title: 'Health details',
      actionLabel: editable ? 'Edit' : null,
      actionIcon: Icons.edit_outlined,
      onAction: editable ? () => showHealthDetailsSheet(context, r) : null,
      child: _HealthDetails(resident: r),
    ),
    ProfileSection(
      title: 'Medicines',
      subtitle: meds.isEmpty
          ? null
          : '${meds.length} on the chart'
              '${doses == 0 ? '' : ' · $doses dose${doses == 1 ? '' : 's'} a day'}'
              '${editable ? ' · tap one to change' : ''}',
      actionLabel: editable && meds.isNotEmpty ? 'Add' : null,
      onAction: editable && meds.isNotEmpty
          ? () => showMedicineSheet(context, r)
          : null,
      child: MedicineChart(resident: r),
    ),
    ProfileSection(
      title: 'Vitals',
      subtitle: r.vitals == null
          ? 'Nothing recorded yet'
          : 'Last recorded ${Formatters.relativeDay(r.vitals!.takenAt).toLowerCase()} by ${r.vitals!.takenBy}',
      actionLabel: editable ? 'Record' : null,
      onAction: editable ? () => showRecordVitalsSheet(context, r) : null,
      child: r.vitals == null
          ? const SoftEmpty(
              icon: Icons.monitor_heart_outlined,
              text: 'Record the first set of vitals to start tracking trends.')
          : _VitalsSection(resident: r),
    ),
    ProfileSection(
      title: 'Medical conditions',
      actionLabel: editable ? 'Add' : null,
      onAction: editable ? () => showConditionSheet(context, r) : null,
      child: active.isEmpty
          ? SoftEmpty(
              icon: Icons.health_and_safety_outlined,
              text: resolved.isEmpty
                  ? 'No known conditions.'
                  : 'No current conditions.')
          : Column(
              children: [
                for (final c in active)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ConditionCard(
                      condition: c,
                      onTap: editable
                          ? () => showConditionSheet(context, r, c)
                          : null,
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
    ...residentCareSections(context, r),
    ProfileSection(
      title: 'Medical records',
      subtitle: 'Prescriptions, test reports and hospital papers',
      actionLabel: editable ? 'Add' : null,
      onAction: editable
          ? () => showAddDocumentFlow(context, r, only: medicalCategories)
          : null,
      child: DocumentsCard(
        resident: r,
        only: medicalCategories,
        emptyText:
            'Photograph prescriptions, lab reports and discharge papers so they are never lost.',
      ),
    ),
  ];
}

class _HealthDetails extends StatelessWidget {
  const _HealthDetails({required this.resident});
  final Resident resident;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    final allergic = r.allergies.isNotEmpty;
    Widget fact(IconData icon, String label, String value) => Expanded(
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.bodySmall?.copyWith(fontSize: 11.5)),
                    Text(value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelLarge?.copyWith(fontSize: 14)),
                  ],
                ),
              ),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: allergic ? AppColors.attentionSoft : AppColors.successSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                    allergic
                        ? Icons.warning_amber_rounded
                        : Icons.verified_outlined,
                    size: 20,
                    color: allergic ? AppColors.attention : AppColors.success),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    allergic
                        ? 'Allergic to ${r.allergies.join(', ')}'
                        : 'No known allergies',
                    style: text.labelLarge?.copyWith(
                        color:
                            allergic ? AppColors.attention : AppColors.success),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              fact(Icons.restaurant_outlined, 'Food',
                  r.diet.isEmpty ? 'Regular' : r.diet),
              fact(r.mobility.icon, 'Mobility', r.mobility.label),
              fact(Icons.bloodtype_outlined, 'Blood group',
                  r.bloodGroup.isEmpty ? 'Not known' : r.bloodGroup),
            ],
          ),
        ],
      ),
    );
  }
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
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [
          BoxShadow(color: Color(0x141E3D34), blurRadius: 18, offset: Offset(0, 6)),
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
                                  style: AppTypography.figure(19,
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
  const _ConditionCard({required this.condition, this.onTap});

  final MedicalCondition condition;
  final VoidCallback? onTap;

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
                  ByLine(c.by, verb: 'Added by'),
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
