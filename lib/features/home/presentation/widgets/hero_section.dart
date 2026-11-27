import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/responsive.dart';
import 'hero_art.dart';

/// B. Welcome — editorial heading, supporting line and a layered image.
class HeroSection extends StatelessWidget {
  const HeroSection({
    super.key,
    this.image,
    this.caption = '12 families reached this week',
  });

  /// Optional consented photograph. Falls back to the vector illustration.
  final ImageProvider? image;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final heading = text.displaySmall!.copyWith(fontSize: context.rs(32));

    return Padding(
      padding: AppSpacing.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Making a difference,\n'),
                  TextSpan(
                    text: 'together.',
                    style: heading.copyWith(color: AppColors.primary),
                  ),
                ],
              ),
              style: heading,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Every person matters. Every act of kindness creates a better tomorrow.',
            style: text.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.xl),
          _LayeredImage(image: image, caption: caption),
        ],
      ),
    );
  }
}

class _LayeredImage extends StatelessWidget {
  const _LayeredImage({required this.image, required this.caption});

  final ImageProvider? image;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final height = (context.screenWidth * 0.52).clamp(180.0, 230.0);
    const radius = BorderRadius.all(Radius.circular(AppRadius.xxl));

    return Padding(
      // Room for the offset outline layer behind the image.
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Subtle layering: a hairline gold frame offset behind the image.
          Positioned.fill(
            left: 8,
            top: 8,
            right: -8,
            bottom: -8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
          Semantics(
            image: true,
            label:
                'Illustration of homes on a hillside at sunrise with a family walking together',
            child: ClipRRect(
              borderRadius: radius,
              child: SizedBox(
                height: height,
                width: double.infinity,
                child: image != null
                    ? Image(image: image!, fit: BoxFit.cover)
                    : const CustomPaint(painter: HeroArtPainter()),
              ),
            ),
          ),
          Positioned(
            left: 14,
            bottom: 14,
            child: _GlassCaption(text: caption),
          ),
        ],
      ),
    );
  }
}

class _GlassCaption extends StatelessWidget {
  const _GlassCaption({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
      decoration: BoxDecoration(
        color: AppColors.ivory.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              color: AppColors.forest,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.favorite_rounded,
                size: 12, color: AppColors.gold),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: AppColors.charcoal),
          ),
        ],
      ),
    );
  }
}
