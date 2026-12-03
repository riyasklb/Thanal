import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/chevron_button.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../data/events/house_event.dart';
import '../../../events/event_parts.dart';

/// Next celebration — one calm row: gold date tile · details · chevron.
class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event, this.onTap});

  /// Null when nothing is planned — then it invites planning one.
  final HouseEvent? event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final event = this.event;
    if (event == null) return _empty(context);
    final now = DateTime.now();
    final d = event.startsAt;
    final day = Formatters.weekdaysShort[d.weekday - 1];
    final month = Formatters.monthsShort[d.month - 1];

    return Padding(
      padding: AppSpacing.pagePadding,
      child: Pressable(
        onTap: onTap,
        pressedScale: 0.985,
        semanticLabel:
            '${event.title}, ${Formatters.longDate(d)}, ${event.timeLabel}, ${event.place}. ${eventWhen(event, now)}. View details',
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: HomeCard.decoration(),
          child: Row(
            children: [
              Container(
                width: 60,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFF8ECD8), Color(0xFFF0DDBC)],
                  ),
                ),
                child: Column(
                  children: [
                    Text(day,
                        style: text.labelMedium?.copyWith(
                            color: AppColors.goldDeep, fontSize: 11)),
                    Text('${d.day}',
                        style: AppTypography.figure(26, height: 1.1)),
                    Text(month,
                        style: text.labelMedium?.copyWith(
                            color: AppColors.goldDeep, fontSize: 11)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_nextLabel(event.kind),
                        style: text.labelSmall?.copyWith(fontSize: 10)),
                    const SizedBox(height: 3),
                    Text(event.title,
                        style: text.titleSmall?.copyWith(fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 5),
                    _Meta(icon: Icons.schedule_rounded, text: event.timeLabel),
                    if (event.place.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      _Meta(icon: Icons.location_on_outlined, text: event.place),
                    ],

                  ],
                ),
              ),
              const SizedBox(width: 8),
              const ChevronButton(),
              const SizedBox(width: 2),
            ],
          ),
        ),
      ),
    );
  }
  Widget _empty(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Pressable(
        onTap: onTap,
        pressedScale: 0.985,
        semanticLabel: 'No events planned. Plan one',
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: HomeCard.decoration(),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                    color: AppColors.sand, shape: BoxShape.circle),
                child: const Icon(Icons.celebration_outlined,
                    color: AppColors.goldDeep),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nothing planned yet', style: text.titleSmall),
                    Text('Plan the next celebration or visit',
                        style: text.bodySmall),
                  ],
                ),
              ),
              const ChevronButton(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary, fontSize: 12.5)),
        ),
      ],
    );
  }
}

/// "NEXT MEETING", "NEXT FESTIVAL"… — "NEXT EVENT" for anything else.
String _nextLabel(EventType kind) => switch (kind) {
      EventType.other => 'NEXT EVENT',
      _ => 'NEXT ${kind.label.toUpperCase()}',
    };
