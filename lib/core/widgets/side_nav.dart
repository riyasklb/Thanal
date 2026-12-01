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
class SideNav extends StatefulWidget {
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
  State<SideNav> createState() => _SideNavState();
}

class _SideNavState extends State<SideNav> {
  final _scroll = ScrollController();

  /// More items hidden above / below the visible part of the menu.
  bool _up = false;
  bool _down = false;

  /// A hidden item below has a red count (so the "More" hint gets a dot).
  bool _badgeBelow = false;

  List<SideNavItem> get items => widget.items;
  int get selectedIndex => widget.selectedIndex;
  ValueChanged<int> get onSelected => widget.onSelected;
  int get _mainSelected => widget._mainSelected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _measure(_scroll.position);
      _reveal(animate: false);
    });
  }

  @override
  void didUpdateWidget(SideNav old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex != widget.selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _measure(ScrollMetrics m) {
    final up = m.pixels > 4;
    final down = m.pixels < m.maxScrollExtent - 4;
    // Items whose middle is below the visible part.
    final bottomEdge = m.pixels + m.viewportDimension;
    var badge = false;
    for (var i = 0; i < items.length - 1; i++) {
      final mid = i * SideNav._step + SideNav._itemHeight / 2;
      if (mid > bottomEdge && items[i].badge > 0) badge = true;
    }
    if (up != _up || down != _down || badge != _badgeBelow) {
      setState(() {
        _up = up;
        _down = down;
        _badgeBelow = badge;
      });
    }
  }

  /// Keeps the open section in view (e.g. Team opened from Home).
  void _reveal({bool animate = true}) {
    final i = selectedIndex;
    if (!mounted || !_scroll.hasClients || i < 0 || i >= items.length - 1) return;
    final p = _scroll.position;
    final top = i * SideNav._step;
    final bottom = top + SideNav._itemHeight;
    double? to;
    if (top < p.pixels) {
      to = top - 8;
    } else if (bottom > p.pixels + p.viewportDimension) {
      to = bottom - p.viewportDimension + 16;
    }
    if (to == null) return;
    to = to.clamp(0.0, p.maxScrollExtent);
    animate
        ? _scroll.animateTo(to,
            duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic)
        : _scroll.jumpTo(to);
  }

  /// "More" / "back up": most of a screenful at a time.
  void _page(bool down) {
    if (!_scroll.hasClients) return;
    HapticFeedback.selectionClick();
    final p = _scroll.position;
    final by = p.viewportDimension * 0.75;
    _scroll.animateTo((p.pixels + (down ? by : -by)).clamp(0.0, p.maxScrollExtent),
        duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    if (selectedIndex >= 0 && selectedIndex < items.length - 1) {
      SideNav._lastMain = selectedIndex;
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
      width: SideNav.width + pad.left,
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
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) {
                _measure(n.metrics);
                return false;
              },
              child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                _measure(n.metrics);
                return false;
              },
              child: Stack(
              children: [
              // Items fade out at an edge only where more are hidden.
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _up ? Colors.transparent : Colors.white,
                    Colors.white,
                    Colors.white,
                    _down ? Colors.transparent : Colors.white,
                  ],
                  stops: const [0, 0.09, 0.82, 1],
                ).createShader(r),
                child: RawScrollbar(
                  controller: _scroll,
                  thumbVisibility: _up || _down,
                  thickness: 3,
                  radius: const Radius.circular(3),
                  thumbColor: AppColors.gold.withValues(alpha: 0.6),
                  padding: const EdgeInsets.fromLTRB(0, 6, 2, 6),
                  child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Stack(
                children: [
                  // The gold highlight glides to the open section.
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    top: _mainSelected * SideNav._step,
                    left: 0,
                    right: 0,
                    height: SideNav._itemHeight,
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
                          padding: const EdgeInsets.only(bottom: SideNav._gap),
                          child: item(i),
                        ),
                    ],
                  ),
                ],
              ),
            ),
                ),
              ),
              if (_up)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _ScrollHint(down: false, onTap: () => _page(false)),
                  ),
                ),
              if (_down)
                Positioned(
                  bottom: 6,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _ScrollHint(
                        down: true, dot: _badgeBelow, onTap: () => _page(true)),
                  ),
                ),
              ],
            ),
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

/// "More ⌄" at the bottom of the menu (and ⌃ at the top) when items are
/// out of sight — bobs gently so it's noticed; tap to scroll.
class _ScrollHint extends StatefulWidget {
  const _ScrollHint({required this.down, required this.onTap, this.dot = false});

  final bool down;
  final VoidCallback onTap;

  /// A hidden item below has something waiting.
  final bool dot;

  @override
  State<_ScrollHint> createState() => _ScrollHintState();
}

class _ScrollHintState extends State<_ScrollHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final down = widget.down;
    final pill = Container(
      padding: EdgeInsets.fromLTRB(down ? 12 : 8, 5, down ? 8 : 8, 5),
      decoration: BoxDecoration(
        color: const Color(0xF0123028),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (down)
            Text('More',
                style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
          Icon(down ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_up_rounded,
              size: 20, color: AppColors.sun),
          if (widget.dot) ...[
            const SizedBox(width: 2),
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                  color: Color(0xFFD64545), shape: BoxShape.circle),
            ),
          ],
        ],
      ),
    );
    return Semantics(
      button: true,
      label: down
          ? (widget.dot ? 'More menu items below, one has something new' : 'More menu items below')
          : 'Menu items above',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: still
              ? pill
              : AnimatedBuilder(
                  animation: _bob,
                  builder: (_, child) => Transform.translate(
                    offset: Offset(0, Curves.easeInOut.transform(_bob.value) * (down ? 3 : -3)),
                    child: child,
                  ),
                  child: pill,
                ),
        ),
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
