import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../theme/app_colors.dart';
import 'monogram_avatar.dart';
import 'throttled_network_image.dart';

/// A resident's portrait (illustrated) with initials fallback and an
/// optional status dot.
class ResidentAvatar extends StatelessWidget {
  const ResidentAvatar({
    super.key,
    required this.resident,
    this.size = 48,
    this.ring = false,
    this.showStatus = false,
    this.heroTag,
  });

  final Resident resident;
  final double size;
  final bool ring;
  final bool showStatus;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final r = resident;
    Widget avatar = MonogramAvatar(
      name: r.fullName,
      size: size,
      ring: ring,
      background: r.careType.tint,
      image: switch (r.photoUrl) {
        null => null,
        // Photo taken on this phone at admission.
        final p when p.startsWith('/') => FileImage(File(p)),
        final p => ThrottledNetworkImage(p),
      },
    );
    if (heroTag != null) avatar = Hero(tag: heroTag!, child: avatar);
    if (!showStatus) return avatar;

    final dot = switch (r.status) {
      ResidentStatus.present => r.activeVisit != null ? AppColors.gold : null,
      ResidentStatus.hospital => AppColors.attention,
      ResidentStatus.leave => AppColors.info,
      ResidentStatus.left => AppColors.muted,
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        if (dot != null)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * 0.28,
              height: size * 0.28,
              decoration: BoxDecoration(
                color: dot,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.ivory, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
