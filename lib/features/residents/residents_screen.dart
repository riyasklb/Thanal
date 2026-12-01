import 'package:flutter/material.dart';

import '../../core/utils/name_match.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../../state/residents_store.dart';
import '../admission/admission_screen.dart';
import '../alerts/alert_card.dart';
import '../alerts/alerts_screen.dart';
import '../birthdays/birthdays_screen.dart';
import '../rooms/rooms_screen.dart';
import '../visitors/visitors_screen.dart';
import 'resident_profile_screen.dart';
import 'widgets/resident_tile.dart';

enum _Filter {
  all('All', null),
  attention('Needs attention', Icons.auto_awesome_rounded),
  visiting('Visitor here', Icons.people_alt_outlined),
  birthdays('Birthdays', Icons.cake_outlined),
  away('Away', Icons.local_hospital_outlined),
  former('Former residents', Icons.history_rounded);

  const _Filter(this.label, this.icon);

  final String label;
  final IconData? icon;
}

/// Residents — AI alerts, birthdays, smart filters and a searchable list.
class ResidentsScreen extends StatefulWidget {
  const ResidentsScreen({super.key});

  @override
  State<ResidentsScreen> createState() => _ResidentsScreenState();
}

class _ResidentsScreenState extends State<ResidentsScreen> {
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;

  /// Front office sees who's here, not health alerts.
  bool _health = true;
  CareType? _care;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Tablet two-pane: the resident open on the right.
  String? _selectedId;
  bool _split = false;

  void _open(Resident r) {
    if (_split) {
      setState(() => _selectedId = r.id);
    } else {
      ResidentProfileScreen.open(context, r.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final health = _health = AppScope.of(context).auth.role.seesHealth;
    final store = AppScope.of(context).store;
    final now = DateTime.now();
    final q = _search.text.trim().toLowerCase();
    final alerts = store.alerts;
    AiAlert? topAlert(Resident r) {
      for (final a in alerts) {
        if (a.residentId == r.id) return a;
      }
      return null;
    }

    final results =
        (_filter == _Filter.former ? store.former : store.items).where((r) {
      if (_care != null && r.careType != _care) return false;
      if (q.isNotEmpty &&
          !r.fullName.toLowerCase().contains(q) &&
          !r.id.toLowerCase().contains(q) &&
          !r.room.toLowerCase().contains(q) &&
          // Other spellings of the name ("Kunhikrishnan").
          !NameMatch.like(q, r.fullName)) {
        return false;
      }
      return switch (_filter) {
        _Filter.all => true,
        _Filter.attention => alerts.any((a) =>
            a.residentId == r.id && a.severity.rank <= AlertSeverity.medium.rank),
        _Filter.visiting => r.activeVisit != null,
        _Filter.birthdays => r.daysToBirthday(now) <= 30,
        _Filter.away => r.status != ResidentStatus.present,
        _Filter.former => true,
      };
    }).toList()
      ..sort((a, b) {
        if (_filter == _Filter.birthdays) {
          return a.daysToBirthday(now).compareTo(b.daysToBirthday(now));
        }
        if (_filter == _Filter.attention) {
          return (topAlert(a)?.severity.rank ?? 9)
              .compareTo(topAlert(b)?.severity.rank ?? 9);
        }
        return a.fullName.compareTo(b.fullName);
      });

    final grouped = _filter == _Filter.all && _care == null && q.isEmpty;
    final groups = <CareType, List<Resident>>{
      for (final t in CareType.values)
        if (results.any((r) => r.careType == t))
          t: results.where((r) => r.careType == t).toList(),
    };
    final birthdays = store.upcomingBirthdays(14);

    final width = MediaQuery.sizeOf(context).width;
    final split = _split = Breakpoints.useSidebar(context) &&
        SplitPane.fits(width - 140);
    if (split) {
      // Keep a resident open: the chosen one if still listed, else the first.
      final ids = results.map((r) => r.id).toSet();
      if (_selectedId == null || !ids.contains(_selectedId)) {
        _selectedId = results.isEmpty ? null : results.first.id;
      }
      final listPane = _listPane(context, store, health, results, grouped,
          groups, birthdays, topAlert);
      return SplitPane(
        list: listPane,
        detailKey: ValueKey(_selectedId ?? 'none'),
        detail: _selectedId == null
            ? SplitPlaceholder(
                icon: Icons.people_alt_rounded,
                title: store.items.isEmpty
                    ? 'No residents yet'
                    : 'Choose a resident',
                message: store.items.isEmpty
                    ? 'Once someone is admitted, their profile opens here.'
                    : 'Tap a name on the left to see their care, visitors and timeline here.',
              )
            : ResidentProfileScreen(
                key: ValueKey(_selectedId),
                residentId: _selectedId!,
                embedded: true,
              ),
      );
    }
    return _listPane(context, store, health, results, grouped, groups,
        birthdays, topAlert);
  }

  Widget _listPane(
    BuildContext context,
    ResidentsStore store,
    bool health,
    List<Resident> results,
    bool grouped,
    Map<CareType, List<Resident>> groups,
    List<Resident> birthdays,
    AiAlert? Function(Resident) topAlert,
  ) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: store.load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, 12, AppSpacing.md, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text('Residents',
                                style: AppTypography.serif(30, height: 1.1)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                              store.loaded
                                  ? '${store.items.length} ${store.items.length == 1 ? 'person' : 'people'} in our care'
                                  : 'Loading records…',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 13)),
                        ],
                      ),
                    ),
                    _HeaderButton(
                      key: const ValueKey('residents-rooms'),
                      icon: Icons.bedroom_parent_outlined,
                      label: 'Rooms & beds',
                      badge: AppScope.of(context).beds.needsBed.length,
                      onTap: () => RoomsScreen.open(context),
                    ),
                    const SizedBox(width: 8),
                    _HeaderButton(
                      icon: Icons.badge_outlined,
                      label: 'Visitors',
                      badge: store.visitsInProgress.length +
                          AppScope.of(context).guests.inHouse.length,
                      onTap: () => VisitorsScreen.open(context),
                    ),
                    if (AppScope.of(context).auth.role.canAdmit) ...[
                      const SizedBox(width: 8),
                      _HeaderButton(
                        key: const ValueKey('residents-admit'),
                        icon: Icons.person_add_alt_outlined,
                        label: 'New admission',
                        filled: true,
                        onTap: () => AdmissionScreen.open(context),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            if (!store.loaded && store.error == null)
              const SliverToBoxAdapter(child: _ListSkeleton())
            else if (store.error != null && !store.loaded)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Couldn’t load residents',
                  message: '${store.error}',
                  actionLabel: 'Try again',
                  onAction: store.load,
                ),
              )
            else if (store.items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.groups_outlined,
                  title: 'No residents yet',
                  message: AppScope.of(context).auth.role.canAdmit
                      ? 'Admit the first person and they will appear here for the whole team.'
                      : 'Residents appear here once the care team admits them.',
                  actionLabel: AppScope.of(context).auth.role.canAdmit
                      ? 'New admission'
                      : null,
                  onAction: AppScope.of(context).auth.role.canAdmit
                      ? () => AdmissionScreen.open(context)
                      : null,
                ),
              )
            else ...[
              // AI alerts (health — not for the front desk)
              if (health)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter, 18, AppSpacing.gutter, 0),
                  child: AlertsBanner(
                      onTap: () => AlertsScreen.open(context)),
                ),
              ),

              // Birthdays strip
              if (birthdays.isNotEmpty)
                SliverToBoxAdapter(
                  child: _BirthdayStrip(residents: birthdays, onOpen: _open),
                ),

              // Search
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter, 18, AppSpacing.gutter, 0),
                  child: _SearchField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ),

              // Smart filters
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 56,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.gutter, 10, AppSpacing.gutter, 4),
                    children: [
                      for (final f in _Filter.values)
                        if (health || f != _Filter.attention)
                        _Chip(
                          label: f.label,
                          icon: f.icon,
                          selected: _filter == f && _care == null,
                          onTap: () => setState(() {
                            _filter = f;
                            _care = null;
                          }),
                        ),
                      for (final c in CareType.values)
                        _Chip(
                          label: c.label,
                          icon: c.icon,
                          selected: _care == c,
                          onTap: () => setState(() {
                            _care = _care == c ? null : c;
                            _filter = _Filter.all;
                          }),
                        ),
                    ],
                  ),
                ),
              ),

              if (results.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.only(
                        bottom: FloatingNavBar.occupiedHeight(context)),
                    child: _filter == _Filter.former &&
                            _search.text.trim().isEmpty
                        ? EmptyState(
                            icon: Icons.history_rounded,
                            title: 'No former residents',
                            message:
                                'When someone leaves the home, their full record is kept here.',
                            actionLabel: 'Show everyone',
                            onAction: () =>
                                setState(() => _filter = _Filter.all),
                          )
                        : EmptyState(
                      icon: Icons.person_search_outlined,
                      title: 'No residents found',
                      message: 'Try another name, ID or room, or clear filters.',
                      actionLabel: 'Clear filters',
                      onAction: () => setState(() {
                        _search.clear();
                        _care = null;
                        _filter = _Filter.all;
                      }),
                    ),
                  ),
                )
              else if (grouped)
                for (final entry in groups.entries) ...[
                  SliverToBoxAdapter(
                    child: _GroupHeader(
                        title: entry.key.label, count: entry.value.length),
                  ),
                  _list(entry.value, topAlert),
                ]
              else
                _list(results, topAlert),
            ],
            SliverToBoxAdapter(
              child: SizedBox(height: FloatingNavBar.occupiedHeight(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(List<Resident> list, AiAlert? Function(Resident) topAlert) =>
      SliverPadding(
        padding: AppSpacing.pagePadding,
        sliver: SliverList.separated(
          itemCount: list.length,
          separatorBuilder: (_, _) => const Divider(indent: 66),
          itemBuilder: (context, i) {
            final tile = ResidentTile(
              resident: list[i],
              topAlert: _health ? topAlert(list[i]) : null,
              showHealth: _health,
              onTap: () => _open(list[i]),
            );
            return _split
                ? SelectedRow(
                    selected: list[i].id == _selectedId, child: tile)
                : tile;
          },
        ),
      );
}

class _BirthdayStrip extends StatelessWidget {
  const _BirthdayStrip({required this.residents, required this.onOpen});

  final List<Resident> residents;
  final ValueChanged<Resident> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 22, 8, 6),
          child: Row(
            children: [
              const Icon(Icons.cake_outlined, size: 18, color: AppColors.goldDeep),
              const SizedBox(width: 6),
              Expanded(
                  child: Text('Upcoming birthdays',
                      style: AppTypography.serif(18))),
              TextButton(
                onPressed: () => BirthdaysScreen.open(context),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.forest,
                    textStyle: text.labelLarge?.copyWith(fontSize: 13.5)),
                child: const Text('See all'),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: AppSpacing.pagePadding,
            itemCount: residents.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              final r = residents[i];
              final d = r.daysToBirthday(now);
              return Pressable(
                onTap: () => onOpen(r),
                semanticLabel:
                    '${r.displayName}, birthday ${d == 0 ? 'today' : 'in $d days'}',
                child: SizedBox(
                  width: 70,
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: d == 0
                                  ? const SweepGradient(colors: [
                                      AppColors.gold,
                                      AppColors.sun,
                                      AppColors.attention,
                                      AppColors.gold,
                                    ])
                                  : null,
                              border: d == 0
                                  ? null
                                  : Border.all(color: AppColors.hairline, width: 1.5),
                            ),
                            child: ResidentAvatar(resident: r, size: 56),
                          ),
                          if (d == 0)
                            const Positioned(
                              right: -2,
                              bottom: -2,
                              child: Text('🎂', style: TextStyle(fontSize: 18)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(r.firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium?.copyWith(fontSize: 12)),
                      Text(
                        d == 0 ? 'Today' : d == 1 ? 'Tomorrow' : 'in $d days',
                        style: text.bodySmall?.copyWith(
                            fontSize: 11,
                            color: d == 0 ? AppColors.goldDeep : null,
                            fontWeight: d == 0 ? FontWeight.w700 : null),
                      ),
                    ],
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

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      key: ValueKey('header-$label'),
      onTap: onTap,
      semanticLabel: badge > 0 ? '$label, $badge visiting now' : label,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: filled ? AppColors.forest : AppColors.cream,
              shape: BoxShape.circle,
            ),
            child: Icon(icon,
                size: 21, color: filled ? AppColors.gold : AppColors.charcoal),
          ),
          if (badge > 0)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF3DBE6B),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.ivory, width: 1.5),
                ),
                child: Text('$badge',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.white, fontSize: 10, letterSpacing: 0)),
              ),
            ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: text.bodyLarge?.copyWith(color: AppColors.charcoal, fontSize: 15),
      decoration: InputDecoration(
        hintText: 'Search name, ID or room',
        hintStyle: text.bodyLarge?.copyWith(fontSize: 15),
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.muted),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        filled: true,
        fillColor: AppColors.cream,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: selected,
        child: Pressable(
          onTap: onTap,
          semanticLabel: '$label filter',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 13),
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
                      size: 15,
                      color: selected ? AppColors.gold : AppColors.muted),
                  const SizedBox(width: 5),
                ],
                Text(label,
                    style: text.labelLarge?.copyWith(
                        fontSize: 13,
                        color: selected ? AppColors.ivory : AppColors.charcoal)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 0),
      child: Row(
        children: [
          Expanded(child: Text(title.toUpperCase(), style: text.labelSmall)),
          Text('$count', style: text.bodySmall),
        ],
      ),
    );
  }
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 18, AppSpacing.gutter, 0),
        child: Column(
          children: [
            const SkeletonBox(height: 72, radius: 22),
            const SizedBox(height: 22),
            for (var i = 0; i < 6; i++)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    SkeletonBox.circle(size: 52),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 150, height: 14),
                          SizedBox(height: 8),
                          SkeletonBox(width: 110, height: 11),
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
