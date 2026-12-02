import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/insights/insights.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../alerts/alert_card.dart';
import '../../rooms/resident_room_card.dart';
import '../../shared/insight_card.dart';
import '../sheets/document_sheets.dart';
import '../widgets/profile_parts.dart';

/// [basic]: only who they are — for front office (no health or legal).
List<Widget> overviewTab(BuildContext context, Resident r,
    {bool basic = false}) {
  final text = Theme.of(context).textTheme;
  final alerts = AppScope.of(context).store.alertsFor(r.id);
  final now = DateTime.now();
  final bday = r.daysToBirthday(now);

  final about = ProfileSection(
      title: 'About',
      child: InfoCard(children: [
        FactRow(
          icon: Icons.cake_outlined,
          label: r.dobApproximate ? 'Born' : 'Birthday',
          value: r.dobApproximate
              ? 'Around ${r.dateOfBirth.year} · estimated'
              : '${Formatters.fullDate(r.dateOfBirth)}'
                  '${bday == 0 ? ' · Today 🎂' : bday <= 30 ? ' · in $bday days' : ''}',
        ),
        if (r.nativePlace.isNotEmpty)
          FactRow(icon: Icons.home_work_outlined, label: 'Native place', value: r.nativePlace),
        FactRow(icon: Icons.translate_rounded, label: 'Language', value: r.language),
        FactRow(
            icon: Icons.event_available_outlined,
            label: 'Admitted',
            value: '${Formatters.fullDate(r.admittedOn)} · ${Formatters.since(r.admittedOn)}'),
        FactRow(icon: Icons.tag_rounded, label: 'Register no.', value: r.id, last: true),
      ]),
    );
  final room = AppScope.of(context).auth.role.seesRooms
      ? ResidentRoomSection(resident: r)
      : null;
  if (basic) return [about, ?room];

  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: InsightCard(
        insight: ResidentInsight.of(r, alerts, now,
            givenToday: AppScope.of(context).care.givenToday(r, now)),
        collapsedLines: 5,
      ),
    ),
    ProfileSection(
      title: 'AI alerts',
      subtitle: 'Smart checks on vitals, medicines and visits',
      child: alerts.isEmpty
          ? const SoftEmpty(
              icon: Icons.verified_outlined,
              text: 'No alerts — all checks look normal.')
          : Column(
              children: [
                for (final a in alerts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AlertCard(alert: a),
                  ),
              ],
            ),
    ),
    ProfileSection(
      title: 'Care snapshot',
      child: InfoCard(children: [
        if (r.allergies.isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.attentionSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    size: 18, color: AppColors.attention),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Allergic to ${r.allergies.join(', ')}',
                      style: text.labelLarge
                          ?.copyWith(color: AppColors.attention)),
                ),
              ],
            ),
          ),
        FactRow(icon: r.mobility.icon, label: 'Mobility', value: r.mobility.label),
        FactRow(icon: Icons.restaurant_outlined, label: 'Diet', value: r.diet),
        FactRow(icon: Icons.bloodtype_outlined, label: 'Blood group', value: r.bloodGroup),
        FactRow(
            icon: Icons.support_agent_outlined,
            label: 'Case worker',
            value: r.caseWorker,
            last: true),
      ]),
    ),
    ?room,
    about,
    if (r.goals.isNotEmpty)
      ProfileSection(
        title: r.isMinor ? 'Individual care plan' : 'Care plan',
        child: InfoCard(
          padding: const EdgeInsets.all(14),
          children: [
            for (var i = 0; i < r.goals.length; i++) ...[
              if (i > 0) const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                      child: Text(r.goals[i].title, style: text.labelLarge)),
                  Text('${(r.goals[i].progress * 100).round()}%',
                      style: text.labelMedium?.copyWith(
                          color: r.goals[i].progress >= 1
                              ? AppColors.success
                              : AppColors.textSecondary)),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: r.goals[i].progress,
                  minHeight: 6,
                  backgroundColor: AppColors.cream,
                  color: r.goals[i].progress >= 1
                      ? AppColors.success
                      : AppColors.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    if (r.legal != null)
      ProfileSection(
        title: 'Legal & custody',
        child: InfoCard(children: [
          FactRow(
              icon: Icons.gavel_rounded,
              label: 'Next hearing',
              value:
                  '${Formatters.dayDate(r.legal!.nextHearing)} · ${Formatters.time(r.legal!.nextHearing)}'),
          FactRow(icon: Icons.info_outline_rounded, label: 'Status', value: r.legal!.status),
          FactRow(icon: Icons.account_balance_outlined, label: 'Authority', value: r.legal!.authority),
          FactRow(icon: Icons.numbers_rounded, label: 'Case no.', value: r.legal!.caseNumber),
          FactRow(
              icon: Icons.shield_outlined,
              label: 'Guardian',
              value: r.legal!.guardian ?? 'None assigned',
              last: true),
        ]),
      ),
    ProfileSection(
      title: 'Documents & media',
      subtitle: 'Papers to keep, medical files, photos & videos',
      actionLabel: AppScope.of(context).auth.role.seesHealth ? 'Add' : null,
      actionIcon: Icons.add_rounded,
      onAction: AppScope.of(context).auth.role.seesHealth
          ? () => showAddDocumentFlow(context, r)
          : null,
      child: DocumentsCard(resident: r),
    ),
    if (r.belongings.isNotEmpty)
      ProfileSection(
        title: 'Belongings',
        subtitle: 'Handed over on admission · property register',
        child: InfoCard(children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in r.belongings)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(b, style: text.labelLarge),
                  ),
              ],
            ),
          ),
        ]),
      ),
  ];
}
