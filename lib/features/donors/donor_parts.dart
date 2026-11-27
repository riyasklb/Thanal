import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/guests/donor.dart';

/// Initials in a soft circle, tinted by donor kind.
class DonorAvatar extends StatelessWidget {
  const DonorAvatar({super.key, required this.donor, this.size = 48});
  final Donor donor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (donor.kind) {
      DonorKind.person => (AppColors.sand, AppColors.goldDeep),
      DonorKind.family => (AppColors.blush, AppColors.attention),
      DonorKind.organisation => (AppColors.sage, AppColors.forest),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Text(donor.initials,
          style: TextStyle(
              fontSize: size * 0.36,
              fontWeight: FontWeight.w800,
              color: fg,
              letterSpacing: 0.5)),
    );
  }
}

class TagChip extends StatelessWidget {
  const TagChip(this.label, {super.key, this.dark = false});
  final String label;
  final bool dark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: dark ? AppColors.ivory.withValues(alpha: 0.14) : AppColors.cream,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: dark ? AppColors.ivory : AppColors.textSecondary)),
      );
}

/// "2 months ago", "3 weeks ago", "today".
String lastSeen(DateTime? t, DateTime now) {
  if (t == null) return 'No visits yet';
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(t.year, t.month, t.day))
      .inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 14) return '$days days ago';
  if (days < 60) return '${days ~/ 7} weeks ago';
  if (days < 365) return '${days ~/ 30} months ago';
  final y = days ~/ 365;
  return '$y year${y == 1 ? '' : 's'} ago';
}

String inRupees(int v) => v <= 0 ? '—' : Formatters.inr(v);
