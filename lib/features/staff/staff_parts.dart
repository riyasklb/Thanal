import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/throttled_network_image.dart';
import '../../data/staff/staff.dart';
import 'staff_profile_screen.dart';

/// Opens the phone dialer / WhatsApp. Shows a message if it can't.
Future<void> contactStaff(BuildContext context, String phone,
    {bool whatsapp = false}) async {
  final uri = Uri.parse(whatsapp ? 'https://wa.me/91$phone' : 'tel:$phone');
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (ok || !context.mounted) return;
  } catch (_) {
    if (!context.mounted) return;
  }
  showToast(whatsapp ? 'Is WhatsApp installed?' : 'Couldn’t open the phone app.',
      title: 'Couldn’t open that app', tone: ToastTone.error);
}

/// Illustrated avatar, or their photo.
class StaffAvatar extends StatelessWidget {
  const StaffAvatar({super.key, required this.staff, this.size = 44});
  final Staff staff;
  final double size;

  @override
  Widget build(BuildContext context) => MonogramAvatar(
        name: staff.name,
        size: size,
        background: staff.department.tint,
        foreground: staff.department.accent,
        image: switch (staff.photoUrl) {
          null => null,
          final p when p.startsWith('/') => FileImage(File(p)),
          final p => ThrottledNetworkImage(p),
        },
      );
}

/// Coloured icon tile for a department.
class DeptIcon extends StatelessWidget {
  const DeptIcon(this.department, {super.key, this.size = 44});
  final Department department;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: department.tint,
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(department.icon,
            size: size * 0.5, color: department.accent),
      );
}

class HeadBadge extends StatelessWidget {
  const HeadBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
            color: AppColors.forest, borderRadius: BorderRadius.circular(6)),
        child: const Text('HEAD',
            style: TextStyle(
                fontSize: 9.5,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w800,
                color: AppColors.sun)),
      );
}

/// One person — tap opens the profile, the phone button calls them.
class StaffTile extends StatelessWidget {
  const StaffTile({
    super.key,
    required this.staff,
    required this.last,
    this.showDepartment = false,
    this.onTap,
  });
  final Staff staff;
  final bool last;
  final bool showDepartment;

  /// Replaces opening the profile page (tablet: shows it in the panel).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = staff;
    final sub = [
      s.role,
      if (showDepartment) s.department.short,
      if (!showDepartment && s.workPlace.isNotEmpty) s.workPlace,
    ].join(' · ');
    return Column(
      children: [
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('staff-${s.id}'),
            onTap: onTap ?? () => StaffProfileScreen.open(context, s.id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              child: Row(
                children: [
                  StaffAvatar(staff: s),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(s.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700)),
                            ),
                            if (s.isHead) ...[
                              const SizedBox(width: 6),
                              const HeadBadge(),
                            ],
                          ],
                        ),
                        Text(sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Call ${s.firstName}',
                    onPressed: () => contactStaff(context, s.phone),
                    icon: const Icon(Icons.call_outlined,
                        color: AppColors.forest),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!last) const Divider(indent: 70, endIndent: 14, height: 1),
      ],
    );
  }
}

/// Pill with a job and how many people do it.
class RoleCountChip extends StatelessWidget {
  const RoleCountChip({
    super.key,
    required this.label,
    required this.count,
    this.selected = false,
    this.onTap,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.forest : AppColors.surface,
        shape: StadiumBorder(
            side: BorderSide(
                color: selected ? AppColors.forest : AppColors.hairline)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: selected ? AppColors.ivory : AppColors.charcoal)),
                const SizedBox(width: 6),
                Text('$count',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: selected ? AppColors.sun : AppColors.goldDeep)),
              ],
            ),
          ),
        ),
      );
}
