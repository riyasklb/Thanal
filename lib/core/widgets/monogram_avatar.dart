import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Avatar that shows a photo when one is set (fading in once loaded) and
/// otherwise — or if the photo fails to load — calm initials on a tint.
/// A thin gold ring can be added for emphasis.
class MonogramAvatar extends StatelessWidget {
  const MonogramAvatar({
    super.key,
    required this.name,
    this.size = 48,
    this.background = AppColors.sage,
    this.foreground = AppColors.forest,
    this.image,
    this.imageAlignment = Alignment.center,
    this.ring = false,
  });

  final String name;
  final double size;
  final Color background;
  final Color foreground;
  final ImageProvider? image;

  /// Which part of a non-square photo stays in the circle.
  final Alignment imageAlignment;
  final bool ring;

  String get _initials {
    // Only words that start with a letter — skips "[note]", "(2)", "-".
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && RegExp(r'^\p{L}', unicode: true).hasMatch(w))
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final initials = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        _initials,
        style: GoogleFonts.manrope(
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
          color: foreground,
          letterSpacing: -0.3,
        ),
      ),
    );

    Widget avatar = initials;
    if (image != null) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      avatar = ClipOval(
        child: SizedBox.square(
          dimension: size,
          child: Image(
            // Decode at display size — a 1280px photo for a 44px circle
            // would waste memory.
            image: ResizeImage(image!,
                width: (size * dpr).round(), policy: ResizeImagePolicy.fit),
            fit: BoxFit.cover,
            alignment: imageAlignment,
            excludeFromSemantics: true,
            frameBuilder: (context, child, frame, sync) => Stack(
              fit: StackFit.expand,
              children: [
                initials,
                AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 300),
                  child: child,
                ),
              ],
            ),
            errorBuilder: (context, _, _) => initials,
          ),
        ),
      );
    }

    if (!ring) return avatar;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.gold, width: 1.2),
      ),
      child: avatar,
    );
  }
}
