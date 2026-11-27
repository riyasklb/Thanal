import 'package:flutter/material.dart';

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
        color: Color(0xFFF2E8D5),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.chevron_right_rounded,
          size: size * 0.62, color: const Color(0xFF252B27)),
    );
  }
}

/// Shared Home card surface: one radius, one border, one shadow.
abstract final class HomeCard {
  static const radius = 22.0;

  static BoxDecoration decoration() => BoxDecoration(
        color: const Color(0xFFFBFAF6),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14173D32),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      );
}
