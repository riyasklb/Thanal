import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/feedback.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/pressable.dart';
import '../../data/care_repository.dart';
import '../donors/donors_screen.dart';
import '../staff/staff_screen.dart';
import '../visitors/visitors_screen.dart';

class _Module {
  const _Module(this.title, this.subtitle, this.icon, this.tint, this.accent);

  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final Color accent;
}

const _groups = <(String, List<_Module>)>[
  ('Care', [
    _Module('Health & Medical', 'Medicines, vitals, doctor visits, vaccines',
        Icons.medical_services_outlined, AppColors.blush, AppColors.attention),
    _Module('Care Plans', 'Goals and reviews for every resident',
        Icons.assignment_turned_in_outlined, AppColors.sage, AppColors.primary),
    _Module('Legal & Custody', 'CWC / JJB cases, hearings, court orders',
        Icons.gavel_rounded, AppColors.sand, AppColors.goldDeep),
    _Module('Education & Special School', 'Schooling, therapy, vocational skills',
        Icons.school_outlined, AppColors.mist, AppColors.info),
    _Module('Rehabilitation', 'De-addiction, counselling, reintegration',
        Icons.self_improvement_outlined, AppColors.sage, AppColors.forest),
  ]),
  ('People', [
    _Module('Visitors', 'Family, donors, meal sponsors, groups',
        Icons.how_to_reg_outlined, AppColors.sage, AppColors.primary),
    _Module('Staff', 'Departments, jobs and contacts',
        Icons.badge_outlined, AppColors.mist, AppColors.info),
    _Module('Volunteers & Interns', 'Fellowship, internships, visits',
        Icons.diversity_3_outlined, AppColors.sand, AppColors.goldDeep),
  ]),
  ('Operations', [
    _Module('Kitchen & Stores', 'Daily meals, inventory, low-stock alerts',
        Icons.restaurant_outlined, AppColors.sand, AppColors.warning),
    _Module('Assets & Vehicles', 'Maintenance, insurance, renewals',
        Icons.local_shipping_outlined, AppColors.mist, AppColors.info),
    _Module('Purchases', 'Orders, vendors, bills',
        Icons.shopping_bag_outlined, AppColors.sage, AppColors.forest),
  ]),
  ('Funds & outreach', [
    _Module('Donations & Sponsors', 'Donor profiles, sponsors, track record',
        Icons.volunteer_activism_outlined, AppColors.sand, AppColors.goldDeep),
    _Module('Help Requests', 'Scholarships, medical aid, pensions',
        Icons.support_outlined, AppColors.blush, AppColors.warning),
    _Module('Finance', 'Income, expenses, statements',
        Icons.account_balance_wallet_outlined, AppColors.sage, AppColors.primary),
  ]),
  ('Insights & settings', [
    _Module('Reports', 'Census, health, legal, finance — share as PDF',
        Icons.insert_chart_outlined_rounded, AppColors.mist, AppColors.info),
    _Module('Settings', 'House details, staff roles, app lock',
        Icons.settings_outlined, AppColors.cream, AppColors.charcoal),
  ]),
];

/// More — every module, grouped the way staff think about their work.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, this.standalone = false});

  /// True when pushed as its own page (shows back button, no nav padding).
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final list = SafeArea(
      bottom: false,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.only(
          top: AppSpacing.lg,
          bottom: standalone
              ? MediaQuery.paddingOf(context).bottom + AppSpacing.xl
              : FloatingNavBar.occupiedHeight(context) + AppSpacing.md,
        ),
        children: [
          Padding(
            padding: AppSpacing.pagePadding,
            child: Row(
              children: [
                if (standalone) ...[
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  ),
                  const SizedBox(width: 4),
                ],
                Semantics(
                  header: true,
                  child: Text(standalone ? 'Menu' : 'Profile',
                      style: AppTypography.serif(30, height: 1.1)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Signed-in staff card
          Padding(
            padding: AppSpacing.pagePadding,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.forest,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: Row(
                children: [
                  const MonogramAvatar(
                    name: 'Admin',
                    size: 48,
                    ring: true,
                    image: NetworkImage(CareRepository.userPhotoUrl),
                    imageAlignment: CareRepository.userPhotoAlignment,
                    background: AppColors.cream,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Admin',
                            style: text.titleMedium
                                ?.copyWith(color: AppColors.ivory)),
                        Text('House manager · Gandhibhavan',
                            style: text.bodySmall?.copyWith(
                                color: AppColors.ivory.withValues(alpha: 0.7))),
                      ],
                    ),
                  ),
                  const Icon(Icons.verified_user_outlined,
                      color: AppColors.gold),
                ],
              ),
            ),
          ),
          for (final (title, modules) in _groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter,
                  AppSpacing.xl, AppSpacing.gutter, AppSpacing.xs),
              child: Text(title.toUpperCase(), style: text.labelSmall),
            ),
            Padding(
              padding: AppSpacing.pagePadding,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < modules.length; i++) ...[
                      if (i > 0) const Divider(indent: 70),
                      _ModuleRow(module: modules[i]),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return standalone
        ? Scaffold(backgroundColor: AppColors.ivory, body: list)
        : list;
  }
}

class _ModuleRow extends StatelessWidget {
  const _ModuleRow({required this.module});

  final _Module module;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: () => switch (module.title) {
        'Visitors' => VisitorsScreen.open(context),
        'Donations & Sponsors' => DonorsScreen.open(context),
        'Staff' => StaffScreen.open(context),
        _ => showSoon(context, module.title),
      },
      pressedScale: 0.985,
      semanticLabel: '${module.title}. ${module.subtitle}',
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: 12),
        child: Row(
          children: [
            IconBadge(
              icon: module.icon,
              size: 42,
              iconSize: 20,
              background: module.tint,
              foreground: module.accent,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(module.title, style: text.titleSmall),
                  const SizedBox(height: 2),
                  Text(module.subtitle,
                      style: text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
