import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/throttled_network_image.dart';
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
    final url = donor.photoUrl;
    if (url != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          image: DecorationImage(image: ThrottledNetworkImage(url), fit: BoxFit.cover),
        ),
      );
    }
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

/// How long and how much someone has been with us — a warm label, not a
/// ranking shown to them.
(String, IconData)? supporterLevel(Donor d, DonorStats s, DateTime now) {
  final years = now.difference(d.since).inDays ~/ 365;
  final times = s.visits + s.sent;
  if (times >= 12 || s.totalGiven >= 100000) {
    return ('Pillar of Gandhibhavan', Icons.workspace_premium_rounded);
  }
  if (years >= 3 && times >= 3) return ('Long-time friend · $years yrs', Icons.favorite_rounded);
  if (times >= 5) return ('Regular visitor', Icons.repeat_rounded);
  if (times >= 1) return ('Friend of the home', Icons.handshake_outlined);
  return ('New friend', Icons.waving_hand_outlined);
}

/// "today", "tomorrow", "in 5 days".
String whenLabel(int days) =>
    days == 0 ? 'today' : days == 1 ? 'tomorrow' : 'in $days days';

/// A warm WhatsApp message for an occasion.
String wishText(Donor d, Occasion o) {
  final name = d.kind == DonorKind.organisation
      ? (d.name.isNotEmpty ? d.name : d.organisation)
      : d.name.split(' ').first;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final days = DateTime(o.date.year, o.date.month, o.date.day).difference(today).inDays;
  final when = days == 0
      ? 'today'
      : 'on ${o.date.day} ${Formatters.monthsShort[o.date.month - 1].toLowerCase()}';
  return switch (o.kind) {
    'birthday' =>
      'Dear $name, warm birthday wishes from all of us at Gandhibhavan! 🎂 Our residents remember you with love. May God bless you with health and happiness.',
    'anniversary' =>
      'Dear $name, happy wedding anniversary from all of us at Gandhibhavan! 💐 Wishing you both many happy years together.',
    'family' =>
      'Dear $name, warm wishes on ${o.title} $when from everyone at Gandhibhavan! 🎂',
    _ =>
      'Dear $name, $when we remember with you: ${o.title}. Our residents and staff keep you in our prayers. — Gandhibhavan',
  };
}
