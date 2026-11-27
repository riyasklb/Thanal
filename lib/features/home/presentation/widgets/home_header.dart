import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/monogram_avatar.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../shared/home_switcher.dart';
import 'brand_mark.dart';

/// A. Header — mark, greeting + organisation, bell, avatar; then the
/// care-home scope switcher that filters the whole Today screen.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.userName,
    required this.organization,
    required this.organizationLine,
    required this.unreadCount,
    this.onNotifications,
    this.onProfile,
  });

  final String userName;
  final String organization;
  final String organizationLine;
  final int unreadCount;
  final VoidCallback? onNotifications;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.xs, AppSpacing.gutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BrandMark(size: 42),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      organization,
                      style: text.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      organizationLine,
                      style: text.bodySmall?.copyWith(fontSize: 11.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              _NotificationButton(count: unreadCount, onTap: onNotifications),
              const SizedBox(width: AppSpacing.xs),
              Pressable(
                onTap: onProfile,
                semanticLabel: 'Profile, $userName',
                child: SizedBox.square(
                  dimension: AppSpacing.minTouch + 2,
                  child: Center(
                    child: MonogramAvatar(
                      name: userName,
                      size: 38,
                      ring: true,
                      background: AppColors.cream,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('${Formatters.greeting()}, $userName',
              style: text.bodyLarge),
          const SizedBox(height: AppSpacing.sm),
          const HomeSwitcherChip(),
        ],
      ),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton({required this.count, this.onTap});

  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel:
          count > 0 ? 'Notifications, $count unread' : 'Notifications',
      child: Container(
        width: AppSpacing.minTouch,
        height: AppSpacing.minTouch,
        decoration: const BoxDecoration(
          color: AppColors.cream,
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(Icons.notifications_none_rounded,
                size: 23, color: AppColors.charcoal),
            if (count > 0)
              Positioned(
                top: 10,
                right: 11,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.attention,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.cream, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
