import 'dart:async';

import 'package:flutter/material.dart';

import '../network/network_status.dart';
import '../theme/app_colors.dart';

/// A small pill at the top of every screen while the internet is gone:
/// what still works, what doesn't, and a "Try again" button. When the
/// connection comes back it turns green for a moment ("Back online") —
/// and the app refreshes everything behind it.
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key, required this.child});

  final Widget child;

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

enum _Show { nothing, offline, back }

class _OfflineBannerState extends State<OfflineBanner> {
  final _net = NetworkStatus.instance;
  _Show _show = _Show.nothing;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _net.addListener(_changed);
    if (!_net.online) _show = _Show.offline;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _net.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (!_net.online) {
      if (_show == _Show.offline) {
        setState(() {}); // "checking" changed
        return;
      }
      // Wait a moment: a blip of a second isn't worth a banner.
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted && !_net.online) setState(() => _show = _Show.offline);
      });
    } else {
      _timer?.cancel();
      if (_show == _Show.offline) {
        setState(() => _show = _Show.back);
        _timer = Timer(const Duration(milliseconds: 2600), () {
          if (mounted) setState(() => _show = _Show.nothing);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Stack(
      children: [
        widget.child,
        Positioned(
          top: top + 8,
          left: 12,
          right: 12,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                          begin: const Offset(0, -0.6), end: Offset.zero)
                      .animate(a),
                  child: child,
                ),
              ),
              child: switch (_show) {
                _Show.nothing => const SizedBox.shrink(key: ValueKey('none')),
                _Show.offline => _Pill(
                    key: const ValueKey('offline'),
                    color: AppColors.charcoal,
                    icon: Icons.wifi_off_rounded,
                    title: 'You’re offline',
                    body: wide
                        ? 'Showing what was last loaded. Changes won’t save until the internet is back.'
                        : 'Changes won’t save until you’re back.',
                    action: _net.checking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : TextButton(
                            onPressed: _net.check,
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.sun,
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            child: const Text('Try again'),
                          ),
                  ),
                _Show.back => const _Pill(
                    key: ValueKey('back'),
                    color: AppColors.success,
                    icon: Icons.wifi_rounded,
                    title: 'Back online',
                    body: 'Everything is up to date.',
                  ),
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: color,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        shape: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, minHeight: 44),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 6, action == null ? 18 : 6, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: Colors.white),
                const SizedBox(width: 10),
                Flexible(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: '$title  ',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(
                          text: body,
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8))),
                    ]),
                    style: text.bodySmall?.copyWith(color: Colors.white),
                  ),
                ),
                if (action != null) ...[const SizedBox(width: 6), action!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
