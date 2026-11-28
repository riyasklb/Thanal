import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/pressable.dart';

/// Back button + serif title + subtitle, for pushed pages.
/// Route settings for a screen opened from the tablet side menu: it is a
/// section of the app, so its header shows no back arrow.
const menuRoute = RouteSettings(name: 'menu-section');

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showBack = true,
  });

  /// False when the page is a bottom-nav tab.
  final bool showBack;

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // No back arrow when the page is the first thing in its panel (tablet).
    final route = ModalRoute.of(context);
    final showBack = this.showBack &&
        (route?.canPop ?? true) &&
        route?.settings.name != menuRoute.name;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 8, AppSpacing.md, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showBack) ...[
          Pressable(
            onTap: () => Navigator.of(context).maybePop(),
            semanticLabel: 'Back',
            child: Container(
              width: AppSpacing.minTouch,
              height: AppSpacing.minTouch,
              decoration: const BoxDecoration(
                  color: AppColors.cream, shape: BoxShape.circle),
              child: const Icon(Icons.arrow_back_ios_new_rounded,
                  size: 18, color: AppColors.charcoal),
            ),
          ),
          const SizedBox(width: 12),
          ] else
            const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: AppTypography.serif(28, height: 1.15)),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontSize: 13)),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
