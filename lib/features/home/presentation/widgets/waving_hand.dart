import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// The 👋 after "Good morning, Riyas" — drawn as an icon so it looks the
/// same on every tablet (an emoji depends on the device's fonts), and it
/// waves once when Home opens.
class WavingHand extends StatefulWidget {
  const WavingHand({super.key, required this.size, this.color = AppColors.sun});

  final double size;
  final Color color;

  @override
  State<WavingHand> createState() => _WavingHandState();
}

class _WavingHandState extends State<WavingHand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave;

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400));
    // A moment after the page settles, wave once.
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _wave.forward();
    });
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Waving hand',
      child: AnimatedBuilder(
        animation: _wave,
        builder: (_, child) {
          // Three swings that settle, pivoting at the wrist.
          final t = reduce ? 1.0 : _wave.value;
          final angle =
              math.sin(t * math.pi * 6) * (1 - t) * 0.45 - 0.12 * (1 - t);
          return Transform.rotate(
            angle: angle,
            alignment: const Alignment(0.3, 0.9),
            child: child,
          );
        },
        child: Icon(
          Icons.waving_hand_rounded,
          size: widget.size,
          color: widget.color,
          shadows: const [
            Shadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 3)),
          ],
        ),
      ),
    );
  }
}
