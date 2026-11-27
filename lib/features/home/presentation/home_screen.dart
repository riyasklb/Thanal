import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/care_repository.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../admission/admission_screen.dart';
import '../../medication/medication_round_screen.dart';
import 'widgets/attention_list.dart';
import 'widgets/hero_section.dart';
import 'widgets/home_header.dart';
import 'widgets/home_skeleton.dart';
import 'widgets/homes_carousel.dart';
import 'widgets/impact_overview.dart';
import 'widgets/quick_actions.dart';
import 'widgets/recent_activity.dart';
import 'widgets/today_schedule.dart';

/// Today — the operational home for staff across all Gandhibhavan homes.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenResidents,
    required this.onOpenResident,
    required this.onOpenSchedule,
    required this.onOpenProfile,
  });

  final VoidCallback onOpenResidents;
  final ValueChanged<String> onOpenResident;
  final VoidCallback onOpenSchedule;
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
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          child: loading
              ? const HomeSkeleton(key: ValueKey('loading'))
              : _TodayContent(
                  key: const ValueKey('content'),
                  onRefresh: _refresh,
                  widget: widget,
                ),
        );
      },
    );
  }
}

class _TodayContent extends StatelessWidget {
  const _TodayContent({
    super.key,
    required this.onRefresh,
    required this.widget,
  });

  final Future<void> Function() onRefresh;
  final HomeScreen widget;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final repo = state.repository;
    final homeId = state.homeId;
    final topInset = MediaQuery.paddingOf(context).top;

    bool inScope(String? id) => homeId == null || id == null || id == homeId;

    final homes = homeId == null
        ? CareRepository.homes
        : [CareRepository.homeById(homeId)];
    final residents = homes.fold<int>(0, (s, h) => s + h.residents);
    final present = homes.fold<int>(0, (s, h) => s + h.present);
    final away = residents - present;
    final staff = homes.fold<int>(0, (s, h) => s + h.staffOnDuty);
    final attention = repo.attention().where((a) => inScope(a.homeId)).toList();
    final schedule =
        repo.todaySchedule().where((e) => inScope(e.homeId)).toList();
    final activity =
        repo.recentActivity().where((a) => inScope(a.homeId)).toList();

    var order = 0;
    Widget reveal(Widget child) => FadeSlideIn(
          delay: Duration(milliseconds: 50 * order++),
          child: child,
        );

    void openAttention(AttentionItem item) {
      if (item.residentId != null) {
        widget.onOpenResident(item.residentId!);
      } else if (item.action == AttentionAction.medicationRound) {
        MedicationRoundScreen.open(context);
      } else {
        showSoon(context, item.title);
      }
    }

    final sections = <Widget>[
      reveal(HomeHeader(
        userName: 'Admin',
        organization: CareRepository.organization,
        organizationLine: CareRepository.organizationLine,
        unreadCount: attention.length,
        onNotifications: () => showSoon(context, 'Notifications'),
        onProfile: widget.onOpenProfile,
      )),
      const SizedBox(height: AppSpacing.xl),
      reveal(HeroSection(
        caption: '$present residents safe at home today',
      )),
      const SizedBox(height: AppSpacing.section),
      reveal(CensusOverview(
        eyebrow: homeId == null ? 'Across all homes' : homes.first.shortName,
        trailing: 'Live',
        figures: [
          CensusFigure(residents, 'Residents\nin care',
              Icons.favorite_border_rounded),
          CensusFigure(away, 'In hospital\nor on leave',
              Icons.local_hospital_outlined),
          CensusFigure(staff, 'Staff\non duty', Icons.badge_outlined),
        ],
      )),
      const SizedBox(height: AppSpacing.section),
      reveal(SectionHeader(
        title: 'Needs attention',
        subtitle: attention.isEmpty
            ? null
            : '${attention.length} items for your shift',
        actionLabel: attention.isEmpty ? null : 'View all',
        onAction: () => showSoon(context, 'Alerts'),
      )),
      const SizedBox(height: AppSpacing.md),
      reveal(AttentionList(items: attention, onTap: openAttention)),
      const SizedBox(height: AppSpacing.section),
      reveal(const SectionHeader(title: 'Quick actions')),
      const SizedBox(height: AppSpacing.md),
      reveal(QuickActions(actions: [
        QuickAction(
          label: 'New Admission',
          caption: state.admissionDraft == null
              ? 'Register a resident'
              : 'Continue saved draft',
          icon: Icons.person_add_alt_outlined,
          emphasis: true,
          onTap: () => AdmissionScreen.open(context),
        ),
        QuickAction(
          label: 'Medication Round',
          caption: 'Mark doses given',
          icon: Icons.medication_outlined,
          onTap: () => MedicationRoundScreen.open(context),
        ),
        QuickAction(
          label: 'Roll Call',
          caption: 'Daily headcount',
          icon: Icons.fact_check_outlined,
          onTap: () => showSoon(context, 'Roll call'),
        ),
        QuickAction(
          label: 'Visitor Check-in',
          caption: 'Verify & log a visit',
          icon: Icons.how_to_reg_outlined,
          onTap: () => showSoon(context, 'Visitor check-in'),
        ),
      ])),
      if (homeId == null) ...[
        const SizedBox(height: AppSpacing.section),
        reveal(SectionHeader(
          title: 'Our homes',
          subtitle: '${CareRepository.homes.length} homes on the Pathanapuram campus',
          actionLabel: 'Residents',
          onAction: widget.onOpenResidents,
        )),
        const SizedBox(height: AppSpacing.md),
        reveal(HomesCarousel(
          homes: CareRepository.homes,
          onHomeTap: (h) {
            state.selectHome(h.id);
            widget.onOpenResidents();
          },
        )),
      ],
      const SizedBox(height: AppSpacing.section),
      reveal(SectionHeader(
        title: 'Today',
        subtitle: 'Appointments, visits & activities',
        actionLabel: 'Schedule',
        onAction: widget.onOpenSchedule,
      )),
      const SizedBox(height: AppSpacing.xxs),
      reveal(TodaySchedule(events: schedule)),
      if (activity.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.xxl),
        reveal(const SectionHeader(title: 'Recent activity')),
        const SizedBox(height: AppSpacing.md),
        reveal(RecentActivity(items: activity)),
      ],
      SizedBox(height: FloatingNavBar.occupiedHeight(context) + AppSpacing.md),
    ];

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: onRefresh,
          color: AppColors.primary,
          backgroundColor: AppColors.surface,
          edgeOffset: topInset,
          child: ListView(
            padding: EdgeInsets.only(top: topInset + AppSpacing.xs),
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
