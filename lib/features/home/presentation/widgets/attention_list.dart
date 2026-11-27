import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../data/models.dart';

/// D. Needs attention — the reason staff open the app. Calm urgency:
/// a coloured spine + label, never a wall of red.
class AttentionList extends StatelessWidget {
  const AttentionList({super.key, required this.items, this.onTap});

  final List<AttentionItem> items;
  final ValueChanged<AttentionItem>? onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const EmptyState(
        compact: true,
        icon: Icons.task_alt_rounded,
        title: 'All calm here',
        message: 'Nothing needs your attention in this home right now.',
      );
    }
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.04),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(indent: 72),
              _AttentionRow(
                item: items[i],
                onTap: onTap == null ? null : () => onTap!(items[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({required this.item, this.onTap});

  final AttentionItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final u = item.urgency;
    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel: '${u.label}: ${item.title}. ${item.detail}. ${item.when}',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.md, 14, AppSpacing.md, 14),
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
                  const SizedBox(height: 2),
                  Text(item.detail,
                      style: text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  u.label,
                  style: text.labelMedium
                      ?.copyWith(color: u.color, fontSize: 11.5),
                ),
                const SizedBox(height: 3),
                Text(item.when, style: text.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
