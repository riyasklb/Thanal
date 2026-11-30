import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/net_image.dart';
import '../../../../core/widgets/pressable.dart';
import 'hero_art.dart';
import 'waving_hand.dart';

/// Top of Home: the house photo sits behind the header on the right and
/// dissolves into the ivory page; header and greeting sit on top.
class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.header,
    required this.userName,
    required this.imageUrl,
    this.onPlay,
  });

  final Widget header;
  final String userName;
  final String imageUrl;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final w = context.screenWidth;

    return Stack(
      children: [
        // Photo — right 62%, from just under the header line to the bottom.
        Positioned(
          right: 0,
          top: 64,
          bottom: 0,
          width: w * 0.58,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NetImage(
                imageUrl,
                alignment: const Alignment(0.15, 0),
                semanticLabel: 'Gandhibhavan care home building',
                fallback: const CustomPaint(painter: HeroArtPainter()),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [AppColors.ivory, Color(0x00F7F3EA)],
                    stops: [0.0, 0.42],
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.ivory,
                      Color(0x00F7F3EA),
                      Color(0x00F7F3EA),
                      AppColors.ivory,
                    ],
                    stops: [0.0, 0.12, 0.8, 1.0],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Header + greeting
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, 22, AppSpacing.gutter, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 2,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(1),
                      gradient: LinearGradient(colors: [
                        AppColors.gold,
                        AppColors.gold.withValues(alpha: 0),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${Formatters.greeting()},',
                    style: AppTypography.serif(context.rs(22),
                        weight: FontWeight.w500, height: 1.15),
                  ),
                  Semantics(
                    header: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          userName,
                          style: AppTypography.serif(context.rs(40),
                              weight: FontWeight.w800,
                              height: 1.1,
                              letterSpacing: -0.6),
                        ),
                        const SizedBox(width: 6),
                        // Gold on the light phone header (sun-yellow is for dark).
                        WavingHand(size: context.rs(30), color: AppColors.gold),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: w * 0.46,
                    child: Text(
                      'Together for a happier tomorrow',
                      style: text.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                          height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // "Our Home" play pill
        Positioned(
          right: AppSpacing.gutter,
          bottom: 24,
          child: Pressable(
            onTap: onPlay,
            semanticLabel: 'Play Our Home video',
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 34),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 8, 14, 8),
                    decoration: BoxDecoration(
                      color: AppColors.charcoal.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text('Our Home',
                        style: text.labelMedium?.copyWith(
                            color: AppColors.ivory, fontSize: 13)),
                  ),
                ),
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.play_arrow_rounded,
                      size: 26, color: AppColors.forest),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
