import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../layout/breakpoints.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'side_nav.dart' show NavBadge;

class NavDestination {
  const NavDestination({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.badge = 0,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;

  /// Red count on the icon (0 = none).
  final int badge;
}

/// Light floating navigation capsule with a raised forest donate button
/// in the middle. Respects the bottom safe area; targets ≥ 56 pt.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.onCenterTap,
    this.centerLabel = 'Quick actions',
    this.centerIcon = Icons.volunteer_activism_outlined,
  });

  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onCenterTap;
  final String centerLabel;
  final IconData centerIcon;

  static const height = 64.0;
  static const _centerSize = 58.0;

  /// Vertical space the bar occupies, for content bottom padding.
  static double occupiedHeight(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Tablets use the left menu: no bar to clear.
    if (Breakpoints.useSidebar(context)) return bottom + AppSpacing.lg;
    return height + _bottomGap(bottom) + AppSpacing.md;
  }

  static double _bottomGap(double safeBottom) =>
      safeBottom > 0 ? safeBottom : AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final half = destinations.length ~/ 2;
    Widget item(int i) => Expanded(
          child: _NavItem(
            destination: destinations[i],
            selected: i == selectedIndex,
            onTap: () {
              if (i != selectedIndex) HapticFeedback.selectionClick();
              onSelected(i);
            },
          ),
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(
          AppSpacing.sm, 0, AppSpacing.sm, _bottomGap(safeBottom)),
      child: SizedBox(
        height: height + 14,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Container(
              height: height,
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.surface, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.forest.withValues(alpha: 0.14),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < half; i++) item(i),
                  if (onCenterTap != null)
                    const SizedBox(width: _centerSize + 16),
                  for (var i = half; i < destinations.length; i++) item(i),
                ],
              ),
            ),
            if (onCenterTap != null)
              Positioned(
                top: 0,
                child: _CenterButton(
                    label: centerLabel, icon: centerIcon, onTap: onCenterTap!),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const duration = Duration(milliseconds: 240);
    final color = selected ? AppColors.forest : AppColors.charcoal.withValues(alpha: 0.78);
    return Semantics(
      selected: selected,
      button: true,
      label: '${destination.label} tab',
      excludeSemantics: true,
      child: InkResponse(
        key: ValueKey('tab-${destination.label}'),
        onTap: onTap,
        radius: 34,
        highlightColor: Colors.transparent,
        splashColor: AppColors.forest.withValues(alpha: 0.08),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: duration,
              child: NavBadge(
                key: ValueKey(selected),
                count: destination.badge,
                child: Icon(
                  selected ? destination.activeIcon : destination.icon,
                  size: 24,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: duration,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
              child: Text(destination.label,
                  maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              width: selected ? 28 : 0,
              height: 2.5,
              decoration: BoxDecoration(
                color: AppColors.forest,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterButton extends StatelessWidget {
  const _CenterButton(
      {required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('tab-center'),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.card,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: AppColors.forest,
          shape: const CircleBorder(
            side: BorderSide(color: AppColors.gold, width: 1.2),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.mediumImpact();
              onTap();
            },
            child: SizedBox.square(
              dimension: FloatingNavBar._centerSize - 8,
              child: Icon(icon, size: 26, color: AppColors.gold),
            ),
          ),
        ),
      ),
    );
  }
}
