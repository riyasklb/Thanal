import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Privacy-first avatar: initials on a soft tint, with an optional photo
/// (only when consent is recorded) and a thin gold ring for emphasis.
class MonogramAvatar extends StatelessWidget {
  const MonogramAvatar({
    super.key,
    required this.name,
    this.size = 48,
    this.background = AppColors.sage,
    this.foreground = AppColors.forest,
    this.image,
    this.ring = false,
  });

  final String name;
  final double size;
  final Color background;
  final Color foreground;
  final ImageProvider? image;
  final bool ring;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final avatar = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        image: image == null
            ? null
            : DecorationImage(image: image!, fit: BoxFit.cover),
      ),
      child: image == null
          ? Text(
              _initials,
              style: GoogleFonts.manrope(
                fontSize: size * 0.36,
                fontWeight: FontWeight.w700,
                color: foreground,
                letterSpacing: -0.3,
              ),
            )
          : null,
    );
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
