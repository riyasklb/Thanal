import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/icon_badge.dart';
import '../../../../core/widgets/pressable.dart';

class QuickAction {
  const QuickAction({
    required this.label,
    required this.caption,
    required this.icon,
    required this.onTap,
    this.emphasis = false,
  });

  final String label;
  final String caption;
  final IconData icon;
  final VoidCallback onTap;

  /// The primary action renders in forest green.
  final bool emphasis;
}

/// D. Quick actions — a 2-column grid of generous, clearly tappable tiles.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSpacing.pagePadding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = AppSpacing.sm;
          final tileWidth = (constraints.maxWidth - gap) / 2;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final a in actions)
                SizedBox(width: tileWidth, child: _ActionTile(action: a)),
            ],
          );
        },
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.action});

  final QuickAction action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dark = action.emphasis;
    final fg = dark ? AppColors.ivory : AppColors.charcoal;

    return Pressable(
      onTap: action.onTap,
      semanticLabel: '${action.label}. ${action.caption}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 118),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: dark ? AppColors.forest : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg + 2),
          boxShadow: dark
              ? null
              : [
                  BoxShadow(
                    color: AppColors.forest.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(
                  icon: action.icon,
                  size: 40,
                  iconSize: 20,
                  background: dark
                      ? AppColors.ivory.withValues(alpha: 0.10)
                      : AppColors.cream,
                  foreground: dark ? AppColors.gold : AppColors.primary,
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 18,
                  color: dark
                      ? AppColors.ivory.withValues(alpha: 0.6)
                      : AppColors.muted,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(action.label, style: text.titleSmall?.copyWith(color: fg)),
            const SizedBox(height: 2),
            Text(
              action.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(
                color: dark
                    ? AppColors.ivory.withValues(alpha: 0.72)
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
