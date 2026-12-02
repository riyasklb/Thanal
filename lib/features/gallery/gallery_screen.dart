import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/pressable.dart';
import '../../data/care_repository.dart';
import '../../data/models.dart';
import 'gallery_viewer.dart';

/// "Our Moments" — life at Gandhibhavan in pictures.
///
/// * A featured carousel that plays by itself: each photo slowly drifts and
///   zooms (Ken Burns), with story-style progress bars underneath.
/// * Albums as round "story" chips with their own cover photo.
/// * "In the news": press clippings shown like paper on a table.
/// * A masonry wall of every photo — 2, 3 or 4 columns by screen width.
/// * "Play slideshow" opens the full-screen viewer and plays everything.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, this.initialCategory});

  final GalleryCategory? initialCategory;

  static Future<void> open(BuildContext context, {GalleryCategory? category}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => GalleryScreen(initialCategory: category),
      ));

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  static const _all = CareRepository.gallery;
  static const _featuredCount = CareRepository.featuredCount;

  late GalleryCategory? _category = widget.initialCategory;
  final _scroll = ScrollController();
  final _wallKey = GlobalKey();

  List<GalleryPhoto> get _featured => _all.take(_featuredCount).toList();
  List<GalleryPhoto> get _news =>
      _all.where((p) => p.category == GalleryCategory.news).toList();

  /// The wall. On "All", clippings live on their own shelf, and the
  /// featured photos move to the end so the wall opens with new ones.
  List<GalleryPhoto> get _photos {
    if (_category != null) {
      return _all.where((p) => p.category == _category).toList();
    }
    final rest = _all.skip(_featuredCount).where((p) => !p.isPaper);
    return [...rest, ..._featured.where((p) => !p.isPaper)];
  }

  List<GalleryCategory> get _albums => [
        for (final c in GalleryCategory.values)
          if (_all.any((p) => p.category == c)) c
      ];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _openViewer(List<GalleryPhoto> photos, int index, String prefix,
          {bool play = false}) =>
      GalleryViewer.open(context,
          photos: photos, initialIndex: index, heroPrefix: prefix, autoplay: play);

  void _pick(GalleryCategory? c) {
    setState(() => _category = c);
    // Picking an album from further down brings its photos into view.
    final ctx = _wallKey.currentContext;
    if (c != null && ctx != null && _scroll.offset > 400) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          alignment: 0.02);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final photos = _photos;
    final pad = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 760;
    final slideshow = _category == null
        ? _all
        : _all.where((p) => p.category == _category).toList();

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: CustomScrollView(
        controller: _scroll,
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ---------------------------------------------------------- header
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.md, pad.top + AppSpacing.xs, AppSpacing.gutter, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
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
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text('Our Moments',
                              style: AppTypography.serif(wide ? 36 : 30,
                                  height: 1.1)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Life at Gandhibhavan · ${_all.length} photos · '
                          '${_albums.length} albums',
                          style: text.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  _PlayButton(
                    compact: !wide,
                    onTap: () => _openViewer(slideshow, 0, 'show', play: true),
                  ),
                ],
              ),
            ),
          ),

          // ------------------------------------------------- featured (All)
          SliverToBoxAdapter(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              child: _category == null
                  ? Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.lg),
                      child: _FeaturedCarousel(
                        photos: _featured,
                        wide: wide,
                        onOpen: (i) => _openViewer(_all, i, 'feat'),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),

          // ---------------------------------------------------------- albums
          SliverToBoxAdapter(
            child: SizedBox(
              height: 78,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 6),
                children: [
                  _AlbumChip(
                    label: 'All',
                    count: _all.length,
                    cover: null,
                    icon: Icons.photo_library_outlined,
                    selected: _category == null,
                    onTap: () => _pick(null),
                  ),
                  for (final c in _albums)
                    _AlbumChip(
                      label: c.label,
                      count: _all.where((p) => p.category == c).length,
                      cover: _all.firstWhere((p) => p.category == c),
                      icon: c.icon,
                      selected: _category == c,
                      onTap: () => _pick(c),
                    ),
                ],
              ),
            ),
          ),

          // ------------------------------------------- in the news (All)
          if (_category == null && _news.isNotEmpty)
            SliverToBoxAdapter(
              child: _NewsShelf(
                photos: _news,
                wide: wide,
                onSeeAll: () => _pick(GalleryCategory.news),
                onOpen: (i) => _openViewer(_news, i, 'news'),
              ),
            ),

          // ------------------------------------------------------------ wall
          SliverToBoxAdapter(
            child: Padding(
              key: _wallKey,
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, AppSpacing.lg, AppSpacing.gutter, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                        _category == null ? 'Every moment' : _category!.label,
                        style: AppTypography.serif(24)),
                  ),
                  Text('${photos.length} photos', style: text.bodySmall),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md,
                AppSpacing.gutter, pad.bottom + 32),
            sliver: SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _Masonry(
                  key: ValueKey(_category),
                  photos: photos,
                  showAlbum: _category == null,
                  onOpen: (i) => _openViewer(photos, i, 'grid'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ play button

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onTap, required this.compact});

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Play slideshow',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.fromLTRB(compact ? 12 : 14, 10, compact ? 12 : 18, 10),
          decoration: BoxDecoration(
            gradient: AppColors.greenGradient,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: [
              BoxShadow(
                color: AppColors.forest.withValues(alpha: 0.25),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                    color: AppColors.sun, shape: BoxShape.circle),
                child: const Icon(Icons.play_arrow_rounded,
                    size: 20, color: AppColors.forest),
              ),
              if (!compact) ...[
                const SizedBox(width: 10),
                const Text('Play slideshow',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ivory)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- featured

/// Plays by itself: every photo gets [_dwell] on screen while it slowly
/// zooms and drifts; the bars underneath fill like stories. Touching it
/// pauses; letting go carries on.
class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({
    required this.photos,
    required this.wide,
    required this.onOpen,
  });

  final List<GalleryPhoto> photos;
  final bool wide;
  final ValueChanged<int> onOpen;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel>
    with SingleTickerProviderStateMixin {
  static const _dwell = Duration(milliseconds: 5500);

  late final PageController _pages =
      PageController(viewportFraction: widget.wide ? 0.8 : 0.86);
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: _dwell)
        ..addStatusListener(_onClock);
  bool _held = false;
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating && !_held) {
      _clock.forward(from: _clock.value);
    }
  }

  void _onClock(AnimationStatus s) {
    if (s != AnimationStatus.completed || !mounted || !_pages.hasClients) {
      return;
    }
    final next = (_index + 1) % widget.photos.length;
    if (next == 0) {
      _pages.animateToPage(0,
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeInOutCubic);
    } else {
      _pages.nextPage(
          duration: const Duration(milliseconds: 750),
          curve: Curves.easeInOutCubic);
    }
  }

  void _onPage(int i) {
    setState(() => _index = i);
    if (!_held && !MediaQuery.disableAnimationsOf(context)) {
      _clock.forward(from: 0);
    } else {
      _clock.value = 0;
    }
  }

  void _hold(bool on) {
    _held = on;
    if (on) {
      _clock.stop();
    } else if (!MediaQuery.disableAnimationsOf(context)) {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    _pages.dispose();
    super.dispose();
  }

  double get _page => _pages.hasClients && _pages.position.haveDimensions
      ? (_pages.page ?? 0)
      : _pages.initialPage.toDouble();

  @override
  Widget build(BuildContext context) {
    final height = widget.wide
        ? (MediaQuery.sizeOf(context).height * 0.48).clamp(360.0, 520.0)
        : (MediaQuery.sizeOf(context).width * 0.95).clamp(300.0, 420.0);
    final n = widget.photos.length;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Listener(
            onPointerDown: (_) => _hold(true),
            onPointerUp: (_) => _hold(false),
            onPointerCancel: (_) => _hold(false),
            child: AnimatedBuilder(
              animation: Listenable.merge([_pages, _clock]),
              builder: (context, _) => PageView.builder(
                controller: _pages,
                onPageChanged: _onPage,
                itemCount: n,
                itemBuilder: (context, i) {
                  final delta = (_page - i).clamp(-1.0, 1.0);
                  final scale = 1 - delta.abs() * 0.06;
                  return Transform.scale(
                    scale: scale,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      child: _FeaturedCard(
                        photo: widget.photos[i],
                        number: i + 1,
                        of: n,
                        parallax: delta,
                        // Ken Burns: only the photo on screen moves.
                        drift: i == _index ? _clock.value : 0,
                        driftLeft: i.isEven,
                        onTap: () => widget.onOpen(i),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // Story bars: done, filling, waiting.
        AnimatedBuilder(
          animation: _clock,
          builder: (context, _) => Padding(
            padding: EdgeInsets.symmetric(
                horizontal: widget.wide ? 220 : 60),
            child: Row(
              children: [
                for (var i = 0; i < n; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: 'Photo ${i + 1} of $n',
                      excludeSemantics: true,
                      child: GestureDetector(
                        onTap: () => _pages.animateToPage(i,
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.easeInOutCubic),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              minHeight: 4,
                              value: i < _index
                                  ? 1
                                  : i == _index
                                      ? _clock.value
                                      : 0,
                              backgroundColor: AppColors.hairline,
                              color: AppColors.forest,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.photo,
    required this.number,
    required this.of,
    required this.parallax,
    required this.drift,
    required this.driftLeft,
    required this.onTap,
  });

  final GalleryPhoto photo;
  final int number;
  final int of;
  final double parallax;

  /// 0–1: how far the slow zoom-and-drift has gone.
  final double drift;
  final bool driftLeft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ease = Curves.easeInOut.transform(drift);
    final zoom = 1.0 + 0.08 * ease;
    final dx = (driftLeft ? -1 : 1) * 0.25 * ease;
    final reveal = (1 - parallax.abs() * 1.4).clamp(0.0, 1.0);
    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel: 'Open photo: ${photo.title}. ${photo.caption}',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.22),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'feat-${photo.path}',
                child: Transform.scale(
                  scale: zoom,
                  child: NetImage(
                    photo.path,
                    alignment: Alignment(
                        (photo.alignment.x - parallax * 0.9 + dx).clamp(-1.0, 1.0),
                        photo.alignment.y),
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.22, 0.5, 1],
                    colors: [
                      Color(0x55000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0xD914291F),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 22,
                top: 20,
                child: Opacity(
                  opacity: reveal,
                  child: Text(
                    '${number.toString().padLeft(2, '0')} / ${of.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: 22,
                child: Opacity(
                  opacity: reveal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _GlassPill(
                                icon: photo.category.icon,
                                label: photo.category.label),
                            const SizedBox(height: 12),
                            Text(photo.title,
                                style: AppTypography.serif(34,
                                    color: Colors.white, height: 1.05)),
                            const SizedBox(height: 8),
                            Text(photo.caption,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyLarge?.copyWith(
                                    color:
                                        Colors.white.withValues(alpha: 0.88))),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      ClipOval(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: 48,
                            height: 48,
                            color: Colors.white.withValues(alpha: 0.2),
                            child: const Icon(Icons.open_in_full_rounded,
                                color: Colors.white, size: 20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- albums

/// An album as a round "story" bubble with its cover photo.
class _AlbumChip extends StatelessWidget {
  const _AlbumChip({
    required this.label,
    required this.count,
    required this.cover,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final GalleryPhoto? cover;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = selected ? AppColors.ivory : AppColors.charcoal;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Semantics(
        selected: selected,
        button: true,
        label: '$label, $count photos',
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.fromLTRB(5, 5, 16, 5),
            decoration: BoxDecoration(
              color: selected ? AppColors.forest : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                  color: selected ? AppColors.forest : AppColors.hairline),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: AppColors.forest.withValues(alpha: 0.25),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Gold ring when chosen, like an unseen story.
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: selected
                        ? const SweepGradient(colors: [
                            AppColors.sun,
                            AppColors.gold,
                            AppColors.sun,
                          ])
                        : null,
                    color: selected ? null : AppColors.cream,
                  ),
                  child: ClipOval(
                    child: cover == null
                        ? Container(
                            color: selected ? AppColors.primary : AppColors.sage,
                            child: Icon(icon,
                                size: 18,
                                color:
                                    selected ? AppColors.sun : AppColors.forest),
                          )
                        : NetImage(cover!.path,
                            alignment: cover!.isPaper
                                ? Alignment.topCenter
                                : cover!.alignment),
                  ),
                ),
                const SizedBox(width: 10),
                Text(label, style: text.labelLarge?.copyWith(color: fg)),
                const SizedBox(width: 6),
                Text('$count',
                    style: text.labelMedium?.copyWith(
                        color:
                            selected ? AppColors.gold : AppColors.textSecondary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ in the news

/// Clippings laid out like paper on a table, each slightly turned.
class _NewsShelf extends StatelessWidget {
  const _NewsShelf({
    required this.photos,
    required this.wide,
    required this.onSeeAll,
    required this.onOpen,
  });

  final List<GalleryPhoto> photos;
  final bool wide;
  final VoidCallback onSeeAll;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final h = wide ? 300.0 : 240.0;
    return Container(
      margin: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.lg, AppSpacing.gutter, 0),
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 22),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 10, 0),
            child: Row(
              children: [
                const Icon(Icons.newspaper_rounded,
                    size: 20, color: AppColors.goldDeep),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Gandhibhavan in the news',
                          style: AppTypography.serif(22)),
                      Text('Newspapers, our magazine and our pages',
                          style: text.bodySmall),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onSeeAll,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary),
                  child: const Text('See all'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Paper + gap + paper name + title, with room for larger text.
          SizedBox(
            height: h + 78,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 22),
              itemBuilder: (context, i) {
                final p = photos[i];
                return FadeSlideIn(
                  delay: Duration(milliseconds: 70 * i),
                  child: Transform.rotate(
                    angle: (i.isEven ? -1 : 1) * 1.4 * math.pi / 180,
                    child: SizedBox(
                      width: h * p.aspectRatio.clamp(0.62, 1.3),
                      child: Pressable(
                        onTap: () => onOpen(i),
                        pressedScale: 0.97,
                        semanticLabel:
                            '${p.credit}: ${p.title}. Opens the clipping.',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: h,
                              child: _Paper(photo: p, heroPrefix: 'news'),
                            ),
                            const SizedBox(height: 10),
                            Text(p.credit.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.labelSmall?.copyWith(
                                    color: AppColors.goldDeep,
                                    letterSpacing: 1.2)),
                            Text(p.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.labelLarge),
                          ],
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
    );
  }
}

/// A clipping on white paper with a soft shadow — shown whole, never cropped.
class _Paper extends StatelessWidget {
  const _Paper({required this.photo, required this.heroPrefix});

  final GalleryPhoto photo;
  final String heroPrefix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
              color: Color(0x261E293B), blurRadius: 16, offset: Offset(0, 8)),
          BoxShadow(
              color: Color(0x141E293B), blurRadius: 2, offset: Offset(0, 1)),
        ],
      ),
      child: Hero(
        tag: '$heroPrefix-${photo.path}',
        child: NetImage(photo.path, fit: BoxFit.contain),
      ),
    );
  }
}

// ---------------------------------------------------------------- masonry

class _Masonry extends StatelessWidget {
  const _Masonry({
    super.key,
    required this.photos,
    required this.showAlbum,
    required this.onOpen,
  });

  final List<GalleryPhoto> photos;
  final bool showAlbum;
  final ValueChanged<int> onOpen;

  /// Tile shape: clippings keep their own shape; portraits stay tall;
  /// landscapes alternate square-ish and wide so the columns never line
  /// up — a gentle editorial rhythm.
  double _tileRatio(GalleryPhoto p, int i) {
    if (p.isPaper) return p.aspectRatio.clamp(0.6, 1.4);
    if (p.aspectRatio < 1) return 0.74;
    if (p.aspectRatio > 1.7) return 1.6;
    return i % 3 == 1 ? 1.0 : 1.32;
  }

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Center(
          child: Text('No photos here yet.',
              style: Theme.of(context).textTheme.bodyLarge),
        ),
      );
    }
    const gap = AppSpacing.sm;
    return LayoutBuilder(builder: (context, c) {
      final n = c.maxWidth >= 1100
          ? 4
          : c.maxWidth >= 700
              ? 3
              : 2;
      final colW = (c.maxWidth - gap * (n - 1)) / n;
      final cols = List.generate(n, (_) => <int>[]);
      final heights = List.filled(n, 0.0);
      for (var i = 0; i < photos.length; i++) {
        var col = 0;
        for (var k = 1; k < n; k++) {
          if (heights[k] < heights[col]) col = k;
        }
        cols[col].add(i);
        heights[col] += colW / _tileRatio(photos[i], i) + gap;
      }
      Widget column(List<int> idx, int colIndex) => Column(
            children: [
              for (var m = 0; m < idx.length; m++) ...[
                if (m > 0) const SizedBox(height: gap),
                FadeSlideIn(
                  delay: Duration(milliseconds: 50 * (m * n + colIndex)),
                  child: _Tile(
                    photo: photos[idx[m]],
                    ratio: _tileRatio(photos[idx[m]], idx[m]),
                    showAlbum: showAlbum,
                    onTap: () => onOpen(idx[m]),
                  ),
                ),
              ],
            ],
          );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var k = 0; k < n; k++) ...[
            if (k > 0) const SizedBox(width: gap),
            Expanded(child: column(cols[k], k)),
          ],
        ],
      );
    });
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.photo,
    required this.ratio,
    required this.showAlbum,
    required this.onTap,
  });

  final GalleryPhoto photo;
  final double ratio;
  final bool showAlbum;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (photo.isPaper) {
      return Pressable(
        onTap: onTap,
        pressedScale: 0.97,
        semanticLabel: 'Open clipping: ${photo.title}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: ratio,
              child: _Paper(photo: photo, heroPrefix: 'grid'),
            ),
            const SizedBox(height: 8),
            Text(photo.credit.toUpperCase(),
                style: text.labelSmall?.copyWith(
                    color: AppColors.goldDeep, letterSpacing: 1.2)),
            Text(photo.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge),
          ],
        ),
      );
    }
    return Pressable(
      onTap: onTap,
      pressedScale: 0.97,
      semanticLabel: 'Open photo: ${photo.title}',
      child: AspectRatio(
        aspectRatio: ratio,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x141E293B), blurRadius: 12, offset: Offset(0, 6)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: 'grid-${photo.path}',
                  child: NetImage(photo.path, alignment: photo.alignment),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.5, 1],
                      colors: [Color(0x00000000), Color(0xA6000000)],
                    ),
                  ),
                ),
                if (showAlbum)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: _GlassPill(
                        icon: photo.category.icon,
                        label: photo.category.label,
                        small: true),
                  ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        photo.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelLarge?.copyWith(
                          color: Colors.white,
                          fontSize: 15,
                          shadows: const [
                            Shadow(color: Color(0x66000000), blurRadius: 6),
                          ],
                        ),
                      ),
                      Text(
                        photo.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- pieces

class _GlassPill extends StatelessWidget {
  const _GlassPill(
      {required this.icon, required this.label, this.small = false});

  final IconData icon;
  final String label;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: EdgeInsets.symmetric(
              horizontal: small ? 8 : 10, vertical: small ? 4 : 5),
          color: Colors.white.withValues(alpha: small ? 0.18 : 0.2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: small ? 12 : 14, color: AppColors.sun),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: small ? 11 : 12.5,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
