import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';
import '../../core/layout/breakpoints.dart';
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
import '../admin/activity_screen.dart';
import '../admin/logins_screen.dart';
import '../donors/donors_screen.dart';
import '../visitors/visitor_records_screen.dart';
import '../overview/overview_screen.dart';
import '../care/care_today_screen.dart';
import '../rooms/rooms_screen.dart';
import '../search/global_search_screen.dart';
import '../onboarding/welcome_tour.dart';
import '../profile/my_profile_screen.dart';
import '../staff/staff_screen.dart';
import '../team/team_screen.dart';
import '../visitors/visitors_screen.dart';
import '../assets/assets_screen.dart';
import '../events/events_screen.dart';
import '../help/help_center_screen.dart';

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

  /// Built and working. Modules still being made stay off the list (no
  /// "coming soon" taps) — add the title here when one is ready.
  bool get ready => _ready.contains(title);
}

const _ready = {
  'Events',
  'Rooms & beds',
  'Care today',
  'Visitors',
  'House overview',
  'Find anyone',
  'Visitor records',
  'Team',
  'Staff',
  'Donations & Sponsors',
  'Assets',
};

const _groups = <(String, List<_Module>)>[
  ('Care', [
    _Module('Rooms & beds', 'Dormitories, free beds, who sleeps where',
        Icons.bedroom_parent_outlined, AppColors.sand, AppColors.goldDeep),
    _Module('Care today', 'Medicine rounds, hospital, appointments',
        Icons.medical_services_outlined, AppColors.sage, AppColors.forest,
        _Needs.health),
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
    _Module('Events', 'Celebrations, camps, visits — with checklists',
        Icons.celebration_outlined, AppColors.sand, AppColors.goldDeep),
    _Module('Visitors', 'Family, donors, meal sponsors, groups',
        Icons.how_to_reg_outlined, AppColors.sage, AppColors.primary),
    _Module('House overview', 'Numbers, trends, what needs attention',
        Icons.insights_outlined, AppColors.sage, AppColors.forest,
        _Needs.admin),
    _Module('Find anyone', 'Residents, donors, visitors and staff',
        Icons.manage_search_rounded, AppColors.sand, AppColors.goldDeep),
    _Module('Visitor records', 'Everyone who visited — history & summary',
        Icons.manage_search_rounded, AppColors.mist, AppColors.info,
        _Needs.admin),
    _Module('Team', 'Colleagues, roles, calls and requests',
        Icons.groups_2_outlined, AppColors.sage, AppColors.forest),
    _Module('Staff', 'Departments, jobs and contacts',
        Icons.badge_outlined, AppColors.mist, AppColors.info),
    _Module('Volunteers & Interns', 'Fellowship, internships, visits',
        Icons.diversity_3_outlined, AppColors.sand, AppColors.goldDeep),
  ]),
  ('Operations', [
    _Module('Kitchen & Stores', 'Daily meals, inventory, low-stock alerts',
        Icons.restaurant_outlined, AppColors.sand, AppColors.warning),
    _Module('Assets', 'Furniture, appliances, repairs and servicing',
        Icons.chair_outlined, AppColors.sand, AppColors.goldDeep),
    _Module('Vehicles', 'Insurance, fitness, fuel and trips',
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

    final headerPart = <Widget>[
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
    ];
    final personPart = <Widget>[
          if (me != null)
            const Padding(
              padding: AppSpacing.pagePadding,
              child: MyProfileCard(),
            ),
          // Quick unlock sits right under the person — easy to find.
          const Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 0),
            child: _FingerprintRow(),
          ),
    ];
    final modulesPart = <Widget>[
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
            if (modules.any((m) => m.ready && m.allowedFor(role)))
              group(title, [
                for (final m in modules)
                  if (m.ready && m.allowedFor(role)) m
              ]),
    ];
    final youPart = <Widget>[
          group('You', const [
            _Module('Help Centre', 'Guides, common questions and who to ask',
                Icons.support_agent_rounded, AppColors.sage, AppColors.primary),
            _Module('My profile', 'Photo, contacts and emergency contact',
                Icons.badge_outlined, AppColors.sage, AppColors.forest),
            _Module('My role & access', 'What you can do, who looks after the rest',
                Icons.verified_user_outlined, AppColors.sand, AppColors.goldDeep),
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
          if (AppInfo.label.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(AppInfo.label,
                  key: const ValueKey('app-version'),
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: AppColors.muted)),
            ),
    ];

    final bottomPad = standalone
        ? MediaQuery.paddingOf(context).bottom + AppSpacing.xl
        : FloatingNavBar.occupiedHeight(context) + AppSpacing.md;

    // Tablet: you on the left, the app's sections on the right.
    final wide = Breakpoints.useSidebar(context) &&
        MediaQuery.sizeOf(context).width - 140 >= 860;
    final Widget list;
    if (wide) {
      list = SafeArea(
        bottom: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 400,
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(top: AppSpacing.lg, bottom: bottomPad),
                children: [...headerPart, ...personPart, ...youPart],
              ),
            ),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(
                    top: AppSpacing.lg + 40, bottom: bottomPad, right: 8),
                children: modulesPart,
              ),
            ),
          ],
        ),
      );
    } else {
      list = SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(top: AppSpacing.lg, bottom: bottomPad),
          children: [
            ...headerPart,
            ...personPart,
            ...modulesPart,
            ...youPart,
          ],
        ),
      );
    }
    return standalone
        ? Scaffold(backgroundColor: AppColors.ivory, body: list)
        : list;
  }
}

/// Asks first, then signs out (also used by the tablet menu).
Future<void> confirmSignOut(BuildContext context) async {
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
            await AppScope.read(context)
                .quick
                .update(auth.current!.phone, _new.text);
            if (!context.mounted) return;
            Navigator.pop(context);
            showToast('Use your new PIN next time you sign in.',
                title: 'PIN changed');
          },
        ),
      ],
    );
  }
}

/// Sign in with fingerprint / phone lock — on or off, for this person on
/// this phone. Turning it on checks the fingerprint, then the PIN once.
class _FingerprintRow extends StatefulWidget {
  const _FingerprintRow();

  @override
  State<_FingerprintRow> createState() => _FingerprintRowState();
}

class _FingerprintRowState extends State<_FingerprintRow> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    if (_busy) return;
    final app = AppScope.read(context);
    final me = app.auth.current;
    if (me == null) return;
    void say(String m, [ToastTone tone = ToastTone.success]) =>
        showToast(m, tone: tone);

    setState(() => _busy = true);
    try {
      if (!on) {
        await app.quick.forget(me.phone);
        say('Turned off. Sign in with your PIN.', ToastTone.info);
        return;
      }
      final err = await app.quick.confirmOwner();
      if (err != null) {
        say(err, ToastTone.error);
        return;
      }
      if (!mounted) return;
      final pin = await _askPin(context);
      if (pin == null) return;
      await app.quick.remember(me.phone, pin);
      say('Done. Next time you sign in, use your ${app.quick.methodName}.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// One-time check of the Thanal PIN before keeping it on the phone.
  Future<String?> _askPin(BuildContext context) => showAppSheet<String>(
        context,
        title: 'Enter your Thanal PIN',
        subtitle: 'Once, so the ${AppScope.read(context).quick.methodName} '
            'can sign you in next time.',
        builder: (sheet) => const _PinCheck(),
      );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final quick = app.quick;
    final fp = quick.hasBiometrics;
    final on = quick.isOnFor(app.auth.current?.phone);
    return SwitchRow(
      key: const ValueKey('fingerprint-switch'),
      title: fp ? 'Sign in with fingerprint' : 'Sign in with phone lock',
      subtitle: !quick.available
          ? 'Set up a fingerprint or screen lock on this phone to use this'
          : on
              ? 'After signing out, use your ${quick.methodName} instead of the PIN'
              : (fp
                  ? 'Skip typing the PIN — use your fingerprint'
                  : 'Skip typing the PIN — use this phone’s PIN, pattern or face'),
      value: on,
      onChanged: _toggle,
    );
  }
}

class _PinCheck extends StatefulWidget {
  const _PinCheck();

  @override
  State<_PinCheck> createState() => _PinCheckState();
}

class _PinCheckState extends State<_PinCheck> {
  final _pin = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('pin-check'),
          controller: _pin,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          style: const TextStyle(letterSpacing: 8, fontSize: 20),
          decoration: InputDecoration(
            hintText: '6-digit PIN',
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
        const SizedBox(height: AppSpacing.md),
        AsyncButton(
          label: 'Turn on',
          icon: Icons.check_rounded,
          onPressed: () async {
            final pin = _pin.text;
            if (pin.length != 6) throw 'Enter your 6-digit PIN.';
            await AppScope.read(context).auth.checkPin(pin);
            if (context.mounted) Navigator.pop(context, pin);
          },
        ),
      ],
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
        'Events' => EventsScreen.open(context),
        'Assets' => AssetsScreen.open(context),
        'Visitors' => VisitorsScreen.open(context),
        'Visitor records' => VisitorRecordsScreen.open(context),
        'House overview' => OverviewScreen.open(context),
        'Care today' => CareTodayScreen.open(context),
        'Rooms & beds' => RoomsScreen.open(context),
        'Find anyone' => GlobalSearchScreen.open(context),
        'Donations & Sponsors' => DonorsScreen.open(context),
        'Staff' => StaffScreen.open(context),
        'Team' => TeamScreen.open(context),
        'Logins & roles' => LoginsScreen.open(context),
        'Activity log' => ActivityScreen.open(context),
        'Help Centre' => HelpCenterScreen.open(context),
        'My profile' => MyProfileScreen.open(context),
        'My role & access' => WelcomeTour.open(context),
        'Change my PIN' => _changePin(context),
        'Sign out' => confirmSignOut(context),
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
