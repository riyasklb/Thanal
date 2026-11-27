import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../data/models.dart';

/// F. Today — a flat, hairline-separated agenda with a live "now" marker.
class TodaySchedule extends StatelessWidget {
  const TodaySchedule({super.key, required this.events, DateTime? now})
      : _now = now;

  final List<ScheduleEvent> events;
  final DateTime? _now;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const EmptyState(
        compact: true,
        icon: Icons.event_available_outlined,
        title: 'A quiet day',
        message: 'No appointments scheduled for this home today.',
      );
    }
    final now = _now ?? DateTime.now();
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Column(
        children: [
          for (var i = 0; i < events.length; i++) ...[
            if (i > 0) const Divider(indent: 72),
            _EventRow(event: events[i], now: now),
          ],
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.now});

  final ScheduleEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final end = event.start.add(Duration(minutes: event.minutes));
    final isNow = now.isAfter(event.start) && now.isBefore(end);
    final isPast = now.isAfter(end);
    final duration = event.minutes >= 60
        ? '${event.minutes ~/ 60} hr${event.minutes % 60 > 0 ? ' ${event.minutes % 60} min' : ''}'
        : '${event.minutes} min';

    return Semantics(
      label:
          '${Formatters.time(event.start)}, ${event.title}, ${event.detail}, $duration${isNow ? ', happening now' : ''}',
      excludeSemantics: true,
      child: Opacity(
        opacity: isPast ? 0.55 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 60,
                child: Text(
                  Formatters.time(event.start),
                  style: text.labelLarge?.copyWith(fontSize: 13),
                ),
              ),
              Container(
                width: 3,
                height: 38,
                margin: const EdgeInsets.only(right: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: event.kind.color.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(event.title,
                              style: text.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                        ),
                        if (isNow) ...[
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.forest,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              'NOW',
                              style: text.labelSmall?.copyWith(
                                color: AppColors.gold,
                                fontSize: 9.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text('${event.detail} · $duration',
                        style: text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(event.kind.icon, size: 18, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
