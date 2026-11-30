import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/home/presentation/widgets/brand_mark.dart';
import '../theme/app_colors.dart';

class SideNavItem {
  const SideNavItem({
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

/// Small red count on a menu icon (requests waiting, …).
class NavBadge extends StatelessWidget {
  const NavBadge({super.key, required this.count, required this.child});
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: -9,
          top: -5,
          child: Container(
            constraints: const BoxConstraints(minWidth: 18),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFD64545),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: Text(count > 9 ? '9+' : '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    height: 1.3,
                    fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }
}


/// Tablet menu: a narrow forest bar down the whole left side — emblem on
/// top, icon-over-label sections, the last item (Profile) pinned at the
/// bottom. The open section is a gold pill.
class SideNav extends StatelessWidget {
  const SideNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  /// The last item is pinned to the bottom.
  final List<SideNavItem> items;

  /// -1 when the open page isn't one of the items.
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const width = 116.0;

  /// The menu's colour, so pages can blend into it.
  static const color = Color(0xFF173A30);

  /// Painted behind the menu and the page sheet by the shell.
  static const background = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1B4436), color, Color(0xFF12302A)],
    stops: [0.0, 0.5, 1.0],
  );

  static const _itemHeight = 78.0;
  static const _gap = 8.0;
  static const _step = _itemHeight + _gap;

  /// Where the gliding highlight sits (stays put while Profile is open).
  int get _mainSelected =>
      selectedIndex >= 0 && selectedIndex < items.length - 1
          ? selectedIndex
          : _lastMain;

  static int _lastMain = 0;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    if (selectedIndex >= 0 && selectedIndex < items.length - 1) {
      _lastMain = selectedIndex;
    }

    Widget item(int i) => _Item(
          item: items[i],
          selected: i == selectedIndex,
          onTap: () {
            if (i != selectedIndex) HapticFeedback.selectionClick();
            onSelected(i);
          },
        );

    return Container(
      width: width + pad.left,
      padding: EdgeInsets.only(left: pad.left),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: SideNavWaves())),
          ),
          Column(
        children: [
          SizedBox(height: pad.top + 22),
          // Emblem
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.75), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.gold.withValues(alpha: 0.25),
                  blurRadius: 18,
                ),
              ],
            ),
            child: const BrandMark(size: 56, shadow: false),
          ),
          const SizedBox(height: 28),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Stack(
                children: [
                  // The gold highlight glides to the open section.
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    top: _mainSelected * _step,
                    left: 0,
                    right: 0,
                    height: _itemHeight,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _mainSelected == selectedIndex ? 1 : 0,
                      child: const GoldPill(),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < items.length - 1; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: _gap),
                          child: item(i),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (items.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, pad.bottom + 20),
              // Full menu width, so the gold pill matches the items above.
              child: Stack(
                fit: StackFit.passthrough,
                children: [
                  Positioned.fill(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 220),
                      opacity: selectedIndex == items.length - 1 ? 1 : 0,
                      child: const GoldPill(),
                    ),
                  ),
                  item(items.length - 1),
                ],
              ),
            ),
            ),
        ],
      ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final SideNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : Colors.white.withValues(alpha: 0.88);

    return Semantics(
      button: true,
      selected: selected,
      label: item.badge > 0 ? '${item.label}, ${item.badge} new' : item.label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('side-${item.label}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          splashColor: Colors.white.withValues(alpha: 0.08),
          highlightColor: Colors.white.withValues(alpha: 0.04),
          child: SizedBox(
            height: SideNav._itemHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                NavBadge(
                  count: item.badge,
                  child: Icon(selected ? item.activeIcon : item.icon,
                      size: 28, color: color),
                ),
                const SizedBox(height: 6),
                Text(item.label,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The open section's gold highlight.
class GoldPill extends StatelessWidget {
  const GoldPill({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE0AE5E), Color(0xFFA9661F)],
        ),
        border: Border.all(
            color: const Color(0xFFF5D97A).withValues(alpha: 0.45), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: AppColors.gold.withValues(alpha: 0.25),
            blurRadius: 22,
          ),
        ],
      ),
    );
  }
}

/// Faint gold waves in the menu, for a little richness.
class SideNavWaves extends CustomPainter {
  const SideNavWaves();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < 3; i++) {
      final y = h * (0.70 + i * 0.06);
      paint.color = AppColors.gold.withValues(alpha: 0.16 - i * 0.04);
      final path = Path()
        ..moveTo(-10, y)
        ..cubicTo(w * 0.35, y - 60, w * 0.65, y + 50, w + 10, y - 20);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(SideNavWaves oldDelegate) => false;
}
