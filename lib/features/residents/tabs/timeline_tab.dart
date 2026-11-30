import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models.dart';
import '../sheets/health_sheets.dart';
import '../../shared/by_line.dart';
import '../widgets/profile_parts.dart';

/// One chronological story built from notes, visits, vitals and conditions.
List<Widget> timelineTab(BuildContext context, Resident r) {
  final text = Theme.of(context).textTheme;
  // (when, icon, colour, title, detail, who, "Added by"-style verb, name
  // kept as text on older records)
  final events = <(DateTime, IconData, Color, String, String, String?, String, String?)>[
    for (final n in r.timeline)
      (n.at, n.kind.icon, AppColors.primary, n.title, n.detail, n.by,
          n.kind == ActivityKind.admission ? 'Written by' : 'By', null),
    for (final v in r.visits) ...[
      (
        v.checkIn,
        Icons.login_rounded,
        AppColors.goldDeep,
        '${v.visitorName} visited',
        '${v.relation} · ${v.purpose.label}${v.isActive ? ' · here now' : ' · ${Formatters.duration(v.duration)}'}',
        v.by,
        'Checked in by',
        null,
      ),
    ],
    for (final v in r.vitalsHistory.reversed.take(60))
      (
        v.takenAt,
        Icons.monitor_heart_outlined,
        AppColors.info,
        'Vitals recorded',
        'BP ${v.bloodPressure}${v.sugar == null ? '' : ' · Sugar ${v.sugar}'}${v.spo2 == null ? '' : ' · SpO₂ ${v.spo2}%'}',
        v.by,
        'Taken by',
        v.takenBy,
      ),
    for (final c in r.conditions)
      (c.since, Icons.health_and_safety_outlined, c.severity.color,
          'Diagnosed: ${c.name}', '${c.severity.label}${c.active ? '' : ' · resolved'}',
          c.by, 'Added by', null),
    (r.admittedOn, Icons.home_rounded, AppColors.forest, 'Admitted to Gandhibhavan',
        r.room, r.admittedBy, 'Admitted by', null),
  ]..sort((a, b) => b.$1.compareTo(a.$1));

  return [
    ProfileSection(
      title: 'Full record',
      subtitle: '${events.length} entries since admission, newest first',
      actionLabel: 'Note',
      actionIcon: Icons.edit_note_rounded,
      onAction: () => showAddNoteSheet(context, r),
      child: Column(
        children: [
          for (var i = 0; i < events.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 34,
                    child: Column(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.hairline),
                          ),
                          child: Icon(events[i].$2, size: 16, color: events[i].$3),
                        ),
                        if (i < events.length - 1)
                          Expanded(
                            child: Container(
                                width: 1.5,
                                color: AppColors.gold.withValues(alpha: 0.35)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(events[i].$4,
                                    style: text.labelLarge
                                        ?.copyWith(fontSize: 13.5)),
                              ),
                              Text(
                                  events[i].$1.year == DateTime.now().year
                                      ? Formatters.shortDate(events[i].$1)
                                      : Formatters.fullDate(events[i].$1),
                                  style: text.bodySmall
                                      ?.copyWith(fontSize: 11.5)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          if (events[i].$5.isNotEmpty)
                            Text(events[i].$5,
                                style: text.bodySmall?.copyWith(fontSize: 12.5)),
                          ByLine(events[i].$6,
                              verb: events[i].$7,
                              at: events[i].$1,
                              timeOnly: true,
                              fallback: events[i].$8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  ];
}
