import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../data/events/house_event.dart';

/// A month at a glance: every day with an event gets coloured dots (one per
/// event, in its kind's colour). Today is ringed; the day of the open event
/// is filled. Tap a day to open its event; the arrows change month.
class EventCalendar extends StatelessWidget {
  const EventCalendar({
    super.key,
    required this.month,
    required this.events,
    required this.selectedDay,
    required this.onMonth,
    required this.onDay,
  });

  /// Any day in the month to show.
  final DateTime month;
  final List<HouseEvent> events;
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onDay;

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static bool _same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday first
    final byDay = <int, List<HouseEvent>>{};
    for (final e in events) {
      if (e.status == EventStatus.cancelled) continue;
      if (e.day.year == month.year && e.day.month == month.month) {
        (byDay[e.day.day] ??= []).add(e);
      }
    }
    final count = byDay.values.fold(0, (s, l) => s + l.length);
    final isThisMonth = month.year == now.year && month.month == now.month;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.hairline),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A1E293B), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '${_months[month.month - 1]}'
                        '${month.year == now.year ? '' : ' ${month.year}'}',
                        style: AppTypography.serif(20)),
                    Text(
                        count == 0
                            ? 'Nothing planned'
                            : '$count event${count == 1 ? '' : 's'}',
                        style: text.bodySmall),
                  ],
                ),
              ),
              if (!isThisMonth)
                TextButton(
                  onPressed: () => onMonth(today),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      visualDensity: VisualDensity.compact),
                  child: const Text('Today'),
                ),
              IconButton(
                tooltip: 'Previous month',
                onPressed: () =>
                    onMonth(DateTime(month.year, month.month - 1)),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: () =>
                    onMonth(DateTime(month.year, month.month + 1)),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, d) in _weekdays.indexed)
                Expanded(
                  child: Center(
                    child: Text(d,
                        style: text.labelSmall?.copyWith(
                            color: i >= 5
                                ? AppColors.goldDeep
                                : AppColors.textSecondary)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var row = 0; row * 7 < lead + days; row++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Builder(builder: (context) {
                      final n = row * 7 + col - lead + 1;
                      if (n < 1 || n > days) return const SizedBox(height: 44);
                      final day = DateTime(month.year, month.month, n);
                      return _Day(
                        day: n,
                        events: byDay[n] ?? const [],
                        today: _same(day, today),
                        selected:
                            selectedDay != null && _same(day, selectedDay!),
                        past: day.isBefore(today),
                        onTap: () => onDay(day),
                      );
                    }),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.events,
    required this.today,
    required this.selected,
    required this.past,
    required this.onTap,
  });

  final int day;
  final List<HouseEvent> events;
  final bool today;
  final bool selected;
  final bool past;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final has = events.isNotEmpty;
    final fg = selected
        ? AppColors.ivory
        : past
            ? AppColors.muted
            : has
                ? AppColors.charcoal
                : AppColors.textSecondary;
    return Semantics(
      button: has,
      selected: selected,
      label: has
          ? '$day, ${events.map((e) => e.title).join(', ')}'
          : '$day',
      excludeSemantics: true,
      child: InkWell(
        onTap: has ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 44,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? AppColors.forest
                      : has && !past
                          ? AppColors.cream
                          : null,
                  border: today && !selected
                      ? Border.all(color: AppColors.gold, width: 1.8)
                      : null,
                ),
                child: Text('$day',
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight:
                            has || today ? FontWeight.w800 : FontWeight.w500,
                        color: fg)),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final e in events.take(3))
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: past
                              ? AppColors.muted
                              : e.kind.accent,
                        ),
                      ),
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
