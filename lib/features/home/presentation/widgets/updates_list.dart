import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/net_image.dart';
import '../../../../core/widgets/chevron_button.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../data/models.dart';

/// Latest updates — photo thumbnail, gold icon + title, short body, time.
class UpdatesList extends StatelessWidget {
  const UpdatesList({super.key, required this.updates, required this.onTap});

  final List<HouseUpdate> updates;
  final ValueChanged<HouseUpdate> onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Column(
        children: [
          for (var i = 0; i < updates.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            _UpdateCard(update: updates[i], onTap: () => onTap(updates[i])),
          ],
        ],
      ),
    );
  }
}

class _UpdateCard extends StatelessWidget {
  const _UpdateCard({required this.update, required this.onTap});

  final HouseUpdate update;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel:
          '${update.title}. ${update.body} ${Formatters.ago(update.at)}',
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: HomeCard.decoration(),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 80,
                height: 68,
                child: update.imageUrl == null
                    ? ColoredBox(
                        color: AppColors.cream,
                        child: Icon(update.icon, color: AppColors.goldDeep))
                    : NetImage(update.imageUrl!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(update.icon, size: 16, color: AppColors.goldDeep),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(update.title,
                            style: text.titleSmall?.copyWith(fontSize: 14.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(update.body,
                      style: text.bodySmall?.copyWith(
                          color: AppColors.charcoal, height: 1.3, fontSize: 12.5),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(Formatters.ago(update.at),
                      style: text.bodySmall?.copyWith(fontSize: 11.5)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const ChevronButton(),
          ],
        ),
      ),
    );
  }
}
