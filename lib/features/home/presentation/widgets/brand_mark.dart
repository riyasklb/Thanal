import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Gandhibhavan International Trust emblem.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40, this.shadow = true});

  static const asset = 'assets/images/gandhibhavan_logo.png';

  final double size;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Semantics(
      image: true,
      label: 'Gandhibhavan International Trust logo',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surface,
          boxShadow: shadow
              ? [
                  BoxShadow(
                    color: AppColors.forest.withValues(alpha: 0.10),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Image.asset(
          asset,
          width: size,
          height: size,
          cacheWidth: (size * dpr).round(),
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
