import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/monogram_avatar.dart';
import '../../../core/widgets/net_image.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/side_nav.dart';
import '../../../data/events/house_event.dart';
import '../../../data/models.dart';
import '../../events/event_parts.dart';
import '../../help/help_center_screen.dart';
import 'widgets/hero_art.dart';
import 'widgets/waving_hand.dart';

/// One figure on the tablet Home ("128 Residents").
class TabletStat {
  const TabletStat({
    required this.value,
    required this.label,
    required this.icon,
    this.note,
    this.onTap,
  });

  final String value;
  final String label;
  final IconData icon;

  /// Small line under the label, e.g. "2 in hospital".
  final String? note;
  final VoidCallback? onTap;
}

/// Tablet Home: the house photo runs edge to edge behind a white welcome,
/// one long card of figures rests on it, then Moments tiles beside the
/// next event, then the latest update as a banner. Phones keep the
/// original Home.
class TabletHome extends StatelessWidget {
  const TabletHome({
    super.key,
    required this.houseName,
    required this.place,
    required this.firstName,
    required this.photo,
    required this.unreadCount,
    required this.heroImage,
    required this.stats,
    required this.moments,
    required this.event,
    required this.update,
    required this.onRefresh,
    required this.onNotifications,
    required this.onProfile,
    required this.onPlay,
    required this.onDetails,
    required this.onGallery,
    required this.onMoment,
    required this.onEvent,
    required this.onAllEvents,
    required this.onUpdate,
  });

  final String houseName;
  final String place;
  final String firstName;
  final ImageProvider? photo;
  final int unreadCount;
  final String heroImage;
  final List<TabletStat> stats;
  final List<Moment> moments;
  /// The next event, or null when nothing is planned.
  final HouseEvent? event;
  final HouseUpdate? update;
  final Future<void> Function() onRefresh;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;
  final VoidCallback onPlay;
  final VoidCallback onDetails;
  final VoidCallback onGallery;
  final ValueChanged<Moment> onMoment;
  final VoidCallback onEvent;
  final VoidCallback onAllEvents;
  final ValueChanged<HouseUpdate> onUpdate;

  static const _side = 28.0;
  static const _overlap = 48.0;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);

    return LayoutBuilder(builder: (context, box) {
      final contentW = box.maxWidth - 2 * _side;
      final twoColumns = contentW >= 760;
      // Smaller iPads (1024 × 768 — iPad, iPad Air 2, Pro 9.7"): tighter
      // figures, a smaller play button, shorter cards.
      final compact = contentW < 960;
      final heroH = (box.maxHeight * 0.5).clamp(330.0, 440.0);
      final statsH = (compact ? 92.0 : 100.0) * scale;

      // Moments tiles are square-ish; the event card matches their height,
      // but never shorter than its date tile and three lines need.
      final momentsW =
          twoColumns ? (contentW - 28) * 11 / 20 : contentW;
      final tileH = math.max(
          ((momentsW - 3 * 12) / 4).clamp(110.0, 170.0), 132.0 * scale);

      final momentsBox = _MomentsSection(
        moments: _tiles,
        tileHeight: tileH,
        onGallery: onGallery,
        onMoment: onMoment,
      );
      final eventsBox = _EventSection(
        event: event,
        height: tileH,
        onTap: onEvent,
        onAll: onAllEvents,
      );

      return RefreshIndicator(
        onRefresh: onRefresh,
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        edgeOffset: pad.top,
        child: ListView(
          padding: EdgeInsets.only(bottom: pad.bottom + 28),
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: EdgeInsets.only(bottom: statsH - _overlap),
                  child: _Hero(
                    height: heroH,
                    overlap: _overlap,
                    houseName: houseName,
                    place: place,
                    firstName: firstName,
                    photo: photo,
                    unreadCount: unreadCount,
                    image: heroImage,
                    compact: compact,
                    onNotifications: onNotifications,
                    onProfile: onProfile,
                    onPlay: onPlay,
                  ),
                ),
                Positioned(
                  left: _side,
                  right: _side,
                  bottom: 0,
                  height: statsH,
                  child: _StatsCard(
                      stats: stats, onDetails: onDetails, compact: compact),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _side),
              child: twoColumns
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 11, child: momentsBox),
                        const SizedBox(width: 28),
                        Expanded(flex: 9, child: eventsBox),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        momentsBox,
                        const SizedBox(height: 24),
                        eventsBox,
                      ],
                    ),
            ),
            if (update != null) ...[
              const SizedBox(height: 26),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _side),
                child: _UpdateBanner(update: update!, onTap: onUpdate),
              ),
            ],
          ],
        ),
      );
    });
  }

  /// Tiles that have a picture.
  List<Moment> get _tiles =>
      moments.where((m) => m.imageUrl != null).take(4).toList();
}

// ------------------------------------------------------------------- Hero

class _Hero extends StatelessWidget {
  const _Hero({
    required this.height,
    required this.overlap,
    required this.houseName,
    required this.place,
    required this.firstName,
    required this.photo,
    required this.unreadCount,
    required this.image,
    required this.onNotifications,
    required this.onProfile,
    required this.onPlay,
    this.compact = false,
  });

  final bool compact;
  final double height;
  final double overlap;
  final String houseName;
  final String place;
  final String firstName;
  final ImageProvider? photo;
  final int unreadCount;
  final String image;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    const ink = SideNav.color;

    return ClipPath(
      clipper: const _HeroCurve(),
      child: SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            left: 160,
            child: NetImage(
              image,
              alignment: const Alignment(0.25, -0.2),
              semanticLabel: 'Gandhibhavan care home building',
              fallback: const CustomPaint(painter: HeroArtPainter()),
            ),
          ),
          // Forest wash from the menu into the photo.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [ink, ink, Color(0xCC173A30), Color(0x00173A30)],
                stops: [0.0, 0.18, 0.4, 0.66],
              ),
            ),
          ),
          // Darker top for the status bar; ivory foot under the figures.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0x26000000),
                ],
                stops: [0.0, 0.22, 0.7, 1.0],
              ),
            ),
          ),
          // Brand + greeting (clear of the buttons and the play pill)
          Padding(
            padding: EdgeInsets.fromLTRB(
                36, top + 22, compact ? 240 : 320, overlap + 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(houseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.serif(compact ? 26 : 30,
                        color: Colors.white, height: 1.05)),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.location_on_rounded,
                        size: 15, color: Colors.white.withValues(alpha: 0.8)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                            fontSize: 14,
                            color: Colors.white.withValues(alpha: 0.85))),
                    ),
                  ],
                ),
                const Spacer(),
                Text('${Formatters.greeting()},',
                    maxLines: 1,
                    style: AppTypography.serif(compact ? 28 : 32,
                        color: Colors.white,
                        weight: FontWeight.w500,
                        height: 1.15)),
                Semantics(
                  header: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.serif(compact ? 48 : 58,
                                color: Colors.white,
                                weight: FontWeight.w800,
                                height: 1.08,
                                letterSpacing: -0.8)),
                      ),
                      const SizedBox(width: 12),
                      WavingHand(size: compact ? 36 : 44),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text('Together for a happier tomorrow',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                            fontSize: compact ? 15 : 16,
                            color: Colors.white.withValues(alpha: 0.92))),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.favorite_border_rounded,
                        size: 18, color: AppColors.sun),
                  ],
                ),
                const Spacer(),
              ],
            ),
          ),
          // Bell + profile
          Positioned(
            top: top + 16,
            right: 28,
            child: Row(
              children: [
                _RoundButton(
                  key: const ValueKey('home-help'),
                  onTap: () => HelpCenterScreen.open(context),
                  semanticLabel: 'Help Centre',
                  child: const Icon(Icons.help_outline_rounded,
                      size: 28, color: AppColors.charcoal),
                ),
                const SizedBox(width: 14),
                _RoundButton(
                  key: const ValueKey('home-bell'),
                  onTap: onNotifications,
                  semanticLabel: unreadCount > 0
                      ? 'Notifications, $unreadCount need attention'
                      : 'Notifications',
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const SizedBox.square(dimension: 56),
                      const Icon(Icons.notifications_none_rounded,
                          size: 28, color: AppColors.charcoal),
                      if (unreadCount > 0)
                        Positioned(
                          top: 6,
                          right: 4,
                          child: Container(
                            constraints: const BoxConstraints(
                                minWidth: 20, minHeight: 20),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD93B30),
                              borderRadius: BorderRadius.circular(10),
                              border:
                                  Border.all(color: Colors.white, width: 1.5),
                            ),
                            child: Text('$unreadCount',
                                style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                _RoundButton(
                  onTap: onProfile,
                  semanticLabel: 'Profile, $firstName',
                  child: MonogramAvatar(
                    name: firstName,
                    size: 52,
                    image: photo,
                    background: AppColors.cream,
                  ),
                ),
              ],
            ),
          ),
          // Explore Our Home
          Positioned(
            right: compact ? 28 : 40,
            bottom: overlap + height * (compact ? 0.16 : 0.2),
            child: Pressable(
              onTap: onPlay,
              semanticLabel: 'Explore Our Home, play video',
              child: Container(
                padding: EdgeInsets.fromLTRB(5, 5, compact ? 18 : 26, 5),
                decoration: BoxDecoration(
                  color: SideNav.color.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.9),
                      width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: compact ? 44 : 54,
                      height: compact ? 44 : 54,
                      decoration: const BoxDecoration(
                          color: Colors.white, shape: BoxShape.circle),
                      child: Icon(Icons.play_arrow_rounded,
                          size: compact ? 26 : 32, color: AppColors.forest),
                    ),
                    SizedBox(width: compact ? 12 : 16),
                    Text('Explore Our Home',
                        style: GoogleFonts.inter(
                            fontSize: compact ? 15 : 17,
                            fontWeight: FontWeight.w600,
                            color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// The photo's lower edge sweeps in a soft wave instead of a straight cut.
class _HeroCurve extends CustomClipper<Path> {
  const _HeroCurve();

  @override
  Path getClip(Size size) {
    final w = size.width, h = size.height;
    return Path()
      ..lineTo(w, 0)
      ..lineTo(w, h - 64)
      ..cubicTo(w * 0.78, h - 8, w * 0.55, h + 4, w * 0.36, h - 26)
      ..cubicTo(w * 0.2, h - 50, w * 0.08, h - 30, 0, h - 12)
      ..close();
  }

  @override
  bool shouldReclip(_HeroCurve oldClipper) => false;
}

class _RoundButton extends StatelessWidget {
  const _RoundButton(
      {super.key,
      required this.child,
      required this.onTap,
      required this.semanticLabel});

  final Widget child;
  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

// ------------------------------------------------------------------ Stats

class _StatsCard extends StatelessWidget {
  const _StatsCard(
      {required this.stats, required this.onDetails, this.compact = false});

  final List<TabletStat> stats;
  final VoidCallback onDetails;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.14),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0)
              Container(
                  width: 1,
                  height: 48,
                  color: AppColors.forest.withValues(alpha: 0.12)),
            Expanded(child: _Stat(stat: stats[i], compact: compact)),
          ],
          Container(
              width: 1,
              height: 48,
              color: AppColors.forest.withValues(alpha: 0.12)),
          if (compact)
            IconButton(
              tooltip: 'View details',
              onPressed: onDetails,
              color: AppColors.forest,
              icon: const Icon(Icons.arrow_forward_rounded, size: 22),
            )
          else
          TextButton(
            onPressed: onDetails,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.forest,
              minimumSize: const Size(44, 48),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('View details',
                    style: GoogleFonts.inter(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 19),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.stat, this.compact = false});

  final TabletStat stat;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = stat;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: s.onTap,
        borderRadius: BorderRadius.circular(20),
        child: Semantics(
          button: s.onTap != null,
          label: '${s.value} ${s.label}${s.note == null ? '' : ', ${s.note}'}',
          excludeSemantics: true,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(s.icon, size: compact ? 26 : 34, color: AppColors.forest),
                SizedBox(width: compact ? 8 : 14),
                Flexible(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(s.value,
                            style: AppTypography.figure(compact ? 27 : 32,
                                weight: FontWeight.w700, height: 1.05)),
                      ),
                      const SizedBox(height: 2),
                      Text(s.note == null ? s.label : '${s.label} · ${s.note}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                              fontSize: compact ? 12.5 : 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary)),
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

// ---------------------------------------------------------------- Moments

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(
      {required this.title, required this.action, required this.onAction});

  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.serif(26)),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.forest,
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(action,
                  style: GoogleFonts.inter(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, size: 19),
            ],
          ),
        ),
      ],
    );
  }
}

class _MomentsSection extends StatelessWidget {
  const _MomentsSection({
    required this.moments,
    required this.tileHeight,
    required this.onGallery,
    required this.onMoment,
  });

  final List<Moment> moments;
  final double tileHeight;
  final VoidCallback onGallery;
  final ValueChanged<Moment> onMoment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
            title: 'Our Moments', action: 'View gallery', onAction: onGallery),
        const SizedBox(height: 12),
        SizedBox(
          height: tileHeight,
          child: Row(
            children: [
              for (var i = 0; i < moments.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                    child: _MomentTile(
                        moment: moments[i],
                        onTap: () => onMoment(moments[i]))),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MomentTile extends StatelessWidget {
  const _MomentTile({required this.moment, required this.onTap});

  final Moment moment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = moment;
    return Pressable(
      onTap: onTap,
      semanticLabel: m.label,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.12),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              NetImage(m.imageUrl!, alignment: m.imageAlignment),
              if (m.kind == MomentKind.videos)
                Center(
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.play_arrow_rounded,
                        size: 30, color: AppColors.forest),
                  ),
                )
              else if (m.kind == MomentKind.events)
                Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: SideNav.color.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.gold, width: 1.2),
                    ),
                    child: Text('Celebrations',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.serif(16,
                            color: AppColors.sun, weight: FontWeight.w600)),
                  ),
                )
              else ...[
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x8C000000)],
                      stops: [0.55, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: Text(m.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ Event

class _EventSection extends StatelessWidget {
  const _EventSection({
    required this.event,
    required this.height,
    required this.onTap,
    required this.onAll,
  });

  final HouseEvent? event;
  final double height;
  final VoidCallback onTap;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final event = this.event;
    if (event == null) return _empty(context);
    final now = DateTime.now();
    final d = event.startsAt;
    final month = Formatters.monthsShort[d.month - 1];
    final day = Formatters.weekdaysShort[d.weekday - 1];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
            title: 'Upcoming Events', action: 'View all', onAction: onAll),
        const SizedBox(height: 12),
        Pressable(
          onTap: onTap,
          pressedScale: 0.99,
          semanticLabel:
              '${event.title}, ${Formatters.longDate(d)}, ${event.timeLabel}, ${event.place}. ${eventWhen(event, now)}. View details',
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.forest.withValues(alpha: 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FractionallySizedBox(
                  alignment: Alignment.centerRight,
                  widthFactor: 0.42,
                  child: NetImage(event.kind.image),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        AppColors.card,
                        AppColors.card,
                        Color(0x00FCFAF5),
                      ],
                      stops: [0.0, 0.58, 0.9],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      // Scales down rather than spilling if the card is short.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                        width: 70,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6E7CC),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(month,
                                style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.goldDeep)),
                            Text('${d.day}'.padLeft(2, '0'),
                                style: AppTypography.figure(32, height: 1.1)),
                            Text(day,
                                style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.goldDeep)),
                          ],
                        ),
                      ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(event.title,
                                maxLines: height < 150 ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.charcoal)),
                            const SizedBox(height: 8),
                            _IconLine(
                                icon: Icons.schedule_rounded,
                                text: event.timeLabel),
                            if (event.place.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              _IconLine(
                                  icon: Icons.location_on_outlined,
                                  text: event.place),
                            ],

                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Nothing planned yet: an invitation to plan, not a blank space.
  Widget _empty(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(
              title: 'Upcoming Events', action: 'View all', onAction: onAll),
          const SizedBox(height: 12),
          Pressable(
            onTap: onAll,
            pressedScale: 0.99,
            semanticLabel: 'No events planned. Plan one',
            child: Container(
              height: height,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.hairline, width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                        color: AppColors.sand, shape: BoxShape.circle),
                    child: const Icon(Icons.celebration_outlined,
                        size: 30, color: AppColors.goldDeep),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Nothing planned yet',
                            style: GoogleFonts.inter(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.charcoal)),
                        const SizedBox(height: 4),
                        Text(
                            'Plan the next celebration, medical camp or visit — with a checklist for the team.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                                fontSize: 13.5, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
        ],
      );
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.charcoal),
        const SizedBox(width: 7),
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.charcoal)),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- Update

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({required this.update, required this.onTap});

  final HouseUpdate update;
  final ValueChanged<HouseUpdate> onTap;

  @override
  Widget build(BuildContext context) {
    final u = update;
    return Pressable(
      onTap: () => onTap(u),
      pressedScale: 0.99,
      semanticLabel: 'Latest update: ${u.title}. ${u.body}. Read more',
      child: Container(
        height: 86,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (u.imageUrl != null)
              FractionallySizedBox(
                alignment: Alignment.centerRight,
                widthFactor: 0.34,
                child: NetImage(u.imageUrl!),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    AppColors.card,
                    AppColors.card,
                    Color(0xB3FCFAF5),
                    Color(0x66FCFAF5),
                  ],
                  stops: [0.0, 0.66, 0.8, 1.0],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Row(
                children: [
                  const Icon(Icons.campaign_rounded,
                      size: 34, color: AppColors.gold),
                  const SizedBox(width: 18),
                  Container(width: 2, height: 40, color: AppColors.gold),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Latest Updates',
                            style: GoogleFonts.inter(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.charcoal)),
                        const SizedBox(height: 3),
                        Text('${u.title} — ${u.body}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                                fontSize: 14,
                                color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Read more',
                            style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.forest)),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded,
                            size: 18, color: AppColors.forest),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
