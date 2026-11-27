import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/skeleton.dart';

/// Loading state that mirrors the Home layout.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: Shimmer(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + AppSpacing.sm),
          children: const [
            Padding(
              padding: AppSpacing.pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SkeletonBox(width: 56, height: 56, radius: 18),
                      SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 160, height: 22),
                            SizedBox(height: 8),
                            SkeletonBox(width: 130, height: 12),
                          ],
                        ),
                      ),
                      SkeletonBox.circle(size: 56),
                    ],
                  ),
                  SizedBox(height: 40),
                  SkeletonBox(width: 160, height: 26, radius: 8),
                  SizedBox(height: 10),
                  SkeletonBox(width: 120, height: 44, radius: 10),
                  SizedBox(height: 14),
                  SkeletonBox(width: 200, height: 14),
                  SizedBox(height: 70),
                  SkeletonBox(height: 136, radius: 30),
                  SizedBox(height: AppSpacing.section),
                  SkeletonBox(width: 180, height: 26),
                  SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(child: SkeletonBox(height: 196, radius: 20)),
                      SizedBox(width: AppSpacing.sm),
                      Expanded(child: SkeletonBox(height: 196, radius: 20)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
