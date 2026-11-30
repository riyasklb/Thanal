import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';

import '../../core/layout/readable_width.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../../data/team/team.dart';
import '../residents/resident_profile_screen.dart';
import '../shared/by_line.dart' show WhoAvatar;
import '../team/member_screen.dart';
import '../residents/widgets/profile_parts.dart';
import '../shared/page_header.dart';

/// Birthdays in the next 60 days — today, this week, this month, later.
class BirthdaysScreen extends StatelessWidget {
  const BirthdaysScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ReadableWidth(child: BirthdaysScreen())));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final store = app.store;
    final now = DateTime.now();
    final list = store.upcomingBirthdays(60);
    final team = app.team.upcomingBirthdays(60, now);
    final sections = <String, List<Resident>>{
      'Today': list.where((r) => r.daysToBirthday(now) == 0).toList(),
      'This week': list
          .where((r) => r.daysToBirthday(now) > 0 && r.daysToBirthday(now) <= 7)
          .toList(),
      'Next 30 days': list
          .where((r) => r.daysToBirthday(now) > 7 && r.daysToBirthday(now) <= 30)
          .toList(),
      'Later': list.where((r) => r.daysToBirthday(now) > 30).toList(),
    }..removeWhere((_, v) => v.isEmpty);

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 32),
          children: [
            PageHeader(
              title: 'Birthdays',
              subtitle: team.isEmpty
                  ? '${list.length} in the next 60 days'
                  : '${list.length} residents and ${team.length} of the team in the next 60 days',
            ),
            if (list.isEmpty && team.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: SoftEmpty(
                    icon: Icons.cake_outlined,
                    text: 'No birthdays in the next two months.'),
              ),
            for (final entry in sections.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                child: Text(entry.key.toUpperCase(), style: text.labelSmall),
              ),
              for (final r in entry.value)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: _BirthdayCard(resident: r, now: now),
                ),
            ],
            if (team.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
                child: Text('OUR TEAM', style: text.labelSmall),
              ),
              for (final (who, days) in team)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: _TeamBirthdayCard(who: who, days: days, now: now),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BirthdayCard extends StatelessWidget {
  const _BirthdayCard({required this.resident, required this.now});

  final Resident resident;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final store = AppScope.of(context).store;
    final r = resident;
    final d = r.daysToBirthday(now);
    final today = d == 0;
    final next = DateTime(now.year, now.month, now.day + d);
    final turning = today ? r.ageOn(now) : r.ageOn(now) + 1;
    final planned = store.isCelebrationPlanned(r.id);

    return Pressable(
      onTap: () => ResidentProfileScreen.open(context, r.id),
      pressedScale: 0.985,
      semanticLabel: '${r.displayName} turns $turning on ${Formatters.dayDate(next)}',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: today
              ? const LinearGradient(
                  colors: [Color(0xFFF8ECD8), Color(0xFFFCF6EA)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight)
              : null,
          color: today ? null : AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: today ? AppColors.gold.withValues(alpha: 0.6) : AppColors.hairline),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ResidentAvatar(resident: r, size: 56),
                if (today)
                  const Positioned(
                      right: -4,
                      bottom: -4,
                      child: Text('🎂', style: TextStyle(fontSize: 20))),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.displayName,
                      style: text.titleSmall?.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                      'Turns $turning${r.dobApproximate ? ' (approx.)' : ''} · ${Formatters.dayDate(next)}',
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                  Text(r.room, style: text.bodySmall?.copyWith(fontSize: 12)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(today ? 'Today' : (d == 1 ? 'Tomorrow' : 'in $d days'),
                    style: text.labelLarge?.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: today ? AppColors.goldDeep : AppColors.charcoal)),
                const SizedBox(height: 6),
                Pressable(
                  onTap: () {
                    store.toggleCelebration(r.id);
                    showToast(
                        planned
                            ? 'The celebration for ${r.firstName} is cancelled.'
                            : 'We’ll celebrate ${r.firstName}’s birthday together 🎉',
                        title: planned
                            ? 'Celebration cancelled'
                            : 'Celebration planned',
                        tone: planned ? ToastTone.info : ToastTone.celebrate);
                  },
                  semanticLabel: planned ? 'Celebration planned' : 'Plan celebration',
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: planned ? AppColors.forest : AppColors.cream,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(planned ? Icons.check_rounded : Icons.celebration_outlined,
                            size: 14,
                            color: planned ? AppColors.gold : AppColors.forest),
                        const SizedBox(width: 4),
                        Text(planned ? 'Planned' : 'Plan',
                            style: text.labelMedium?.copyWith(
                                fontSize: 12,
                                color: planned ? AppColors.ivory : AppColors.forest)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A colleague's birthday: day and month only — never their age.
class _TeamBirthdayCard extends StatelessWidget {
  const _TeamBirthdayCard(
      {required this.who, required this.days, required this.now});

  final Who who;
  final int days;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final me = AppScope.of(context).team.isMe(who.userId);
    final today = days == 0;
    final on = DateTime(now.year, now.month, now.day + days);
    return Pressable(
      onTap: () => MemberScreen.open(context, who.userId),
      pressedScale: 0.985,
      semanticLabel: '${who.name}’s birthday, ${Formatters.dayDate(on)}',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: today ? AppColors.sand : AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: today
                  ? AppColors.gold.withValues(alpha: 0.6)
                  : AppColors.hairline),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                WhoAvatar(who: who, size: 48),
                if (today)
                  const Positioned(
                      right: -4,
                      bottom: -4,
                      child: Text('🎉', style: TextStyle(fontSize: 18))),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(me ? '${who.name} (you)' : who.name,
                      style: text.titleSmall?.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text('${who.role.label} · ${Formatters.dayDate(on)}',
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                ],
              ),
            ),
            Text(today ? 'Today' : (days == 1 ? 'Tomorrow' : 'in $days days'),
                style: text.labelLarge?.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: today ? AppColors.goldDeep : AppColors.charcoal)),
          ],
        ),
      ),
    );
  }
}
