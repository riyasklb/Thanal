import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/feedback.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../core/widgets/pressable.dart';
import '../../data/care_repository.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../admission/admission_screen.dart';
import '../shared/home_switcher.dart';
import 'resident_profile_screen.dart';
import 'widgets/resident_tile.dart';

/// Residents directory — search, care-type filter, home scope, grouped list.
class ResidentsScreen extends StatefulWidget {
  const ResidentsScreen({super.key});

  @override
  State<ResidentsScreen> createState() => _ResidentsScreenState();
}

class _ResidentsScreenState extends State<ResidentsScreen> {
  final _search = TextEditingController();
  CareType? _care;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Resident> _filtered(List<Resident> all, String? homeId) {
    final q = _search.text.trim().toLowerCase();
    return all.where((r) {
      if (homeId != null && r.homeId != homeId) return false;
      if (_care != null && r.careType != _care) return false;
      if (q.isEmpty) return true;
      return r.fullName.toLowerCase().contains(q) ||
          r.id.toLowerCase().contains(q) ||
          r.room.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  void _open(Resident r) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ResidentProfileScreen(resident: r),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = AppScope.of(context);
    final homeId = state.homeId;
    final results = _filtered(state.residents, homeId);
    final total = homeId == null
        ? CareRepository.homes.fold<int>(0, (s, h) => s + h.residents)
        : CareRepository.homeById(homeId).residents;

    // Group by home when viewing the whole campus.
    final groups = <String, List<Resident>>{};
    for (final r in results) {
      groups.putIfAbsent(r.homeId, () => []).add(r);
    }

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, AppSpacing.lg, AppSpacing.gutter, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text('Residents', style: text.displaySmall),
                        ),
                        const SizedBox(height: 4),
                        Text('$total people in our care',
                            style: text.bodyMedium),
                      ],
                    ),
                  ),
                  Pressable(
                    onTap: () => AdmissionScreen.open(context),
                    semanticLabel: 'New admission',
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: AppColors.forest,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person_add_alt_outlined,
                          color: AppColors.gold, size: 22),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, AppSpacing.lg, AppSpacing.gutter, 0),
              child: _SearchField(
                controller: _search,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: HomeSwitcherChip(),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gutter, vertical: 8),
                children: [
                  _FilterChip(
                    label: 'All',
                    selected: _care == null,
                    onTap: () => setState(() => _care = null),
                  ),
                  for (final c in CareType.values)
                    _FilterChip(
                      label: c.label,
                      icon: c.icon,
                      selected: _care == c,
                      onTap: () =>
                          setState(() => _care = _care == c ? null : c),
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
                child: EmptyState(
                  icon: Icons.person_search_outlined,
                  title: 'No residents found',
                  message: 'Try another name, ID or room, or clear filters.',
                  actionLabel: 'Clear filters',
                  onAction: () => setState(() {
                    _search.clear();
                    _care = null;
                    AppScope.read(context).selectHome(null);
                  }),
                ),
              ),
            )
          else
            for (final entry in groups.entries) ...[
              if (homeId == null)
                SliverToBoxAdapter(
                  child: _GroupHeader(
                    title: CareRepository.homeById(entry.key).name,
                    count: entry.value.length,
                  ),
                ),
              SliverPadding(
                padding: AppSpacing.pagePadding,
                sliver: SliverList.separated(
                  itemCount: entry.value.length,
                  separatorBuilder: (_, _) => const Divider(indent: 60),
                  itemBuilder: (context, i) => ResidentTile(
                    resident: entry.value[i],
                    onTap: () => _open(entry.value[i]),
                  ),
                ),
              ),
            ],
          SliverToBoxAdapter(
            child: SizedBox(
                height: FloatingNavBar.occupiedHeight(context) + AppSpacing.md),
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
      style: text.bodyLarge?.copyWith(color: AppColors.charcoal),
      decoration: InputDecoration(
        hintText: 'Search name, ID or room',
        hintStyle: text.bodyLarge,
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
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
    final fg = selected ? AppColors.ivory : AppColors.charcoal;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Semantics(
        selected: selected,
        child: Pressable(
          onTap: onTap,
          semanticLabel: '$label filter',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.forest : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: selected ? AppColors.forest : AppColors.hairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      size: 16, color: selected ? AppColors.gold : AppColors.muted),
                  const SizedBox(width: 6),
                ],
                Text(label, style: text.labelLarge?.copyWith(color: fg)),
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
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.lg, AppSpacing.gutter, AppSpacing.xxs),
      child: Row(
        children: [
          Expanded(
            child: Text(title.toUpperCase(),
                style: text.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Text('$count', style: text.bodySmall),
        ],
      ),
    );
  }
}
