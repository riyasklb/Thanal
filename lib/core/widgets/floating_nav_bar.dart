import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class NavDestination {
  const NavDestination({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Floating forest-green navigation capsule.
///
/// Respects the bottom safe area (home indicator / gesture bar) and keeps
/// each target ≥ 56×56. The active tab gets a soft ivory halo, a gold icon
/// and full-opacity label — premium but quiet.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.onCenterTap,
    this.centerLabel = 'Quick capture',
  });

  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// When set, a raised gold "+" sits in the middle of the capsule.
  final VoidCallback? onCenterTap;
  final String centerLabel;

  static const height = 68.0;

  /// Total vertical space the bar occupies, for content bottom padding.
  static double occupiedHeight(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return height + _bottomGap(bottom) + AppSpacing.md;
  }

  static double _bottomGap(double safeBottom) =>
      safeBottom > 0 ? safeBottom : AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        _bottomGap(safeBottom),
      ),
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.forest,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.22),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < destinations.length; i++) ...[
              if (onCenterTap != null && i == destinations.length ~/ 2)
                _CenterButton(label: centerLabel, onTap: onCenterTap!),
              Expanded(
                child: _NavItem(
                  destination: destinations[i],
                  selected: i == selectedIndex,
                  onTap: () {
                    if (i != selectedIndex) HapticFeedback.selectionClick();
                    onSelected(i);
                  },
                ),
              ),
            ],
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
    const duration = Duration(milliseconds: 260);
    final fg = selected ? AppColors.ivory : AppColors.ivory.withValues(alpha: 0.58);
    return Semantics(
      selected: selected,
      button: true,
      label: '${destination.label} tab',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        highlightColor: Colors.transparent,
        splashColor: AppColors.gold.withValues(alpha: 0.18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              width: selected ? 48 : 36,
              height: 30,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.ivory.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: AnimatedSwitcher(
                duration: duration,
                child: Icon(
                  selected ? destination.activeIcon : destination.icon,
                  key: ValueKey(selected),
                  size: 22,
                  color: selected ? AppColors.gold : fg,
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: duration,
              style: GoogleFonts.inter(
                fontSize: 11,
                height: 1.1,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
              child: Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterButton extends StatelessWidget {
  const _CenterButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Material(
          color: AppColors.gold,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.mediumImpact();
              onTap();
            },
            child: const SizedBox.square(
              dimension: 52,
              child: Icon(Icons.add_rounded, size: 28, color: AppColors.forest),
            ),
          ),
        ),
      ),
    );
  }
}
