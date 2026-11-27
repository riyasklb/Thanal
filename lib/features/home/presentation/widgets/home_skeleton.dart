import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/skeleton.dart';

/// Loading state that mirrors the real layout, so content lands in place
/// without a jump.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading home',
      child: Shimmer(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            top: MediaQuery.paddingOf(context).top + AppSpacing.xs,
          ),
          children: [
            // Header
            const Padding(
              padding: AppSpacing.pagePadding,
              child: Row(
                children: [
                  SkeletonBox(width: 42, height: 42, radius: 13),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 120, height: 11),
                        SizedBox(height: 8),
                        SkeletonBox(width: 150, height: 16),
                      ],
                    ),
                  ),
                  SkeletonBox.circle(size: 44),
                  SizedBox(width: AppSpacing.xs),
                  SkeletonBox.circle(size: 44),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            // Hero
            const Padding(
              padding: AppSpacing.pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 260, height: 30, radius: 10),
                  SizedBox(height: 10),
                  SkeletonBox(width: 170, height: 30, radius: 10),
                  SizedBox(height: 16),
                  SkeletonBox(height: 14),
                  SizedBox(height: 8),
                  SkeletonBox(width: 220, height: 14),
                  SizedBox(height: AppSpacing.xl),
                  SkeletonBox(height: 200, radius: AppRadius.xxl),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.section),
            // Impact
            Padding(
              padding: AppSpacing.pagePadding,
              child: Container(
                height: 128,
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.section),
            // Quick actions
            const Padding(
              padding: AppSpacing.pagePadding,
              child: Row(
                children: [
                  Expanded(child: SkeletonBox(height: 118, radius: 22)),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(child: SkeletonBox(height: 118, radius: 22)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
