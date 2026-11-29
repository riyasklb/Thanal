import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/monogram_avatar.dart';
import '../../../../core/widgets/pressable.dart';
import 'brand_mark.dart';

/// Logo + house name + place, bell with unread dot, profile photo.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.userName,
    required this.houseName,
    required this.place,
    required this.unreadCount,
    this.photo,
    this.photoAlignment = Alignment.center,
    this.onNotifications,
    this.onSearch,
    this.onProfile,
  });

  final String userName;
  final String houseName;
  final String place;
  final int unreadCount;
  final ImageProvider? photo;
  final Alignment photoAlignment;
  final VoidCallback? onNotifications;

  /// Find anyone — hidden when null.
  final VoidCallback? onSearch;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.xs, AppSpacing.md, 0),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: AppColors.forest.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const BrandMark(size: 44, shadow: false),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  houseName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.serif(22, height: 1.15),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.location_on_rounded,
                        size: 14, color: AppColors.charcoal),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(place,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                              color: AppColors.charcoal, fontSize: 13)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onSearch != null)
            Pressable(
              key: const ValueKey('home-search'),
              onTap: onSearch,
              semanticLabel: 'Find anyone',
              child: const SizedBox.square(
                dimension: 44,
                child: Icon(Icons.search_rounded,
                    size: 26, color: AppColors.charcoal),
              ),
            ),
          Pressable(
            onTap: onNotifications,
            semanticLabel: unreadCount > 0
                ? 'Notifications, $unreadCount need attention'
                : 'Notifications',
            child: SizedBox.square(
              dimension: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.notifications_none_rounded,
                      size: 26, color: AppColors.charcoal),
                  if (unreadCount > 0)
                    Positioned(
                      top: 9,
                      right: 10,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD93B30),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.ivory, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Pressable(
            onTap: onProfile,
            semanticLabel: 'Profile and menu, $userName',
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.ivory,
                border: Border.all(color: AppColors.gold, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.forest.withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: MonogramAvatar(
                name: userName,
                size: 42,
                image: photo,
                imageAlignment: photoAlignment,
                background: AppColors.cream,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
