import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/net_image.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../core/widgets/snap_scroll_physics.dart';
import '../../../../data/models.dart';
import 'brand_mark.dart';

/// "Our Moments" — a snapping shelf of photo cards with frosted labels.
class MomentsRow extends StatelessWidget {
  const MomentsRow({super.key, required this.moments, required this.onTap});

  final List<Moment> moments;
  final ValueChanged<Moment> onTap;

  static const _w = 102.0;
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 118,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: AppSpacing.pagePadding,
        physics: const SnapScrollPhysics(
          itemExtent: _w + _gap,
          parent: BouncingScrollPhysics(),
        ),
        itemCount: moments.length,
        separatorBuilder: (_, _) => const SizedBox(width: _gap),
        itemBuilder: (context, i) {
          final m = moments[i];
          return SizedBox(
            width: _w,
            child: Pressable(
              onTap: () => onTap(m),
              semanticLabel: m.kind == MomentKind.brand
                  ? 'Gandhibhavan, together always'
                  : 'Open ${m.label}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: m.kind == MomentKind.brand
                    ? const _BrandCard()
                    : _PhotoCard(moment: m),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({required this.moment});

  final Moment moment;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        NetImage(
          moment.imageUrl!,
          alignment: moment.imageAlignment,
          fallback: ColoredBox(
            color: AppColors.cream,
            child: Icon(moment.icon, size: 36, color: AppColors.muted),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.5, 1],
              colors: [Color(0x00000000), Color(0x88000000)],
            ),
          ),
        ),
        Positioned(
          left: 7,
          bottom: 7,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                color: Colors.black.withValues(alpha: 0.28),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(moment.icon, size: 13, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      moment.label,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(color: Colors.white, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BrandCard extends StatelessWidget {
  const _BrandCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.2),
          radius: 0.9,
          colors: [Color(0xFF2A5A47), AppColors.forest],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const BrandMark(size: 34),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Gandhibhavan',
                  style: AppTypography.serif(15,
                      weight: FontWeight.w600, color: AppColors.gold)),
            ),
            const SizedBox(height: 2),
            Text('Together Always',
                style: AppTypography.serif(11,
                    weight: FontWeight.w400,
                    style: FontStyle.italic,
                    color: AppColors.ivory)),
          ],
        ),
      ),
    );
  }
}
