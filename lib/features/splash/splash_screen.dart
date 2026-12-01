import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// The opening screen. It picks up exactly where the phone's own launch
/// screen leaves off — the same green and the same emblem in the same spot
/// — so the hand-over is invisible. Then a gold ring draws itself, soft
/// rings of "shade" (thanal) spread out, and the name rises in.
///
/// [onIntroDone] fires once the intro has played, so the app can wait for
/// it before moving on (and never cuts it off half-way).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onIntroDone});

  final VoidCallback? onIntroDone;

  /// Same size as the native launch image (150 pt / dp).
  static const emblemSize = 150.0;
  static const emblemAsset = 'assets/images/splash_emblem.png';

  /// How long the intro plays before the app may move on.
  static const introLength = Duration(milliseconds: 1900);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final _intro =
      AnimationController(vsync: this, duration: SplashScreen.introLength);
  late final _ripples = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      // Reduce motion: show the finished picture, no movement.
      _intro.value = 1;
      Future.delayed(const Duration(milliseconds: 600), _done);
    } else {
      _intro.forward().whenComplete(_done);
      Future.delayed(const Duration(milliseconds: 450), () {
        if (mounted) _ripples.repeat();
      });
    }
  }

  void _done() {
    if (mounted) widget.onIntroDone?.call();
  }

  @override
  void dispose() {
    _intro.dispose();
    _ripples.dispose();
    super.dispose();
  }

  /// Progress of [t] through the slice [a]–[b] of the intro, eased.
  static double _span(double t, double a, double b,
          [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final version = AppInfo.label;
    const e = SplashScreen.emblemSize;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      // Material gives the text its proper style — without it Flutter
      // draws its yellow "missing Material" underline.
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
        label: 'Thanal is opening',
        child: ColoredBox(
          color: AppColors.forest,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            // Room for the words below: a little more on tall screens.
            final lift = math.min(64.0, h * 0.08);

            return AnimatedBuilder(
              animation: Listenable.merge([_intro, _ripples]),
              builder: (context, _) {
                final t = _intro.value;
                final glow = _span(t, 0.0, 0.55, Curves.easeOut);
                final ring = _span(t, 0.08, 0.5, Curves.easeInOutCubic);
                final breathe =
                    math.sin(_span(t, 0.05, 0.4, Curves.linear) * math.pi);
                final rise = _span(t, 0.38, 0.68) * lift;
                final title = _span(t, 0.5, 0.8);
                final tagline = _span(t, 0.62, 0.92);
                final footer = _span(t, 0.7, 1.0);
                final cx = w / 2, cy = h / 2 - rise;

                return Stack(
                  children: [
                    // A soft light behind the emblem, like sun through leaves.
                    Positioned.fill(
                      child: Opacity(
                        opacity: glow,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: Alignment(0, (cy - h / 2) / (h / 2)),
                              radius: 0.9,
                              colors: const [
                                AppColors.primary,
                                AppColors.forest,
                                Color(0xFF16302A),
                              ],
                              stops: const [0, 0.55, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Rings of shade spreading out, and the gold ring.
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RingsPainter(
                          center: Offset(cx, cy),
                          radius: e / 2,
                          ripple: _ripples.value,
                          rippleOpacity: _span(t, 0.2, 0.6),
                          ring: ring,
                        ),
                      ),
                    ),
                    // The emblem — starts exactly where the launch screen had it.
                    Positioned(
                      left: cx - e / 2,
                      top: cy - e / 2,
                      width: e,
                      height: e,
                      child: Transform.scale(
                        scale: 1 + 0.035 * breathe,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black
                                    .withValues(alpha: 0.28 * glow),
                                blurRadius: 30,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            SplashScreen.emblemAsset,
                            width: e,
                            height: e,
                            filterQuality: FilterQuality.medium,
                            gaplessPlayback: true,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                    // The name and what it means.
                    Positioned(
                      left: 24,
                      right: 24,
                      top: cy + e / 2 + 34,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Reveal(
                            value: title,
                            child: Text(
                              'Thanal',
                              textAlign: TextAlign.center,
                              style: AppTypography.serif(46,
                                  color: Colors.white,
                                  height: 1,
                                  letterSpacing: 6 - 5 * title),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _Reveal(
                            value: tagline,
                            child: Column(
                              children: [
                                _GoldRule(width: 64 * tagline),
                                const SizedBox(height: 12),
                                Text(
                                  'തണൽ  ·  A shade for every life',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.serif(17,
                                          color: Colors.white
                                              .withValues(alpha: 0.86),
                                          weight: FontWeight.w500,
                                          style: FontStyle.italic,
                                          height: 1.3,
                                          letterSpacing: 0.2)
                                      .copyWith(fontFamilyFallback: const [
                                    'Malayalam Sangam MN',
                                    'Noto Sans Malayalam',
                                    ...AppTypography.emojiFallback,
                                  ]),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Who it belongs to, and the version.
                    Positioned(
                      left: 24,
                      right: 24,
                      bottom: pad.bottom + 28,
                      child: Opacity(
                        opacity: footer,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _LoadingLine(animation: _ripples, show: t >= 1),
                            const SizedBox(height: 18),
                            Text(
                              'GANDHIBHAVAN INTERNATIONAL TRUST',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                      color: AppColors.sun,
                                      letterSpacing: 1.8,
                                      fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              version.isEmpty
                                  ? 'Pathanapuram, Kollam'
                                  : 'Pathanapuram, Kollam  ·  $version',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                      color: Colors.white
                                          .withValues(alpha: 0.6)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          }),
        ),
      ),
      ),
    );
  }
}

/// Fades in while rising a few pixels.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.value, required this.child});

  final double value;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - value)),
          child: child,
        ),
      );
}

class _GoldRule extends StatelessWidget {
  const _GoldRule({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 2,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(1),
          gradient: const LinearGradient(colors: [
            Color(0x00C98A3D),
            AppColors.gold,
            Color(0x00C98A3D),
          ]),
        ),
      );
}

/// A thin gold shimmer, shown only if the app is still getting ready after
/// the intro (slow network) — so nobody wonders whether it froze.
class _LoadingLine extends StatelessWidget {
  const _LoadingLine({required this.animation, required this.show});

  final Animation<double> animation;
  final bool show;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        opacity: show ? 1 : 0,
        duration: const Duration(milliseconds: 400),
        child: SizedBox(
          width: 120,
          height: 2,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(1),
            child: CustomPaint(
              painter: _ShimmerPainter(animation.value),
            ),
          ),
        ),
      );
}

class _ShimmerPainter extends CustomPainter {
  _ShimmerPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: 0.12));
    final x = -size.width * 0.4 + t * size.width * 1.4;
    final rect = Rect.fromLTWH(x, 0, size.width * 0.4, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(colors: [
          Color(0x00F5D97A),
          AppColors.sun,
          Color(0x00F5D97A),
        ]).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ShimmerPainter old) => old.t != t;
}

class _RingsPainter extends CustomPainter {
  _RingsPainter({
    required this.center,
    required this.radius,
    required this.ripple,
    required this.rippleOpacity,
    required this.ring,
  });

  final Offset center;
  final double radius;

  /// 0–1, repeating.
  final double ripple;
  final double rippleOpacity;

  /// 0–1: how much of the gold ring is drawn.
  final double ring;

  @override
  void paint(Canvas canvas, Size size) {
    // Three soft rings, a third of a cycle apart, spreading and fading.
    if (rippleOpacity > 0) {
      final reach = radius * 2.6;
      for (var i = 0; i < 3; i++) {
        final p = (ripple + i / 3) % 1.0;
        final r = radius + 14 + reach * Curves.easeOut.transform(p);
        final a = (1 - p) * (1 - p) * 0.22 * rippleOpacity;
        canvas.drawCircle(
          center,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = AppColors.goldLight.withValues(alpha: a),
        );
      }
    }
    // The gold ring drawing itself around the emblem, then settling.
    if (ring > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius + 12);
      final settled = ring >= 1;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * ring,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.6
          ..color = AppColors.gold.withValues(alpha: settled ? 0.55 : 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) =>
      old.ripple != ripple ||
      old.ring != ring ||
      old.center != center ||
      old.rippleOpacity != rippleOpacity;
}
