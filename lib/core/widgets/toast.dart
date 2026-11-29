import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../layout/breakpoints.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// What kind of message a toast carries — sets its icon and colour.
enum ToastTone {
  /// Saved, added, checked in.
  success(Icons.check_rounded, AppColors.success, AppColors.successSoft),

  /// Something went wrong or couldn't be done.
  error(Icons.priority_high_rounded, AppColors.attention, AppColors.attentionSoft),

  /// Worth noticing, but not a failure ("Draft saved", "Only the Super Admin…").
  warning(Icons.info_outline_rounded, AppColors.warning, AppColors.warningSoft),

  /// Neutral information or something taken away (removed, cancelled).
  info(Icons.notifications_none_rounded, AppColors.info, AppColors.infoSoft),

  /// Something happy (birthday celebration planned).
  celebrate(Icons.celebration_rounded, AppColors.goldDeep, AppColors.sand),

  /// Work in progress ("Opening file…") — shows a spinner, no timer.
  progress(Icons.hourglass_top_rounded, AppColors.forest, AppColors.sage);

  const ToastTone(this.icon, this.color, this.soft);

  final IconData icon;
  final Color color;
  final Color soft;
}

/// Shows a toast at the top of the screen and returns its id (for
/// [hideToast]). No context needed — it works after a sheet or page closes.
///
/// Phones: one full-width card under the status bar (a new one replaces
/// the old). Tablets: compact cards in the top-right corner, stacking up to
/// three. Swipe or tap × to dismiss.
int showToast(
  String message, {
  ToastTone tone = ToastTone.success,
  String? title,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) =>
    Toasts.instance.show(ToastData._(
      id: ++Toasts._seq,
      message: message,
      tone: tone,
      title: title,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration ??
          switch (tone) {
            ToastTone.progress => const Duration(seconds: 30),
            ToastTone.error => const Duration(milliseconds: 5200),
            _ when actionLabel != null => const Duration(seconds: 6),
            _ => const Duration(milliseconds: 3400),
          },
    ));

/// "Coming soon" — a feature that isn't built yet.
void showSoon(BuildContext context, String feature) => showToast(
      'It’s coming in the next release.',
      title: feature,
      tone: ToastTone.info,
    );

void hideToast(int id) => Toasts.instance.dismiss(id);

class ToastData {
  ToastData._({
    required this.id,
    required this.message,
    required this.tone,
    required this.duration,
    this.title,
    this.actionLabel,
    this.onAction,
  });

  final int id;
  final String message;
  final ToastTone tone;
  final String? title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;

  /// Playing its exit animation.
  bool leaving = false;
  Timer? _timer;
}

/// Keeps the toasts on screen. Drawn by [ToastLayer].
class Toasts extends ChangeNotifier {
  Toasts._();

  static final instance = Toasts._();
  static int _seq = 0;

  final items = <ToastData>[];

  /// How many fit at once (tablets stack; phones show one).
  int maxVisible = 1;

  int show(ToastData t) {
    switch (t.tone) {
      case ToastTone.error:
        HapticFeedback.heavyImpact();
      case ToastTone.success || ToastTone.celebrate:
        HapticFeedback.lightImpact();
      default:
        break;
    }
    // Make room: the oldest leaves first.
    final showing = items.where((e) => !e.leaving).toList();
    for (var i = 0; i <= showing.length - maxVisible; i++) {
      _leave(showing[i]);
    }
    items.add(t);
    t._timer = Timer(t.duration, () => dismiss(t.id));
    notifyListeners();
    return t.id;
  }

  void dismiss(int id) {
    final t = items.where((e) => e.id == id).firstOrNull;
    if (t != null) _leave(t);
  }

  void _leave(ToastData t) {
    if (t.leaving) return;
    t._timer?.cancel();
    t.leaving = true;
    notifyListeners();
  }

  /// Called when a toast's exit animation finishes.
  void remove(int id) {
    items.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  /// Hold the timer while a finger is on the toast.
  void pause(int id) =>
      items.where((e) => e.id == id).firstOrNull?._timer?.cancel();

  void resume(int id) {
    final t = items.where((e) => e.id == id).firstOrNull;
    if (t == null || t.leaving) return;
    t._timer?.cancel();
    t._timer = Timer(const Duration(milliseconds: 1800), () => dismiss(id));
  }
}

/// Put once above the whole app (MaterialApp.builder), so toasts float over
/// pages, sheets and dialogs.
class ToastLayer extends StatelessWidget {
  const ToastLayer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: ListenableBuilder(
            listenable: Toasts.instance,
            builder: (context, _) {
              final wide = Breakpoints.useSidebar(context);
              Toasts.instance.maxVisible = wide ? 3 : 1;
              final items = Toasts.instance.items;
              if (items.isEmpty) return const SizedBox.shrink();
              final pad = MediaQuery.paddingOf(context);
              final list = [
                for (final t in items.reversed)
                  _ToastCard(key: ValueKey(t.id), data: t, wide: wide),
              ];
              // ListenableBuilder rebuilds cards on every change, so a card
              // asked to leave starts its exit on the next build.
              return Semantics(
                container: true,
                label: 'Messages',
                child: Material(
                type: MaterialType.transparency,
                child: wide
                    ? Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding:
                              EdgeInsets.fromLTRB(24, pad.top + 18, pad.right + 24, 0),
                          child: SizedBox(
                            width: 420,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: list),
                          ),
                        ),
                      )
                    : Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(12, pad.top + 8, 12, 0),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: list),
                          ),
                        ),
                      ),
              ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({super.key, required this.data, required this.wide});

  final ToastData data;
  final bool wide;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    reverseDuration: const Duration(milliseconds: 240),
  )..forward();
  double _drag = 0;

  ToastData get t => widget.data;

  @override
  void initState() {
    super.initState();
    // Replaced before it was ever drawn (several in the same moment).
    if (t.leaving) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => Toasts.instance.remove(t.id));
    }
  }

  @override
  void didUpdateWidget(covariant _ToastCard old) {
    super.didUpdateWidget(old);
    _leaveIfAsked();
  }

  void _leaveIfAsked() {
    if (t.leaving && _anim.status != AnimationStatus.reverse &&
        _anim.status != AnimationStatus.dismissed) {
      _anim.reverse().whenComplete(() => Toasts.instance.remove(t.id));
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _close() => Toasts.instance.dismiss(t.id);

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(
        parent: _anim,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic);
    final wide = widget.wide;

    final card = wide ? _tabletCard(context) : _phoneCard(context);

    // Phones: swipe up (or sideways) to dismiss. Tablets: swipe right.
    final dragged = GestureDetector(
      onPanDown: (_) => Toasts.instance.pause(t.id),
      onPanCancel: () => Toasts.instance.resume(t.id),
      onPanUpdate: (d) => setState(() => _drag +=
          wide ? d.delta.dx : (d.delta.dy.abs() > d.delta.dx.abs() ? d.delta.dy : d.delta.dx)),
      onPanEnd: (d) {
        final far = wide ? _drag > 70 : _drag.abs() > 50;
        final fling = wide
            ? d.velocity.pixelsPerSecond.dx > 500
            : d.velocity.pixelsPerSecond.dy < -400 ||
                d.velocity.pixelsPerSecond.dx.abs() > 600;
        if (far || fling) {
          _close();
        } else {
          setState(() => _drag = 0);
          Toasts.instance.resume(t.id);
        }
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: _drag == 0 ? 220 : 0),
        transform: Matrix4.translationValues(
            wide ? _drag.clamp(0, 400) : 0,
            wide ? 0 : _drag.clamp(-200, 30),
            0),
        child: card,
      ),
    );

    // Grows/shrinks its slot without clipping (keeps the soft shadow).
    final size = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: size,
      builder: (context, child) => Align(
        alignment: Alignment.topCenter,
        heightFactor: size.value.clamp(0.0, 1.0),
        child: child,
      ),
      child: FadeTransition(
        opacity: CurvedAnimation(parent: _anim, curve: Curves.easeOut),
        child: SlideTransition(
          position: Tween(
            begin: wide ? const Offset(0.35, 0) : const Offset(0, -0.6),
            end: Offset.zero,
          ).animate(curve),
          child: Padding(
            padding: EdgeInsets.only(bottom: wide ? 12 : 8),
            child: Semantics(
              liveRegion: true,
              label: [?t.title, t.message].join('. '),
              child: dragged,
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- Phone

  /// Dark forest pill-card: icon bubble, message, action, countdown line.
  Widget _phoneCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tone = t.tone;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF173A30),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
            child: Row(
              children: [
                _Bubble(tone: tone, size: 38, dark: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (t.title != null)
                        Text(t.title!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                      Text(t.message,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(
                              color: Colors.white.withValues(
                                  alpha: t.title == null ? 0.95 : 0.78),
                              fontWeight: t.title == null
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              height: 1.3)),
                    ],
                  ),
                ),
                if (t.actionLabel != null)
                  TextButton(
                    onPressed: () {
                      t.onAction?.call();
                      _close();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.sun,
                      textStyle: text.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    child: Text(t.actionLabel!),
                  )
                else
                  IconButton(
                    key: ValueKey('toast-close-${t.id}'),
                    // No tooltip: toasts float above the app's Overlay.
                    onPressed: _close,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded,
                        size: 18, color: Colors.white.withValues(alpha: 0.6)),
                  ),
              ],
            ),
          ),
          if (tone != ToastTone.progress)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _Countdown(
                  duration: t.duration,
                  color: _accentOnDark(tone),
                  paused: t.leaving),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Tablet

  /// Light card with a coloured edge, bigger type, title + message.
  Widget _tabletCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tone = t.tone;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.surface, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.18),
            blurRadius: 34,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: tone.color),
            Expanded(
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 8, 18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Bubble(tone: tone, size: 46, dark: false),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(t.title ?? _defaultTitle(tone),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.serif(19,
                                      color: AppColors.charcoal)),
                              const SizedBox(height: 3),
                              Text(t.message,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodyMedium?.copyWith(
                                      color: AppColors.textSecondary,
                                      height: 1.35)),
                              if (t.actionLabel != null) ...[
                                const SizedBox(height: 10),
                                FilledButton(
                                  onPressed: () {
                                    t.onAction?.call();
                                    _close();
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.forest,
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Text(t.actionLabel!),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          key: ValueKey('toast-close-${t.id}'),
                                onPressed: _close,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded,
                              size: 20, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  if (tone != ToastTone.progress)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: _Countdown(
                          duration: t.duration,
                          color: tone.color.withValues(alpha: 0.55),
                          paused: t.leaving),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _defaultTitle(ToastTone tone) => switch (tone) {
        ToastTone.success => 'Done',
        ToastTone.error => 'Something went wrong',
        ToastTone.warning => 'Please note',
        ToastTone.info => 'For your information',
        ToastTone.celebrate => 'Lovely!',
        ToastTone.progress => 'Please wait',
      };
}

Color _accentOnDark(ToastTone tone) => switch (tone) {
      ToastTone.success => const Color(0xFF6FCF97),
      ToastTone.error => const Color(0xFFF08A6C),
      ToastTone.warning || ToastTone.celebrate => AppColors.sun,
      ToastTone.info => const Color(0xFF9DB8D3),
      ToastTone.progress => AppColors.sun,
    };

class _Bubble extends StatelessWidget {
  const _Bubble({required this.tone, required this.size, required this.dark});

  final ToastTone tone;
  final double size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final color = dark ? _accentOnDark(tone) : tone.color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dark ? color.withValues(alpha: 0.16) : tone.soft,
        border: Border.all(
            color: color.withValues(alpha: dark ? 0.45 : 0.25), width: 1.2),
      ),
      child: tone == ToastTone.progress
          ? Padding(
              padding: EdgeInsets.all(size * 0.27),
              child: CircularProgressIndicator(strokeWidth: 2.4, color: color),
            )
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 520),
              curve: Curves.elasticOut,
              builder: (_, s, child) =>
                  Transform.scale(scale: s, child: child),
              child: Icon(tone.icon, color: color, size: size * 0.5),
            ),
    );
  }
}

/// A thin line that shrinks as the toast's time runs out.
class _Countdown extends StatelessWidget {
  const _Countdown(
      {required this.duration, required this.color, required this.paused});

  final Duration duration;
  final Color color;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: duration,
      builder: (_, v, _) => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v,
          child: Container(height: 3, color: color),
        ),
      ),
    );
  }
}
