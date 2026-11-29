import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_scope.dart';
import '../admin/account_parts.dart';
import '../admin/logins_screen.dart';
import '../residents/widgets/profile_parts.dart';
import 'department_screen.dart';
import 'staff_form.dart';
import 'staff_parts.dart';

/// A staff member: who they are, what they look after, how to reach them.
class StaffProfileScreen extends StatelessWidget {
  const StaffProfileScreen({super.key, required this.staffId});

  final String staffId;

  static Future<void> open(BuildContext context, String id) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => StaffProfileScreen(staffId: id)));

  Future<void> _remove(BuildContext context, String id, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Remove $name?'),
        content: const Text(
            'Use this when someone has left Gandhibhavan. Their profile is taken off the staff list.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.attention),
              child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).pop();
    await AppScope.read(context).staff.remove(id);
    showToast('$name is no longer on the staff list.',
        title: 'Removed', tone: ToastTone.info);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final s = app.staff.byId(staffId);
    if (s == null) return const Scaffold(backgroundColor: AppColors.ivory);
    final role = app.auth.role;
    final login = app.auth.accountForPhone(s.phone);

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ----------------------------------------------------- Header
          SliverToBoxAdapter(
            child: Container(
              decoration:
                  const BoxDecoration(gradient: AppColors.greenGradient),
              padding: EdgeInsets.fromLTRB(
                  12, MediaQuery.paddingOf(context).top + 8, 12, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (ModalRoute.of(context)?.canPop ?? true)
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded,
                              color: AppColors.ivory, size: 20),
                        )
                      else
                        const SizedBox(height: 48),
                      const Spacer(),
                      if (role.canEditStaff)
                      IconButton(
                        tooltip: 'Edit',
                        onPressed: () => showStaffForm(context, existing: s),
                        icon: const Icon(Icons.edit_outlined,
                            color: AppColors.ivory),
                      ),
                    ],
                  ),
                  StaffAvatar(staff: s, size: 88),
                  const SizedBox(height: 12),
                  Text(s.name,
                      textAlign: TextAlign.center,
                      style: AppTypography.serif(26,
                          color: AppColors.ivory, height: 1.15)),
                  const SizedBox(height: 4),
                  Text('${s.role} · ${s.department.short}',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(
                          color: AppColors.ivory.withValues(alpha: 0.85))),
                  if (s.isHead) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.sun,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: const Text('Head of department',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.forest)),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _HeaderAction(
                        icon: Icons.call_outlined,
                        label: 'Call',
                        onTap: () => contactStaff(context, s.phone),
                      ),
                      const SizedBox(width: 28),
                      _HeaderAction(
                        icon: Icons.chat_outlined,
                        label: 'WhatsApp',
                        onTap: () =>
                            contactStaff(context, s.phone, whatsapp: true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SliverPadding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 24),
            sliver: SliverList.list(
              children: [
                // ---------------------------------------- Responsibilities
                ProfileSection(
                  title: 'Responsibilities',
                  child: s.responsibilities.isEmpty
                      ? const SoftEmpty(
                          icon: Icons.checklist_rounded,
                          text: 'Not added yet — tap edit to add them.')
                      : InfoCard(children: [
                          for (final (i, r) in s.responsibilities.indexed)
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      14, 12, 14, 12),
                                  child: Row(
                                    children: [
                                      Icon(Icons.check_circle_outline_rounded,
                                          size: 19, color: s.department.accent),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(r,
                                            style: text.bodyMedium?.copyWith(
                                                color: AppColors.charcoal)),
                                      ),
                                    ],
                                  ),
                                ),
                                if (i < s.responsibilities.length - 1)
                                  const Divider(
                                      indent: 43, endIndent: 14, height: 1),
                              ],
                            ),
                        ]),
                ),

                // ------------------------------------------------ Details
                ProfileSection(
                  title: 'Details',
                  child: InfoCard(children: [
                    InkWell(
                      onTap: () => DepartmentScreen.open(context, s.department),
                      child: FactRow(
                          icon: s.department.icon,
                          label: 'Department',
                          value: '${s.department.label}  ›'),
                    ),
                    FactRow(
                        icon: Icons.badge_outlined, label: 'Job', value: s.role),
                    if (s.workPlace.isNotEmpty)
                      FactRow(
                          icon: Icons.place_outlined,
                          label: 'Works at',
                          value: s.workPlace),
                    FactRow(
                        icon: Icons.call_outlined,
                        label: 'Phone',
                        value: s.phone),
                    if (s.qualification.isNotEmpty)
                      FactRow(
                          icon: Icons.school_outlined,
                          label: 'Qualification',
                          value: s.qualification),
                    FactRow(
                        icon: Icons.event_outlined,
                        label: 'Joined',
                        value: s.joined == null
                            ? '—'
                            : Formatters.fullDate(s.joined!),
                        last: true),
                  ]),
                ),

                // ---------------------------------------------- Emergency
                if (s.emergencyPhone.isNotEmpty)
                  ProfileSection(
                    title: 'Emergency contact',
                    child: InfoCard(children: [
                      ListTile(
                        leading: const Icon(Icons.contact_phone_outlined,
                            color: AppColors.goldDeep),
                        title: Text(s.emergencyName.isEmpty
                            ? 'Family'
                            : s.emergencyName),
                        subtitle: Text(s.emergencyPhone),
                        trailing: IconButton(
                          tooltip: 'Call',
                          onPressed: () =>
                              contactStaff(context, s.emergencyPhone),
                          icon: const Icon(Icons.call_outlined,
                              color: AppColors.forest),
                        ),
                      ),
                    ]),
                  ),

                if (s.notes.isNotEmpty)
                  ProfileSection(
                    title: 'Notes',
                    child: InfoCard(children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(s.notes,
                            style: text.bodyMedium
                                ?.copyWith(color: AppColors.charcoal)),
                      ),
                    ]),
                  ),

                if (role.managesLogins)
                  ProfileSection(
                    title: 'App login',
                    child: InfoCard(children: [
                      InkWell(
                        key: const ValueKey('staff-login'),
                        onTap: login == null
                            ? () => showNewLoginSheet(context, staff: s)
                            : login.id == app.auth.current?.id ||
                                    !role.canManage(login.role)
                                ? null
                                : () => showLoginSheet(context, login.id),
                        child: FactRow(
                          icon: login?.role.icon ?? Icons.key_off_outlined,
                          label: login?.role.label ?? 'No login',
                          value: login == null
                              ? 'Give ${s.name.split(' ').first} a login ›'
                              : accountStatus(login).$1,
                          last: true,
                        ),
                      ),
                    ]),
                  ),
                if (role.canRemoveStaff)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter, 28, AppSpacing.gutter, 0),
                  child: TextButton.icon(
                    onPressed: () => _remove(context, s.id, s.name),
                    icon: const Icon(Icons.person_remove_outlined),
                    label: const Text('Remove from staff'),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.attention),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon + label as one tap target.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.ivory.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.sun),
                ),
                const SizedBox(height: 6),
                Text(label,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: AppColors.ivory, fontSize: 12)),
              ],
            ),
          ),
        ),
      );
}
