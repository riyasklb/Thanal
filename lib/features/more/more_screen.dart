import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/feedback.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/pressable.dart';
import '../../data/auth/app_role.dart';
import '../../state/app_scope.dart';
import '../admin/account_parts.dart';
import '../admin/activity_screen.dart';
import '../admin/logins_screen.dart';
import '../donors/donors_screen.dart';
import '../staff/staff_screen.dart';
import '../visitors/visitors_screen.dart';

/// What a role needs to see a module.
enum _Needs { any, health, donations, admin }

class _Module {
  const _Module(this.title, this.subtitle, this.icon, this.tint, this.accent,
      [this.needs = _Needs.any]);

  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final Color accent;
  final _Needs needs;

  bool allowedFor(AppRole r) => switch (needs) {
        _Needs.any => true,
        _Needs.health => r.seesHealth,
        _Needs.donations => r.seesDonations,
        _Needs.admin => r.managesLogins,
      };
}

const _groups = <(String, List<_Module>)>[
  ('Care', [
    _Module('Health & Medical', 'Medicines, vitals, doctor visits, vaccines',
        Icons.medical_services_outlined, AppColors.blush, AppColors.attention,
        _Needs.health),
    _Module('Care Plans', 'Goals and reviews for every resident',
        Icons.assignment_turned_in_outlined, AppColors.sage, AppColors.primary,
        _Needs.health),
    _Module('Legal & Custody', 'CWC / JJB cases, hearings, court orders',
        Icons.gavel_rounded, AppColors.sand, AppColors.goldDeep, _Needs.health),
    _Module('Education & Special School', 'Schooling, therapy, vocational skills',
        Icons.school_outlined, AppColors.mist, AppColors.info, _Needs.health),
    _Module('Rehabilitation', 'De-addiction, counselling, reintegration',
        Icons.self_improvement_outlined, AppColors.sage, AppColors.forest,
        _Needs.health),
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
        Icons.local_shipping_outlined, AppColors.mist, AppColors.info,
        _Needs.admin),
    _Module('Purchases', 'Orders, vendors, bills',
        Icons.shopping_bag_outlined, AppColors.sage, AppColors.forest,
        _Needs.admin),
  ]),
  ('Funds & outreach', [
    _Module('Donations & Sponsors', 'Donor profiles, sponsors, track record',
        Icons.volunteer_activism_outlined, AppColors.sand, AppColors.goldDeep,
        _Needs.donations),
    _Module('Help Requests', 'Scholarships, medical aid, pensions',
        Icons.support_outlined, AppColors.blush, AppColors.warning,
        _Needs.donations),
    _Module('Finance', 'Income, expenses, statements',
        Icons.account_balance_wallet_outlined, AppColors.sage, AppColors.primary,
        _Needs.admin),
  ]),
  ('Insights & settings', [
    _Module('Reports', 'Census, health, legal, finance — share as PDF',
        Icons.insert_chart_outlined_rounded, AppColors.mist, AppColors.info,
        _Needs.admin),
    _Module('Settings', 'House details and departments',
        Icons.settings_outlined, AppColors.cream, AppColors.charcoal,
        _Needs.admin),
  ]),
];

/// Profile — who's signed in, their modules, and (for admins) logins.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, this.standalone = false});

  /// True when pushed as its own page (shows back button, no nav padding).
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final auth = AppScope.of(context).auth;
    final me = auth.current;
    final role = auth.role;
    final waiting =
        auth.accounts.where((a) => a.active && a.mustSetPin).length;

    Widget group(String title, List<_Module> modules) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
        );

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
          // Signed-in person
          if (me != null)
            Padding(
              padding: AppSpacing.pagePadding,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  gradient: AppColors.greenGradient,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AccountAvatar(account: me, size: 52),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(me.name,
                                  style: text.titleMedium
                                      ?.copyWith(color: AppColors.ivory)),
                              const SizedBox(height: 4),
                              RoleChip(role, dense: true),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(role.summary,
                        style: text.bodySmall?.copyWith(
                            color: AppColors.ivory.withValues(alpha: 0.8))),
                  ],
                ),
              ),
            ),
          // Quick unlock sits right under the person — easy to find.
          const Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 0),
            child: _FingerprintRow(),
          ),
          if (role.managesLogins)
            group('Admin', [
              _Module(
                  'Logins & roles',
                  waiting > 0
                      ? 'Who can sign in · $waiting waiting for first sign-in'
                      : 'Who can sign in, reset PINs, turn logins off',
                  Icons.key_rounded,
                  AppColors.sand,
                  AppColors.goldDeep),
              if (role.seesActivity)
                const _Module('Activity log', 'Who did what, and when',
                    Icons.history_rounded, AppColors.mist, AppColors.info),
            ]),
          for (final (title, modules) in _groups)
            if (modules.any((m) => m.allowedFor(role)))
              group(title,
                  [for (final m in modules) if (m.allowedFor(role)) m]),
          group('You', const [
            _Module('Change my PIN', 'Pick a new 6-digit PIN',
                Icons.password_rounded, AppColors.sage, AppColors.forest),
            _Module('Sign out', 'Use this on a shared phone',
                Icons.logout_rounded, AppColors.blush, AppColors.attention),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: Text('Thanal · Gandhibhavan International Trust',
                textAlign: TextAlign.center, style: text.bodySmall),
          ),
        ],
      ),
    );
    return standalone
        ? Scaffold(backgroundColor: AppColors.ivory, body: list)
        : list;
  }
}

Future<void> _signOut(BuildContext context) async {
  final auth = AppScope.read(context).auth;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Sign out?'),
      content: Text(
          'You’ll need your mobile number and PIN to sign in again, ${auth.current?.firstName ?? ''}.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel')),
        TextButton(
            key: const ValueKey('confirm-sign-out'),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Sign out',
                style: TextStyle(color: AppColors.attention))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  Navigator.of(context).popUntil((r) => r.isFirst);
  await auth.signOut();
}

Future<void> _changePin(BuildContext context) => showAppSheet<void>(
      context,
      title: 'Change my PIN',
      subtitle: '6 digits. Don’t use your mobile number or 123456.',
      builder: (_) => const _ChangePinForm(),
    );

class _ChangePinForm extends StatefulWidget {
  const _ChangePinForm();

  @override
  State<_ChangePinForm> createState() => _ChangePinFormState();
}

class _ChangePinFormState extends State<_ChangePinForm> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _again.dispose();
    super.dispose();
  }

  Widget _field(String label, TextEditingController c) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FieldLabel(label, required: true),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              key: ValueKey('pin-$label'),
              controller: c,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              style: const TextStyle(letterSpacing: 8, fontSize: 20),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide: const BorderSide(color: AppColors.hairline)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide: const BorderSide(color: AppColors.hairline)),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field('Current PIN', _old),
        _field('New PIN', _new),
        _field('New PIN again', _again),
        const SizedBox(height: AppSpacing.xs),
        AsyncButton(
          label: 'Save new PIN',
          icon: Icons.check_rounded,
          onPressed: () async {
            if (_new.text != _again.text) {
              throw 'The two new PINs don’t match.';
            }
            await auth.changePin(_old.text, _new.text);
            if (!context.mounted) return;
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('PIN changed')));
          },
        ),
      ],
    );
  }
}

/// Fingerprint unlock on/off — only shown when the phone has one set up.
class _FingerprintRow extends StatefulWidget {
  const _FingerprintRow();

  @override
  State<_FingerprintRow> createState() => _FingerprintRowState();
}

class _FingerprintRowState extends State<_FingerprintRow> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    final lock = AppScope.read(context).lock;
    final messenger = ScaffoldMessenger.of(context);
    final err = await lock.setEnabled(on);
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(
        content: Text(err ??
            (on
                ? 'Quick unlock is on.'
                : 'Quick unlock is off. Your Thanal PIN still works.'))));
  }

  @override
  Widget build(BuildContext context) {
    final lock = AppScope.of(context).lock;
    final fp = lock.hasBiometrics;
    return SwitchRow(
      key: const ValueKey('fingerprint-switch'),
      title: fp ? 'Fingerprint unlock' : 'Unlock with phone lock',
      subtitle: !lock.available
          ? 'Set up a fingerprint or screen lock on this phone to use this'
          : lock.enabled
              ? (fp
                  ? 'Asks for your fingerprint when Thanal opens'
                  : 'Asks for your phone’s PIN, pattern or face when Thanal opens')
              : (fp
                  ? 'Open Thanal with your fingerprint — quicker than the PIN'
                  : 'No fingerprint on this phone — use its PIN, pattern or face instead'),
      value: lock.enabled,
      onChanged: _toggle,
    );
  }
}

class _ModuleRow extends StatelessWidget {
  const _ModuleRow({required this.module});

  final _Module module;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final danger = module.title == 'Sign out';
    return Pressable(
      key: ValueKey('module-${module.title}'),
      onTap: () => switch (module.title) {
        'Visitors' => VisitorsScreen.open(context),
        'Donations & Sponsors' => DonorsScreen.open(context),
        'Staff' => StaffScreen.open(context),
        'Logins & roles' => LoginsScreen.open(context),
        'Activity log' => ActivityScreen.open(context),
        'Change my PIN' => _changePin(context),
        'Sign out' => _signOut(context),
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
                  Text(module.title,
                      style: text.titleSmall?.copyWith(
                          color: danger ? AppColors.attention : null)),
                  const SizedBox(height: 2),
                  Text(module.subtitle,
                      style: text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (!danger)
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
