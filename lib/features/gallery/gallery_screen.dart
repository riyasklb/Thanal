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

/// "Our Moments" gallery — a parallax featured carousel, category filters
/// and a staggered (masonry) grid. Tapping any photo opens the viewer.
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
  static const _featuredCount = 5;

  late GalleryCategory? _category = widget.initialCategory;
  final _featured = PageController(viewportFraction: 0.84);

  /// Grid order. On "All" the featured photos move to the end so the grid
  /// opens with photos the carousel isn't already showing.
  List<GalleryPhoto> get _photos => _category == null
      ? [..._all.skip(_featuredCount), ..._all.take(_featuredCount)]
      : _all.where((p) => p.category == _category).toList();

  @override
  void dispose() {
    _featured.dispose();
    super.dispose();
  }

  void _openViewer(List<GalleryPhoto> photos, int index, String prefix) =>
      GalleryViewer.open(context,
          photos: photos, initialIndex: index, heroPrefix: prefix);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final photos = _photos;
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Header
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.md, top + AppSpacing.xs, AppSpacing.gutter, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                              style: AppTypography.serif(32, height: 1.1)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Life at Gandhibhavan · ${_all.length} photos',
                          style: text.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Featured carousel (only on "All")
          SliverToBoxAdapter(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              child: _category == null
                  ? Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xl),
                      child: _FeaturedCarousel(
                        controller: _featured,
                        photos: _all.take(_featuredCount).toList(),
                        onOpen: (i) => _openViewer(_all, i, 'feat'),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),

          // Category chips
          SliverToBoxAdapter(
            child: SizedBox(
              height: 68,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 4),
                children: [
                  _Chip(
                    label: 'All',
                    count: _all.length,
                    selected: _category == null,
                    onTap: () => setState(() => _category = null),
                  ),
                  for (final c in GalleryCategory.values)
                    _Chip(
                      label: c.label,
                      icon: c.icon,
                      count: _all.where((p) => p.category == c).length,
                      selected: _category == c,
                      onTap: () => setState(() => _category = c),
                    ),
                ],
              ),
            ),
          ),

          // Masonry grid
          SliverPadding(
            padding: EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md,
                AppSpacing.gutter, MediaQuery.paddingOf(context).bottom + 32),
            sliver: SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _Masonry(
                  key: ValueKey(_category),
                  photos: photos,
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

// ---------------------------------------------------------------- Featured

class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({
    required this.controller,
    required this.photos,
    required this.onOpen,
  });

  final PageController controller;
  final List<GalleryPhoto> photos;
  final ValueChanged<int> onOpen;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  double get _page {
    final c = widget.controller;
    return c.hasClients && c.position.haveDimensions
        ? (c.page ?? 0)
        : c.initialPage.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final height = (MediaQuery.sizeOf(context).width * 1.0).clamp(320.0, 420.0);
    return Column(
      children: [
        SizedBox(
          height: height,
          child: AnimatedBuilder(
            animation: widget.controller,
            builder: (context, _) => PageView.builder(
              controller: widget.controller,
              itemCount: widget.photos.length,
              itemBuilder: (context, i) {
                final delta = (_page - i).clamp(-1.0, 1.0);
                final scale = 1 - delta.abs() * 0.07;
                return Transform.scale(
                  scale: scale,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _FeaturedCard(
                      photo: widget.photos[i],
                      // Parallax: the photo drifts against the swipe.
                      parallax: delta,
                      onTap: () => widget.onOpen(i),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) => Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.photos.length; i++)
                Builder(builder: (context) {
                  final t = (1 - (_page - i).abs()).clamp(0.0, 1.0);
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: 7 + 18 * t,
                    height: 7,
                    decoration: BoxDecoration(
                      color: Color.lerp(AppColors.hairline, AppColors.forest, t),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.photo,
    required this.parallax,
    required this.onTap,
  });

  final GalleryPhoto photo;
  final double parallax;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      pressedScale: 0.98,
      semanticLabel: 'Open photo: ${photo.title}. ${photo.caption}',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.18),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'feat-${photo.path}',
                child: NetImage(
                  photo.path,
                  alignment: Alignment(-parallax * 0.9, 0),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.45, 1],
                    colors: [Color(0x00000000), Color(0xCC14291F)],
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 20,
                child: Opacity(
                  opacity: (1 - parallax.abs() * 1.4).clamp(0.0, 1.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _GlassPill(
                          icon: photo.category.icon,
                          label: photo.category.label),
                      const SizedBox(height: 10),
                      Text(photo.title,
                          style: AppTypography.serif(28,
                              color: Colors.white, height: 1.1)),
                      const SizedBox(height: 6),
                      Text(photo.caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85))),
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

// ----------------------------------------------------------------- Masonry

class _Masonry extends StatelessWidget {
  const _Masonry({super.key, required this.photos, required this.onOpen});

  final List<GalleryPhoto> photos;
  final ValueChanged<int> onOpen;

  /// Tile shape: portraits stay tall; landscapes alternate square-ish and
  /// wide so the two columns never line up — a gentle editorial rhythm.
  double _tileRatio(GalleryPhoto p, int i) {
    if (p.aspectRatio < 1) return 0.72;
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
      final colW = (c.maxWidth - gap) / 2;
      final cols = [<int>[], <int>[]];
      final heights = [0.0, 0.0];
      for (var i = 0; i < photos.length; i++) {
        final col = heights[0] <= heights[1] ? 0 : 1;
        cols[col].add(i);
        heights[col] += colW / _tileRatio(photos[i], i) + gap;
      }
      Widget column(List<int> idx, int colIndex) => Column(
            children: [
              for (var n = 0; n < idx.length; n++) ...[
                if (n > 0) const SizedBox(height: gap),
                FadeSlideIn(
                  delay: Duration(milliseconds: 60 * (n * 2 + colIndex)),
                  child: _Tile(
                    photo: photos[idx[n]],
                    ratio: _tileRatio(photos[idx[n]], idx[n]),
                    onTap: () => onOpen(idx[n]),
                  ),
                ),
              ],
            ],
          );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: column(cols[0], 0)),
          const SizedBox(width: gap),
          Expanded(child: column(cols[1], 1)),
        ],
      );
    });
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.photo, required this.ratio, required this.onTap});

  final GalleryPhoto photo;
  final double ratio;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.97,
      semanticLabel: 'Open photo: ${photo.title}',
      child: AspectRatio(
        aspectRatio: ratio,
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
                    stops: [0.55, 1],
                    colors: [Color(0x00000000), Color(0x99000000)],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Text(
                  photo.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        shadows: const [
                          Shadow(color: Color(0x66000000), blurRadius: 6),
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

// ------------------------------------------------------------------ Pieces

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = selected ? AppColors.ivory : AppColors.charcoal;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Semantics(
        selected: selected,
        child: Pressable(
          onTap: onTap,
          semanticLabel: '$label, $count photos',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.forest : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                  color: selected ? AppColors.forest : AppColors.hairline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      size: 16,
                      color: selected ? AppColors.gold : AppColors.muted),
                  const SizedBox(width: 6),
                ],
                Text(label, style: text.labelLarge?.copyWith(color: fg)),
                const SizedBox(width: 6),
                Text('$count',
                    style: text.labelMedium?.copyWith(
                        color: selected
                            ? AppColors.gold
                            : AppColors.textSecondary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          color: Colors.white.withValues(alpha: 0.2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AppColors.gold),
              const SizedBox(width: 6),
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}
