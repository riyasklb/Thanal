import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pressable.dart';
import '../../data/staff/staff.dart';
import '../../state/app_scope.dart';
import '../residents/widgets/profile_parts.dart';
import 'department_screen.dart';
import 'staff_form.dart';
import 'staff_parts.dart';
import 'staff_profile_screen.dart';

/// Staff — how many people, in which department, doing which job, and a
/// quick way to reach any of them. Used as the Staff tab, and pushed from
/// the Menu with [standalone].
class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key, this.standalone = false});

  final bool standalone;

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(
              backgroundColor: AppColors.ivory,
              body: StaffScreen(standalone: true))));

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  String _query = '';
  String? _role;

  // Tablet two-pane: a department or one person open on the right.
  bool _split = false;
  Department? _dept;
  String? _staffId;

  void _openDept(Department d) {
    if (_split) {
      setState(() {
        _dept = d;
        _staffId = null;
      });
    } else {
      DepartmentScreen.open(context, d);
    }
  }

  void _openStaff(String id) {
    if (_split) {
      setState(() {
        _staffId = id;
        _dept = null;
      });
    } else {
      StaffProfileScreen.open(context, id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).staff;
    final width = MediaQuery.sizeOf(context).width;
    _split = Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);
    if (!_split) return _listPane(context);

    // Keep something open: the chosen person/department, else the first
    // department that has people.
    if (_staffId != null && store.byId(_staffId!) == null) _staffId = null;
    if (_staffId == null && _dept == null) {
      _dept = Department.values.firstWhere((d) => store.countIn(d) > 0,
          orElse: () => Department.values.first);
    }
    final empty = store.loaded && store.total == 0;
    return SplitPane(
      list: _listPane(context),
      nested: true,
      detailKey: ValueKey(_staffId ?? _dept?.name ?? 'none'),
      detail: !store.loaded || empty
          ? const SplitPlaceholder(
              icon: Icons.diversity_3_rounded,
              title: 'Our team',
              message:
                  'Choose a department or a person on the left to see who does what and how to reach them.',
            )
          : _staffId != null
              ? StaffProfileScreen(staffId: _staffId!)
              : DepartmentScreen(department: _dept!),
    );
  }

  Widget _listPane(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final store = AppScope.of(context).staff;
    final canEdit = AppScope.of(context).auth.role.canEditStaff;
    final empty = store.loaded && store.total == 0;
    final listing = _query.trim().isNotEmpty || _role != null;
    final results = listing ? store.search(_query, role: _role) : const [];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: store.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 120),
          children: [
            // ------------------------------------------------------ Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                  widget.standalone ? AppSpacing.md : AppSpacing.gutter,
                  12,
                  AppSpacing.md,
                  0),
              child: Row(
                children: [
                  if (widget.standalone) ...[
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
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text('Staff',
                              style: AppTypography.serif(30, height: 1.1)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                            store.loaded
                                ? '${store.total} ${store.total == 1 ? 'person' : 'people'} · ${Department.values.length} departments'
                                : store.error != null
                                    ? 'Couldn’t load the team'
                                    : 'Loading the team…',
                            style: text.bodySmall?.copyWith(fontSize: 13)),
                      ],
                    ),
                  ),
                  if (canEdit)
                  IconButton(
                    tooltip: 'Add staff',
                    onPressed: () => showStaffForm(context),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.cream,
                      minimumSize:
                          const Size(AppSpacing.minTouch, AppSpacing.minTouch),
                    ),
                    icon: const Icon(Icons.person_add_alt_outlined,
                        color: AppColors.forest),
                  ),
                ],
              ),
            ),
            if (store.error != null && !store.loaded)
              EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Couldn’t load the team',
                message: store.error!,
                actionLabel: 'Try again',
                onAction: store.load,
              )
            else if (empty)
              EmptyState(
                icon: Icons.diversity_3_outlined,
                title: 'No one added yet',
                message: canEdit
                    ? 'Add each person with their department, job and phone. '
                        'Got the list in Excel? It can be brought in all at once.'
                    : 'Your manager will add the team here.',
                actionLabel: canEdit ? 'Add the first person' : null,
                onAction: canEdit ? () => showStaffForm(context) : null,
              )
            else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: AppTextField(
                label: 'Find someone',
                hint: 'Name, job, place or phone',
                prefixIcon: Icons.search_rounded,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),

            // ------------------------------------------------ By job
            if (store.loaded) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: Text('BY JOB', style: text.labelSmall),
              ),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    RoleCountChip(
                      label: 'Everyone',
                      count: store.total,
                      selected: _role == null,
                      onTap: () => setState(() => _role = null),
                    ),
                    for (final e in store.roleCounts())
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: RoleCountChip(
                          key: ValueKey('job-${e.key}'),
                          label: e.key,
                          count: e.value,
                          selected: _role == e.key,
                          onTap: () => setState(
                              () => _role = _role == e.key ? null : e.key),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            if (listing) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                child: Text(
                    _role == null
                        ? '${results.length} FOUND'
                        : '${_role!.toUpperCase()} · ${results.length}',
                    style: text.labelSmall),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: results.isEmpty
                    ? const SoftEmpty(
                        icon: Icons.person_search_outlined,
                        text: 'No one matches.')
                    : InfoCard(children: [
                        for (final (i, s) in results.indexed)
                          StaffTile(
                              staff: s,
                              last: i == results.length - 1,
                              showDepartment: true,
                              onTap: () => _openStaff(s.id)),
                      ]),
              ),
            ] else if (store.loaded) ...[
              // ---------------------------------------------- Departments
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                child: Text('DEPARTMENTS', style: text.labelSmall),
              ),
              for (final d in Department.values)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: _DeptCard(
                    department: d,
                    selected: _split && _staffId == null && _dept == d,
                    onTap: () => _openDept(d),
                  ),
                ),
            ] else
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                    child: CircularProgressIndicator(color: AppColors.forest)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DeptCard extends StatelessWidget {
  const _DeptCard(
      {required this.department, required this.onTap, this.selected = false});
  final Department department;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final store = AppScope.of(context).staff;
    final d = department;
    final count = store.countIn(d);
    final head = store.headOf(d);
    return Material(
      color: selected ? AppColors.sand : AppColors.card,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        key: ValueKey('dept-${d.name}'),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
                color: selected
                    ? AppColors.gold.withValues(alpha: 0.55)
                    : AppColors.hairline),
          ),
          child: Row(
            children: [
              DeptIcon(d),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.label,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                        head == null ? 'No head set' : 'Head: ${head.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(fontSize: 12.5)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: d.tint,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text('$count',
                    style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800, color: d.accent)),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
