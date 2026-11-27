import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/monogram_avatar.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models.dart';

class ResidentTile extends StatelessWidget {
  const ResidentTile({super.key, required this.resident, this.onTap});

  final Resident resident;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    final c = r.careType;

    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel:
          '${r.displayName}, ${r.age} years, ${c.singular}, ${r.room}, ${r.status.label}${r.allergies.isNotEmpty ? ', has allergies' : ''}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Hero(
              tag: 'avatar-${r.id}',
              child: MonogramAvatar(
                name: r.fullName,
                size: 48,
                background: c.tint,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          r.displayName,
                          style: text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (r.allergies.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.warning_amber_rounded,
                            size: 15, color: AppColors.attention),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${r.age} yrs · ${r.room}',
                    style: text.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            if (r.status != ResidentStatus.present)
              StatusPill(
                label: r.status.label,
                color: r.status.color,
                background: r.status.background,
                dense: true,
              )
            else
              Tooltip(
                message: r.mobility.label,
                child: Icon(r.mobility.icon, size: 20, color: AppColors.muted),
              ),
          ],
        ),
      ),
    );
  }
}
