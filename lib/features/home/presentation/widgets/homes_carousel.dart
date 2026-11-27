import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/icon_badge.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../core/widgets/snap_scroll_physics.dart';
import '../../../../data/models.dart';

/// E. Our homes — snapping shelf of care homes with occupancy and staffing.
class HomesCarousel extends StatelessWidget {
  const HomesCarousel({super.key, required this.homes, this.onHomeTap});

  final List<CareHome> homes;
  final ValueChanged<CareHome>? onHomeTap;

  static const _cardWidth = 212.0;
  static const _gap = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    return SizedBox(
      height: 196 * scale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: AppSpacing.pagePadding,
        physics: const SnapScrollPhysics(
          itemExtent: _cardWidth + _gap,
          parent: BouncingScrollPhysics(),
        ),
        itemCount: homes.length,
        separatorBuilder: (_, _) => const SizedBox(width: _gap),
        itemBuilder: (context, i) => SizedBox(
          width: _cardWidth,
          child: _HomeCard(
            home: homes[i],
            onTap: onHomeTap == null ? null : () => onHomeTap!(homes[i]),
          ),
        ),
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({required this.home, this.onTap});

  final CareHome home;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = home.careType;
    final pct = (home.occupancy * 100).round();
    final nearlyFull = home.occupancy >= 0.92;

    return Pressable(
      onTap: onTap,
      semanticLabel:
          '${home.name}. ${home.residents} of ${home.capacity} beds. ${home.staffOnDuty} staff on duty',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.05),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(
                  icon: c.icon,
                  size: 42,
                  iconSize: 20,
                  background: c.tint,
                  foreground: c.accent,
                ),
                const Spacer(),
                Text(c.label, style: text.bodySmall),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              home.name,
              style: text.titleSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('${home.residents}',
                    style: text.titleLarge?.copyWith(height: 1)),
                Text(' / ${home.capacity} beds', style: text.bodySmall),
                const Spacer(),
                Text(
                  '$pct%',
                  style: text.labelMedium?.copyWith(
                    color: nearlyFull ? AppColors.warning : AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: home.occupancy,
                minHeight: 5,
                backgroundColor: AppColors.cream,
                color: nearlyFull ? AppColors.gold : AppColors.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.badge_outlined,
                    size: 15, color: AppColors.muted),
                const SizedBox(width: 6),
                Text('${home.staffOnDuty} staff on duty',
                    style: text.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
