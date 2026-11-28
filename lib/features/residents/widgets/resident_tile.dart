import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/resident_avatar.dart';
import '../../../data/models.dart';
import 'profile_parts.dart';

/// Resident row: portrait, name, age · room, and up to two meaningful
/// badges (most urgent alert, visiting now, birthday, away).
class ResidentTile extends StatelessWidget {
  const ResidentTile({
    super.key,
    required this.resident,
    this.topAlert,
    this.onTap,
    this.showHealth = true,
  });

  /// False for roles without health access (hides the allergy mark).
  final bool showHealth;

  final Resident resident;
  final AiAlert? topAlert;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    final bday = r.daysToBirthday(DateTime.now());
    final badges = <Widget>[
      if (r.status != ResidentStatus.present)
        Tag(label: r.status.label, color: r.status.color, background: r.status.background),
      if (topAlert != null && topAlert!.kind != AlertKind.birthday)
        Tag(
          label: topAlert!.title,
          icon: Icons.auto_awesome_rounded,
          color: topAlert!.severity.color,
          background: topAlert!.severity.background,
        ),
      if (r.activeVisit != null)
        const Tag(
            label: 'Visitor here',
            icon: Icons.people_alt_outlined,
            color: AppColors.forest,
            background: AppColors.sage),
      if (bday <= 7)
        Tag(
            label: bday == 0 ? 'Birthday today' : 'Birthday in $bday d',
            icon: Icons.cake_outlined,
            color: AppColors.goldDeep,
            background: AppColors.sand),
    ].take(2).toList();

    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel:
          '${r.displayName}, ${r.age} years, ${r.room}${topAlert == null ? '' : ', alert: ${topAlert!.title}'}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            ResidentAvatar(
                resident: r, size: 52, showStatus: true, heroTag: 'avatar-${r.id}'),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(r.displayName,
                            style: text.titleSmall?.copyWith(fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                      if (showHealth && r.allergies.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        const Icon(Icons.warning_amber_rounded,
                            size: 15, color: AppColors.attention),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('${r.age} yrs · ${r.room}',
                      style: text.bodySmall?.copyWith(fontSize: 12.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  if (badges.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: badges),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
