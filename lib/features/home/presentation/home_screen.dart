import 'package:flutter/material.dart';
import '../../search/global_search_screen.dart';

import '../../../core/widgets/throttled_network_image.dart';

import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../data/care_repository.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../shift_notices.dart';
import '../../donors/donors_screen.dart';
import '../../events/event_detail.dart';
import '../../events/events_screen.dart';
import '../../gallery/gallery_screen.dart';
import '../../updates/updates_screen.dart';
import '../../medication/medication_round_screen.dart';
import '../../video/video_screen.dart';
import '../../visitors/visitors_screen.dart';
import 'home_tablet.dart';
import 'widgets/attention_list.dart';
import 'widgets/event_card.dart';
import 'widgets/home_header.dart';
import 'widgets/home_hero.dart';
import 'widgets/home_skeleton.dart';
import 'widgets/house_stats_card.dart';
import 'widgets/moments_row.dart';
import 'widgets/serif_section_header.dart';
import 'widgets/updates_list.dart';
import '../../chat/chats_screen.dart';

/// Home — a warm, editorial welcome to Gandhibhavan.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenResidents,
    required this.onOpenResident,
    required this.onOpenProfile,
  });

  final VoidCallback onOpenResidents;
  final ValueChanged<String> onOpenResident;
  final VoidCallback onOpenProfile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<void>? _loading;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loading ??= AppScope.read(context).repository.warmUp();
  }

  Future<void> _refresh() async {
    final next = AppScope.read(context).repository.warmUp();
    setState(() => _loading = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loading,
      builder: (context, snapshot) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        child: snapshot.connectionState != ConnectionState.done
            ? const HomeSkeleton(key: ValueKey('loading'))
            : _HomeContent(
                key: const ValueKey('content'),
                onRefresh: _refresh,
                widget: widget,
              ),
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    super.key,
    required this.onRefresh,
    required this.widget,
  });

  final Future<void> Function() onRefresh;
  final HomeScreen widget;

  void _playOurHome(BuildContext context) => VideoScreen.open(
        context,
        title: 'Our Home',
        subtitle: 'Gandhi Bhavan · Facebook',
        facebookUrl: CareRepository.ourHomeVideoUrl,
      );

  void _openAttention(BuildContext context, List<AttentionItem> _) {
    void go(BuildContext sheet, AttentionItem item) {
      Navigator.pop(sheet);
      if (item.open case final open?) {
        open(context);
      } else if (item.residentId != null) {
        widget.onOpenResident(item.residentId!);
      } else if (item.action == AttentionAction.medicationRound) {
        MedicationRoundScreen.open(context);
      } else {
        showSoon(context, item.title);
      }
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
      ),
      builder: (sheet) {
        // Rebuilt from live records, so it updates while open.
        final items = shiftNotices(AppScope.of(sheet), DateTime.now());
        final now = [for (final i in items) if (i.urgency != Urgency.upcoming) i];
        final later = [for (final i in items) if (i.urgency == Urgency.upcoming) i];
        final text = Theme.of(sheet).textTheme;
        Widget label(String t) => Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 8),
              child: Text(t.toUpperCase(),
                  style: text.labelSmall?.copyWith(color: AppColors.goldDeep)),
            );
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheet).height * 0.85),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.gutter, 0, AppSpacing.gutter, 4),
                    child: Text('Needs your attention',
                        style: AppTypography.serif(24)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutter),
                    child: Text(
                        items.isEmpty
                            ? 'Nothing for you right now'
                            : [
                                if (now.isNotEmpty) '${now.length} need${now.length == 1 ? 's' : ''} you now',
                                if (later.isNotEmpty) '${later.length} coming up',
                              ].join(' · '),
                        style: text.bodyMedium),
                  ),
                  if (items.isEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    AttentionList(items: const [], onTap: (_) {}),
                  ],
                  if (now.isNotEmpty) ...[
                    label('Needs doing now'),
                    AttentionList(items: now, onTap: (i) => go(sheet, i)),
                  ],
                  if (later.isNotEmpty) ...[
                    label('Coming up'),
                    AttentionList(items: later, onTap: (i) => go(sheet, i)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final me = app.auth.current;
    final firstName = me == null ? 'there' : app.callMe;
    final ImageProvider? photo =
        me?.photoUrl == null ? null : ThrottledNetworkImage(me!.photoUrl!);
    // House name from settings; the numbers come from the real register.
    const base = CareRepository.house;
    final house = HouseInfo(
      name: base.name,
      place: base.place,
      residents: app.store.items.length,
      capacity: base.capacity,
      staffOnDuty: base.staffOnDuty,
      inHospital: app.store.count(ResidentStatus.hospital),
      onLeave: app.store.count(ResidentStatus.leave),
    );
    final topInset = MediaQuery.paddingOf(context).top;
    // Built from the live records, for this person's role.
    final attention = shiftNotices(app, DateTime.now());
    final unread = noticeCount(attention);

    if (Breakpoints.useSidebar(context)) {
      final role = app.auth.role;
      final now = DateTime.now();
      final away = [
        if (house.inHospital > 0) '${house.inHospital} in hospital',
        if (house.onLeave > 0) '${house.onLeave} on leave',
      ];
      return TabletHome(
        houseName: house.name,
        place: house.place,
        firstName: firstName,
        photo: photo,
        unreadCount: unread,
        heroImage: CareRepository.heroImageUrl,
        stats: [
          TabletStat(
            value: Formatters.number(house.residents),
            label: 'Residents',
            note: away.isEmpty ? null : away.join(' · '),
            icon: Icons.people_alt_rounded,
            onTap: widget.onOpenResidents,
          ),
          TabletStat(
            value: app.staff.loaded ? Formatters.number(app.staff.total) : '–',
            label: 'Staff',
            icon: Icons.groups_rounded,
          ),
          if (role.seesDonations)
            TabletStat(
              // ₹1.02 Cr, not ₹1,01,50,000 — this month only.
              value: Formatters.inrShort(app.guests.receivedThisMonth(now)),
              label: 'Donations · ${Formatters.month(now)}',
              icon: Icons.favorite_rounded,
              onTap: () => DonorsScreen.open(context),
            ),
          if (role.seesVisitors)
            TabletStat(
              value: '${app.guests.peopleInHouse + app.store.visitsInProgress.length}',
              label: 'Visitors now',
              icon: Icons.how_to_reg_rounded,
              onTap: () => VisitorsScreen.open(context),
            ),
        ],
        moments: CareRepository.moments,
        event: app.events.next(),
        update: app.updates.latest,
        onRefresh: onRefresh,
        onNotifications: () => _openAttention(context, attention),
        onProfile: widget.onOpenProfile,
        onPlay: () => _playOurHome(context),
        onDetails: widget.onOpenResidents,
        onGallery: () => GalleryScreen.open(context),
        onMoment: (m) => switch (m.kind) {
          MomentKind.videos => _playOurHome(context),
          MomentKind.events =>
            GalleryScreen.open(context, category: GalleryCategory.celebrations),
          MomentKind.homes =>
            GalleryScreen.open(context, category: GalleryCategory.team),
          _ => GalleryScreen.open(context),
        },
        onEvent: () => EventsScreen.open(context, eventId: app.events.next()?.id),
        onAllEvents: () => EventsScreen.open(context),
        onUpdate: (u) => showUpdate(context, u),
      );
    }

    var order = 0;
    Widget reveal(Widget child) => FadeSlideIn(
          delay: Duration(milliseconds: 60 * order++),
          child: child,
        );

    final sections = <Widget>[
      reveal(HomeHero(
        header: HomeHeader(
          userName: firstName,
          houseName: house.name,
          place: house.place,
          unreadCount: unread,
          photo: photo,
          onNotifications: () => _openAttention(context, attention),
          onSearch: AppScope.of(context).auth.role.searchesPeople
              ? () => GlobalSearchScreen.open(context)
              : null,
          onProfile: widget.onOpenProfile,
          onChats: () => ChatsScreen.open(context),
          chatUnread: AppScope.of(context).chat.unreadChats,
        ),
        userName: firstName,
        imageUrl: CareRepository.heroImageUrl,
        onPlay: () => _playOurHome(context),
      )),
      reveal(HouseStatsCard(
        house: house,
        onTap: widget.onOpenResidents,
        staffCount: app.staff.loaded ? app.staff.total : null,
        middle: app.auth.role.seesDonations
            ? HouseFigure(
                value: Formatters.inrShort(
                    app.guests.receivedThisMonth(DateTime.now())),
                label: 'Donations · ${Formatters.month(DateTime.now())}',
                icon: Icons.volunteer_activism_outlined,
                onTap: () => DonorsScreen.open(context),
              )
            : app.auth.role.seesVisitors
                ? HouseFigure(
                    value:
                        '${app.guests.peopleInHouse + app.store.visitsInProgress.length}',
                    label: 'Visitors now',
                    icon: Icons.how_to_reg_outlined,
                    onTap: () => VisitorsScreen.open(context),
                  )
                : null,
      )),
      const SizedBox(height: 32),
      reveal(SerifSectionHeader(
        title: 'Our Moments',
        subtitle: 'Life at Gandhibhavan',
        actionLabel: 'View Gallery',
        onAction: () => GalleryScreen.open(context),
      )),
      const SizedBox(height: 14),
      reveal(MomentsRow(
        moments: CareRepository.moments,
        onTap: (m) => switch (m.kind) {
          MomentKind.videos => _playOurHome(context),
          MomentKind.events =>
            GalleryScreen.open(context, category: GalleryCategory.celebrations),
          MomentKind.homes =>
            GalleryScreen.open(context, category: GalleryCategory.team),
          _ => GalleryScreen.open(context),
        },
      )),
      const SizedBox(height: 32),
      reveal(SerifSectionHeader(
        title: 'Upcoming Events',
        subtitle: _comingUp(app.events.upcoming().length),
        actionLabel: 'View all',
        onAction: () => EventsScreen.open(context),
      )),
      const SizedBox(height: 14),
      reveal(EventCard(
        event: app.events.next(),
        onTap: () {
          final next = app.events.next();
          next == null
              ? EventsScreen.open(context)
              : EventDetail.open(context, next.id);
        },
      )),
      const SizedBox(height: 32),
      reveal(SerifSectionHeader(
        title: 'Latest Updates',
        actionLabel: 'See All',
        onAction: () => UpdatesScreen.open(context),
      )),
      const SizedBox(height: 14),
      // Same two cards as before — now the latest real updates.
      reveal(UpdatesList(
        updates: app.updates.updates.take(2).toList(),
        onTap: (u) => showUpdate(context, u),
      )),
      SizedBox(height: FloatingNavBar.occupiedHeight(context)),
    ];

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: onRefresh,
          color: AppColors.primary,
          backgroundColor: AppColors.surface,
          edgeOffset: topInset,
          child: ListView(
            padding: EdgeInsets.only(top: topInset),
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            children: sections,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topInset,
          child: const ColoredBox(color: AppColors.ivory),
        ),
      ],
    );
  }
}

/// "3 coming up" under the Upcoming Events title. None → no subtitle (the
/// card itself already says "Nothing planned yet").
String? _comingUp(int n) => switch (n) {
      0 => null,
      1 => '1 coming up',
      _ => '$n coming up',
    };
