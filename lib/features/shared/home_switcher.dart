import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/pressable.dart';
import '../../data/care_repository.dart';
import '../../state/app_scope.dart';

/// Pill showing the current care-home scope; opens [showHomePicker].
class HomeSwitcherChip extends StatelessWidget {
  const HomeSwitcherChip({super.key, this.dense = false});

  final bool dense;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final label = state.homeId == null
        ? 'All homes · ${CareRepository.homes.length}'
        : CareRepository.homeById(state.homeId!).shortName;

    return Pressable(
      onTap: () => showHomePicker(context),
      semanticLabel: 'Care home: $label. Change',
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_on_outlined,
                size: 18, color: AppColors.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: text.labelLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down_rounded,
                size: 20, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

Future<void> showHomePicker(BuildContext context) {
  final state = AppScope.read(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: AppColors.ivory,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (context) {
      final text = Theme.of(context).textTheme;
      final total =
          CareRepository.homes.fold<int>(0, (s, h) => s + h.residents);
      Widget tile({
        required String? id,
        required String title,
        required String subtitle,
        required IconData icon,
        required Color tint,
        required Color accent,
      }) {
        final selected = state.homeId == id;
        return Pressable(
          onTap: () {
            state.selectHome(id);
            Navigator.pop(context);
          },
          semanticLabel: '$title, $subtitle${selected ? ', selected' : ''}',
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter, vertical: 10),
            child: Row(
              children: [
                IconBadge(
                    icon: icon, background: tint, foreground: accent, size: 42),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text(subtitle, style: text.bodySmall),
                    ],
                  ),
                ),
                AnimatedOpacity(
                  opacity: selected ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.check_circle_rounded,
                      color: AppColors.primary),
                ),
              ],
            ),
          ),
        );
      }

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.sm),
              child: Text('Choose a care home', style: text.titleLarge),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  tile(
                    id: null,
                    title: 'All homes',
                    subtitle: '$total residents · whole campus',
                    icon: Icons.apartment_rounded,
                    tint: AppColors.cream,
                    accent: AppColors.forest,
                  ),
                  const Divider(indent: 74),
                  for (final h in CareRepository.homes)
                    tile(
                      id: h.id,
                      title: h.name,
                      subtitle:
                          '${h.residents} residents · ${h.careType.label}',
                      icon: h.careType.icon,
                      tint: h.careType.tint,
                      accent: h.careType.accent,
                    ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
