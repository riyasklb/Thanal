import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/staff/staff.dart';
import '../../state/app_scope.dart';
import '../residents/widgets/profile_parts.dart';
import '../shared/page_header.dart';
import 'staff_form.dart';
import 'staff_parts.dart';
import 'staff_profile_screen.dart';

/// One department: how many people, the head, and everyone by job.
class DepartmentScreen extends StatelessWidget {
  const DepartmentScreen({super.key, required this.department});

  final Department department;

  static Future<void> open(BuildContext context, Department d) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => DepartmentScreen(department: d)));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final store = AppScope.of(context).staff;
    final d = department;
    final team = store.inDepartment(d);
    final head = store.headOf(d);
    final byRole = <String, List<Staff>>{};
    for (final s in team) {
      (byRole[s.role] ??= []).add(s);
    }

    return Scaffold(
      backgroundColor: AppColors.ivory,
      floatingActionButton: !AppScope.of(context).auth.role.canEditStaff
          ? null
          : FloatingActionButton.extended(
        onPressed: () => showStaffForm(context, department: d),
        backgroundColor: AppColors.forest,
        foregroundColor: AppColors.ivory,
        icon: const Icon(Icons.person_add_alt_outlined),
        label: const Text('Add person'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 100),
          children: [
            PageHeader(
                title: d.label,
                subtitle:
                    '${team.length} ${team.length == 1 ? 'person' : 'people'}'),

            // ---------------------------------------------- Job counts
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in byRole.entries)
                    RoleCountChip(label: e.key, count: e.value.length),
                ],
              ),
            ),

            // ------------------------------------------------------- Head
            if (head != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Material(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    onTap: () => StaffProfileScreen.open(context, head.id),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.hairline),
                      ),
                      child: Row(
                        children: [
                          StaffAvatar(staff: head, size: 54),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('HEAD OF DEPARTMENT',
                                    style: text.labelSmall?.copyWith(
                                        color: AppColors.goldDeep)),
                                Text(head.name,
                                    style: text.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w800)),
                                Text(head.role,
                                    style: text.bodySmall
                                        ?.copyWith(fontSize: 12.5)),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'WhatsApp ${head.firstName}',
                            onPressed: () => contactStaff(context, head.phone,
                                whatsapp: true),
                            icon: const Icon(Icons.chat_outlined,
                                color: AppColors.forest),
                          ),
                          IconButton(
                            tooltip: 'Call ${head.firstName}',
                            onPressed: () => contactStaff(context, head.phone),
                            style: IconButton.styleFrom(
                                backgroundColor: AppColors.sage),
                            icon: const Icon(Icons.call_outlined,
                                color: AppColors.forest),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // ---------------------------------------------- Team by job
            if (team.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: SoftEmpty(
                    icon: Icons.people_outline,
                    text: 'No one here yet — add the first person.'),
              ),
            for (final e in byRole.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                child: Text('${e.key.toUpperCase()} · ${e.value.length}',
                    style: text.labelSmall),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: InfoCard(children: [
                  for (final (i, s) in e.value.indexed)
                    StaffTile(staff: s, last: i == e.value.length - 1),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
