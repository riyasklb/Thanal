import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../data/auth/app_role.dart';
import '../../data/events/house_event.dart';
import '../../state/app_scope.dart';

// ------------------------------------------------------------ Who may

/// Care and front-office staff plan events (the database agrees).
bool canPlanEvents(BuildContext context) =>
    AppScope.of(context).auth.role != AppRole.staff;

bool _admin(AppRole r) => r == AppRole.superAdmin || r == AppRole.manager;

/// Managers, whoever planned it, and the person in charge.
bool canEditEvent(BuildContext context, HouseEvent e) {
  final app = AppScope.of(context);
  return _admin(app.auth.role) ||
      app.team.isMe(e.createdBy) ||
      app.team.isMe(e.inCharge);
}

/// Editors — and the person a task was given to, for their own task.
bool canTickTask(BuildContext context, HouseEvent e, EventTask t) =>
    canEditEvent(context, e) || AppScope.of(context).team.isMe(t.assignee);

bool canRemoveEvent(BuildContext context, HouseEvent e) {
  final app = AppScope.of(context);
  return _admin(app.auth.role) || app.team.isMe(e.createdBy);
}

// ------------------------------------------------------------- Words

/// "Today", "Tomorrow", "In 5 days", "Now on", "Held", "Cancelled".
String eventWhen(HouseEvent e, DateTime now) {
  if (e.status == EventStatus.cancelled) return 'Cancelled';
  if (e.isOn(now)) return 'On now';
  if (e.isPast(now)) return e.status == EventStatus.done ? 'Held' : 'Over';
  final d = e.daysFrom(now);
  return switch (d) {
    0 => 'Today',
    1 => 'Tomorrow',
    < 7 => 'In $d days',
    < 14 => 'Next week',
    _ => 'In ${(d / 7).round()} weeks',
  };
}

/// "Sat, 24 Dec · 6:00 PM – 8:00 PM".
String eventDateLine(HouseEvent e) {
  final day = e.startsAt.year == DateTime.now().year
      ? Formatters.dayDate(e.startsAt)
      : '${Formatters.dayDate(e.startsAt)} ${e.startsAt.year}';
  return '$day · ${e.timeLabel}';
}

/// The share text for a WhatsApp group.
String eventInvite(HouseEvent e) => [
      '*${e.title}*',
      '🗓 ${eventDateLine(e)}',
      if (e.place.isNotEmpty) '📍 ${e.place}',
      if (e.guests.isNotEmpty) '👥 ${e.guests}',
      if (e.notes.isNotEmpty) e.notes,
      '— Gandhibhavan, Pathanapuram',
    ].join('\n');

// ------------------------------------------------------------ Widgets

/// Calendar-page date: month, day, weekday — in the event's colour.
class EventDateTile extends StatelessWidget {
  const EventDateTile({
    super.key,
    required this.date,
    this.kind,
    this.size = 60,
    this.faded = false,
  });

  final DateTime date;
  final EventType? kind;
  final double size;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final bg = faded ? AppColors.neutralSoft : (kind?.tint ?? AppColors.sand);
    final fg = faded
        ? AppColors.textSecondary
        : (kind?.accent ?? AppColors.goldDeep);
    return Container(
      width: size,
      padding: EdgeInsets.symmetric(vertical: size * 0.12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Formatters.monthsShort[date.month - 1].toUpperCase(),
              style: TextStyle(
                  fontSize: size * 0.18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: fg)),
          Text('${date.day}',
              style: AppTypography.serif(size * 0.44,
                  height: 1.05,
                  color: faded ? AppColors.textSecondary : AppColors.charcoal)),
          Text(Formatters.weekdaysShort[date.weekday - 1],
              style: TextStyle(
                  fontSize: size * 0.17,
                  fontWeight: FontWeight.w600,
                  color: fg)),
        ],
      ),
    );
  }
}

/// "4 of 6 ready" with a thin bar.
class ReadinessBar extends StatelessWidget {
  const ReadinessBar({super.key, required this.event, this.compact = false});

  final HouseEvent event;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final total = event.tasks.length;
    if (total == 0) return const SizedBox.shrink();
    final done = event.tasksDone;
    final all = done == total;
    final color = all ? AppColors.success : AppColors.gold;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: done / total,
              minHeight: compact ? 4 : 6,
              backgroundColor: AppColors.cream,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(all ? 'All ready' : '$done of $total ready',
            style: TextStyle(
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: FontWeight.w700,
                color: all ? AppColors.success : AppColors.textSecondary)),
      ],
    );
  }
}

/// Small coloured "Today" / "In 5 days" pill.
class WhenPill extends StatelessWidget {
  const WhenPill({super.key, required this.event, required this.now});

  final HouseEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final label = eventWhen(event, now);
    final (fg, bg) = switch (label) {
      'Cancelled' => (AppColors.attention, AppColors.attentionSoft),
      'On now' || 'Today' => (AppColors.ivory, AppColors.forest),
      'Tomorrow' => (AppColors.goldDeep, AppColors.sand),
      'Held' || 'Over' => (AppColors.textSecondary, AppColors.neutralSoft),
      _ => (AppColors.forest, AppColors.sage),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(label,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w800, color: fg)),
    );
  }
}
