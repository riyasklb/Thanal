import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/net_image.dart';
import '../../data/models.dart';

/// Full-screen photo viewer: hero transition in, swipe between photos,
/// pinch / double-tap to zoom, drag down to close, tap to hide the chrome,
/// and a thumbnail strip to jump around. A play button runs a slideshow
/// (a gold bar at the top shows the time left on each photo); touching the
/// photos pauses it.
class GalleryViewer extends StatefulWidget {
  const GalleryViewer({
    super.key,
    required this.photos,
    required this.initialIndex,
    required this.heroPrefix,
    this.autoplay = false,
  });

  final List<GalleryPhoto> photos;
  final int initialIndex;
  final String heroPrefix;

  /// Start the slideshow straight away, with the captions hidden.
  final bool autoplay;

  static Future<void> open(
    BuildContext context, {
    required List<GalleryPhoto> photos,
    required int initialIndex,
    required String heroPrefix,
    bool autoplay = false,
  }) =>
      Navigator.of(context).push(PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => GalleryViewer(
          photos: photos,
          initialIndex: initialIndex,
          heroPrefix: heroPrefix,
          autoplay: autoplay,
        ),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ));

  @override
  State<GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<GalleryViewer>
    with TickerProviderStateMixin {
  late final PageController _pages =
      PageController(initialPage: widget.initialIndex);
  late final ScrollController _thumbs = ScrollController();
  late final AnimationController _snap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(() => setState(() => _drag = _dragFrom * (1 - _snap.value)));

  late int _index = widget.initialIndex;
  final _zoom = TransformationController();
  late bool _chrome = !widget.autoplay;

  /// Slideshow: each photo stays this long.
  static const _dwell = Duration(milliseconds: 4500);
  late final AnimationController _show =
      AnimationController(vsync: this, duration: _dwell)
        ..addListener(() => setState(() {}))
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _advance();
        });
  late bool _playing = widget.autoplay;
  bool _zoomed = false;
  double _drag = 0;
  double _dragFrom = 0;

  static const _thumbSize = 56.0;
  static const _thumbGap = 8.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncThumbs(false));
    if (_playing) _show.forward(from: 0);
  }

  void _advance() {
    if (!mounted || !_pages.hasClients) return;
    final next = (_index + 1) % widget.photos.length;
    if (next == 0) {
      _pages.jumpToPage(0);
    } else {
      _pages.nextPage(
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeInOutCubic);
    }
  }

  void _setPlaying(bool on) {
    setState(() => _playing = on);
    if (on) {
      _show.forward(from: 0);
    } else {
      _show.stop();
      _show.value = 0;
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _thumbs.dispose();
    _snap.dispose();
    _show.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _syncThumbs([bool animate = true]) {
    if (!_thumbs.hasClients) return;
    final viewport = _thumbs.position.viewportDimension;
    final target = (_index * (_thumbSize + _thumbGap) -
            (viewport - _thumbSize) / 2)
        .clamp(0.0, _thumbs.position.maxScrollExtent);
    animate
        ? _thumbs.animateTo(target,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic)
        : _thumbs.jumpTo(target);
  }

  void _onPage(int i) {
    HapticFeedback.selectionClick();
    _zoom.value = Matrix4.identity();
    setState(() {
      _index = i;
      _zoomed = false;
    });
    _syncThumbs();
    if (_playing) _show.forward(from: 0);
  }

  void _toggleZoom(TapDownDetails d) {
    if (_playing) _setPlaying(false);
    if (_zoomed) {
      _zoom.value = Matrix4.identity();
      setState(() => _zoomed = false);
    } else {
      final p = d.localPosition;
      // Zoom 2.5× keeping the tapped point under the finger.
      const s = 2.5;
      _zoom.value = Matrix4.identity()
        ..translateByDouble(-p.dx * (s - 1), -p.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
      setState(() => _zoomed = true);
    }
  }

  void _endDrag(DragEndDetails d) {
    if (_drag.abs() > 120 || d.velocity.pixelsPerSecond.dy.abs() > 900) {
      Navigator.of(context).pop();
      return;
    }
    _dragFrom = _drag;
    _snap.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final photo = widget.photos[_index];
    final fade = (1 - _drag.abs() / 420).clamp(0.25, 1.0);
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black.withValues(alpha: fade),
        body: Stack(
          children: [
            // Photos
            GestureDetector(
              onTap: () => setState(() => _chrome = !_chrome),
              onVerticalDragUpdate: _zoomed
                  ? null
                  : (d) {
                      if (_playing) _setPlaying(false);
                      setState(() => _drag += d.delta.dy);
                    },
              onVerticalDragEnd: _zoomed ? null : _endDrag,
              child: Transform.translate(
                offset: Offset(0, _drag),
                child: Transform.scale(
                  scale: 1 - (_drag.abs() / 2400).clamp(0.0, 0.12),
                  child: NotificationListener<UserScrollNotification>(
                    onNotification: (_) {
                      if (_playing) _setPlaying(false);
                      return false;
                    },
                    child: PageView.builder(
                    controller: _pages,
                    physics: _zoomed
                        ? const NeverScrollableScrollPhysics()
                        : const BouncingScrollPhysics(),
                    onPageChanged: _onPage,
                    itemCount: widget.photos.length,
                    itemBuilder: (context, i) {
                      final p = widget.photos[i];
                      final image = Image.asset(
                        p.path,
                        fit: BoxFit.contain,
                        cacheWidth: (size.width * dpr * 1.6).round(),
                        semanticLabel: '${p.title}. ${p.caption}',
                      );
                      return Center(
                        child: i == _index
                            ? GestureDetector(
                                onDoubleTapDown: _toggleZoom,
                                onDoubleTap: () {},
                                child: InteractiveViewer(
                                  transformationController: _zoom,
                                  minScale: 1,
                                  maxScale: 4,
                                  onInteractionEnd: (_) => setState(() =>
                                      _zoomed = _zoom.value
                                              .getMaxScaleOnAxis() >
                                          1.01),
                                  child: Hero(
                                    tag: '${widget.heroPrefix}-${p.path}',
                                    child: image,
                                  ),
                                ),
                              )
                            : Hero(
                                tag: '${widget.heroPrefix}-${p.path}',
                                child: image,
                              ),
                      );
                    },
                  ),
                  ),
                ),
              ),
            ),

            // Slideshow: time left on this photo.
            if (_playing)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: SafeArea(
                  bottom: false,
                  child: LinearProgressIndicator(
                    value: _show.value,
                    minHeight: 3,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    color: AppColors.gold,
                  ),
                ),
              ),

            // Top bar
            _Chrome(
              visible: _chrome && _drag == 0,
              alignment: Alignment.topCenter,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.sm, AppSpacing.xs, AppSpacing.md, 0),
                  child: Row(
                    children: [
                      _RoundIcon(
                        icon: Icons.close_rounded,
                        label: 'Close',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      _RoundIcon(
                        icon: _playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        label: _playing ? 'Pause slideshow' : 'Play slideshow',
                        onTap: () => _setPlaying(!_playing),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          '${_index + 1} / ${widget.photos.length}',
                          style: text.labelLarge
                              ?.copyWith(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Caption + thumbnails
            _Chrome(
              visible: _chrome && _drag == 0,
              alignment: Alignment.bottomCenter,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xE6000000)],
                  ),
                ),
                padding: EdgeInsets.fromLTRB(0, 48, 0,
                    MediaQuery.paddingOf(context).bottom + AppSpacing.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: AppSpacing.pagePadding,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: Column(
                          key: ValueKey(_index),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(photo.category.icon,
                                    size: 15, color: AppColors.gold),
                                const SizedBox(width: 6),
                                Text(photo.category.label.toUpperCase(),
                                    style: text.labelSmall
                                        ?.copyWith(color: AppColors.gold)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(photo.title,
                                style: AppTypography.serif(26,
                                    color: Colors.white)),
                            const SizedBox(height: 4),
                            Text(photo.caption,
                                style: text.bodyMedium?.copyWith(
                                    color:
                                        Colors.white.withValues(alpha: 0.8))),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      height: _thumbSize,
                      child: ListView.separated(
                        controller: _thumbs,
                        scrollDirection: Axis.horizontal,
                        padding: AppSpacing.pagePadding,
                        itemCount: widget.photos.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: _thumbGap),
                        itemBuilder: (context, i) {
                          final selected = i == _index;
                          return Semantics(
                            button: true,
                            selected: selected,
                            label: 'Photo ${i + 1}: ${widget.photos[i].title}',
                            excludeSemantics: true,
                            child: GestureDetector(
                              onTap: () => _pages.animateToPage(i,
                                  duration: const Duration(milliseconds: 320),
                                  curve: Curves.easeOutCubic),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: _thumbSize,
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.gold
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 200),
                                  opacity: selected ? 1 : 0.55,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: NetImage(widget.photos[i].path),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chrome extends StatelessWidget {
  const _Chrome({
    required this.visible,
    required this.alignment,
    required this.child,
  });

  final bool visible;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: child,
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: AppSpacing.minTouch + 4,
            child: Icon(icon, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
