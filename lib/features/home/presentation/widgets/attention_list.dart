import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../data/models.dart';

/// "Needs your attention" — each row says what, when, and offers one
/// obvious next step (Start / View / Check).
class AttentionList extends StatelessWidget {
  const AttentionList({super.key, required this.items, required this.onTap});

  final List<AttentionItem> items;
  final ValueChanged<AttentionItem> onTap;

  static String actionLabel(AttentionItem item) {
    if (item.actionLabel case final l?) return l;
    if (item.action == AttentionAction.medicationRound) return 'Start';
    if (item.residentId != null) return 'View';
    return 'Check';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (items.isEmpty) {
      return Padding(
        padding: AppSpacing.pagePadding,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.successSoft,
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: Row(
            children: [
              const Icon(Icons.task_alt_rounded, color: AppColors.success),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('All caught up — nothing needs you right now.',
                    style: text.labelLarge),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Column(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(indent: 72, endIndent: 16),
              _Row(item: items[i], onTap: () => onTap(items[i])),
            ],
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.item, required this.onTap});

  final AttentionItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final u = item.urgency;
    final action = AttentionList.actionLabel(item);
    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel:
          '${u.label}, ${item.when}: ${item.title}. ${item.detail}. $action',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 14, AppSpacing.md, 14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: u.background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(item.icon, size: 21, color: u.color),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      style: text.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: u == Urgency.upcoming ? item.when : '${u.label} · ${item.when}',
                        style: text.labelMedium?.copyWith(color: u.color),
                      ),
                      TextSpan(text: '  ·  ${item.detail}'),
                    ]),
                    style: text.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: u == Urgency.overdue ? AppColors.forest : AppColors.cream,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                action,
                style: text.labelMedium?.copyWith(
                  color: u == Urgency.overdue ? AppColors.ivory : AppColors.forest,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
