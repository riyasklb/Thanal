import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The one "go" affordance used across Home cards — same size, colour and
/// shape everywhere so the screen reads as one system.
class ChevronButton extends StatelessWidget {
  const ChevronButton({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.sand,
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.chevron_right_rounded,
          size: size * 0.62, color: AppColors.charcoal),
    );
  }
}

/// Shared Home card surface: one radius, one border, one shadow.
abstract final class HomeCard {
  static const radius = 22.0;

  static BoxDecoration decoration() => BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x141E3D34),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      );
}
