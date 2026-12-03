import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/auth/account.dart';
import '../../data/care_repository.dart';
import '../../state/app_scope.dart';
import '../home/presentation/widgets/brand_mark.dart';
import '../profile/my_profile_screen.dart';
import 'role_guide.dart';

/// Remembers, per person and role, that the welcome tour was seen on this
/// device. A new role (say, nurse → manager) shows the tour again.
abstract final class TourMemory {
  static String _key(Account a) => 'thanal.tour.${a.id}.${a.role.key}.v1';

  static Future<bool> seen(Account a) async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getBool(_key(a)) ?? false;
    } catch (_) {
      return true; // Never block the app on storage trouble.
    }
  }

  static Future<void> markSeen(Account a) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key(a), true);
    } catch (_) {}
  }

  /// "Set up your profile" is offered once per person on this device.
  static String _setupKey(Account a) => 'thanal.profileSetup.${a.id}.v1';

  static Future<bool> setupSeen(Account a) async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getBool(_setupKey(a)) ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> markSetupSeen(Account a) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_setupKey(a), true);
    } catch (_) {}
  }
}

/// Shows the welcome tour the first time someone opens the app with their
/// role, then — once per person — "Set up your profile" if their photo or
/// emergency contact is missing, then [child] (the app).
class WelcomeGate extends StatefulWidget {
  const WelcomeGate({super.key, required this.account, required this.child});

  final Account account;
  final Widget child;

  @override
  State<WelcomeGate> createState() => _WelcomeGateState();
}

class _WelcomeGateState extends State<WelcomeGate> {
  bool? _seen;
  bool? _setupSeen;

  @override
  void initState() {
    super.initState();
    TourMemory.seen(widget.account).then((v) {
      if (mounted) setState(() => _seen = v);
    });
    TourMemory.setupSeen(widget.account).then((v) {
      if (mounted) setState(() => _setupSeen = v);
    });
  }

  void _done() {
    TourMemory.markSeen(widget.account);
    setState(() => _seen = true);
  }

  void _setupDone() {
    TourMemory.markSetupSeen(widget.account);
    if (mounted) setState(() => _setupSeen = true);
  }

  static const _wait = ColoredBox(
    key: ValueKey('tour-wait'),
    color: AppColors.ivory,
    child: Center(
        child: CircularProgressIndicator(color: AppColors.forest)),
  );

  @override
  Widget build(BuildContext context) {
    final profile = AppScope.of(context).profile;
    final app = KeyedSubtree(key: const ValueKey('app'), child: widget.child);
    final Widget child;
    if (_seen == null || _setupSeen == null) {
      child = _wait;
    } else if (_seen == false) {
      child = WelcomeTour(
          key: const ValueKey('tour'), account: widget.account, onDone: _done);
    } else if (_setupSeen == false) {
      if (profile.error != null && !profile.loaded) {
        child = app; // Offline: never block the app.
      } else if (!profile.loaded) {
        child = _wait;
      } else if (profile.profile.essentialsDone) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _setupDone());
        child = app;
      } else {
        child = MyProfileScreen(
            key: const ValueKey('setup'), setup: true, onDone: _setupDone);
      }
    } else {
      child = app;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      child: child,
    );
  }
}

/// A short, friendly guide to the signed-in person's role: welcome → what
/// you can do → what others look after → your responsibilities → where
/// things are. Phones get one page at a time; tablets get a green step
/// panel on the left.
class WelcomeTour extends StatefulWidget {
  const WelcomeTour({
    super.key,
    required this.account,
    required this.onDone,
    this.replay = false,
  });

  final Account account;
  final VoidCallback onDone;

  /// Opened again from Profile: "Close" instead of "Skip".
  final bool replay;

  /// Opens the guide again (Profile → My role & access).
  static Future<void> open(BuildContext context) {
    final me = AppScope.read(context).auth.current;
    if (me == null) return Future.value();
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (c) => WelcomeTour(
          account: me,
          replay: true,
          onDone: () => Navigator.of(c).pop(),
        ),
      ),
    );
  }

  @override
  State<WelcomeTour> createState() => _WelcomeTourState();
}

class _Step {
  const _Step(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _WelcomeTourState extends State<WelcomeTour> {
  final _pages = PageController();
  int _index = 0;

  static const _steps = [
    _Step('Welcome', Icons.waving_hand_rounded),
    _Step('What you can do', Icons.task_alt_rounded),
    _Step('Others look after', Icons.handshake_rounded),
    _Step('Your responsibilities', Icons.assignment_turned_in_rounded),
    _Step('Find your way', Icons.explore_rounded),
  ];

  RoleGuide get _guide => RoleGuide.of(widget.account.role);
  bool get _last => _index == _steps.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    HapticFeedback.selectionClick();
    _pages.animateToPage(i,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic);
  }

  void _next() => _last ? widget.onDone() : _go(_index + 1);

  @override
  Widget build(BuildContext context) {
    final wide = Breakpoints.useSidebar(context) &&
        MediaQuery.sizeOf(context).width >= 900;

    final pages = PageView(
      controller: _pages,
      onPageChanged: (i) => setState(() => _index = i),
      children: [
        _welcomePage(wide),
        _canPage(),
        _othersPage(),
        _dutiesPage(),
        _placesPage(),
      ],
    );

    final content = Column(
      children: [
        _topBar(wide),
        Expanded(child: pages),
        _bottomBar(),
      ],
    );

    return PopScope(
      canPop: widget.replay || _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index > 0) _go(_index - 1);
      },
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        body: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 400, child: _sidePanel()),
                  Expanded(child: SafeArea(left: false, child: content)),
                ],
              )
            : SafeArea(child: content),
      ),
    );
  }

  // ------------------------------------------------------------ Chrome

  Widget _topBar(bool wide) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 48 : 20, 14, wide ? 32 : 8, 4),
      child: Row(
        children: [
          if (!wide) ...[
            const BrandMark(size: 34, shadow: false),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Row(
              children: [
                for (var i = 0; i < _steps.length; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _go(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          gradient: i <= _index ? _gold : null,
                          color: i <= _index ? null : AppColors.cream,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const ValueKey('tour-skip'),
            onPressed: widget.onDone,
            style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                textStyle:
                    text.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
            child: Text(widget.replay ? 'Close' : (_last ? '' : 'Skip')),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    final next = _last
        ? (widget.replay ? 'Done' : 'Start using Thanal')
        : 'Next: ${_steps[_index + 1].label}';
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: AppColors.ivory,
        border: Border(
            top: BorderSide(color: AppColors.hairline.withValues(alpha: 0.8))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Row(
            children: [
              if (_index > 0) ...[
                IconButton(
                  key: const ValueKey('tour-back'),
                  tooltip: 'Back',
                  onPressed: () => _go(_index - 1),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.cream,
                    minimumSize: const Size(52, 52),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: AppColors.charcoal),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: _last ? _gold : AppColors.greenGradient,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: (_last ? AppColors.gold : AppColors.forest)
                              .withValues(alpha: 0.28),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        key: const ValueKey('tour-next'),
                        borderRadius: BorderRadius.circular(28),
                        onTap: _next,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(next,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                                _last
                                    ? Icons.check_rounded
                                    : Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tablet: green panel with the house, the person and the steps.
  Widget _sidePanel() {
    final a = widget.account;
    final text = Theme.of(context).textTheme;
    final pad = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(CareRepository.heroImageUrl, fit: BoxFit.cover),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.forest.withValues(alpha: 0.82),
                AppColors.forest.withValues(alpha: 0.94),
                const Color(0xFF12302A),
              ],
              stops: const [0, 0.45, 1],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(40, pad.top + 36, 32, pad.bottom + 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _emblem(60),
              const SizedBox(height: 28),
              Text('WELCOME TO THANAL',
                  style: text.labelSmall?.copyWith(
                      color: AppColors.sun, letterSpacing: 2)),
              const SizedBox(height: 8),
              Text(a.firstName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.serif(44, color: Colors.white)),
              const SizedBox(height: 12),
              _RolePill(role: a.role.label, icon: a.role.icon),
              const SizedBox(height: 40),
              for (var i = 0; i < _steps.length; i++)
                _SideStep(
                  number: i + 1,
                  label: _steps[i].label,
                  state: i < _index
                      ? _StepState.done
                      : i == _index
                          ? _StepState.current
                          : _StepState.todo,
                  onTap: () => _go(i),
                ),
              const Spacer(),
              Text('Gandhibhavan International Trust\nPathanapuram, Kollam',
                  style: text.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.6),
                      height: 1.5)),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------- Pages

  Widget _welcomePage(bool wide) {
    final a = widget.account;
    final g = _guide;
    final text = Theme.of(context).textTheme;
    return _TourPage(
      children: [
        if (!wide) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              height: 170,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(CareRepository.heroImageUrl, fit: BoxFit.cover),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          AppColors.forest.withValues(alpha: 0.92),
                          AppColors.forest.withValues(alpha: 0.35),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('WELCOME TO THANAL',
                            style: text.labelSmall?.copyWith(
                                color: AppColors.sun, letterSpacing: 2)),
                        const SizedBox(height: 4),
                        Text('Hello, ${a.firstName}',
                            style:
                                AppTypography.serif(32, color: Colors.white)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
        ] else ...[
          Text('Hello, ${a.firstName}', style: AppTypography.serif(38)),
          const SizedBox(height: 6),
          Text('Here’s a one-minute guide to how Thanal works for you.',
              style: text.bodyLarge
                  ?.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 26),
        ],
        // Role card
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: AppColors.greenGradient,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: AppColors.forest.withValues(alpha: 0.22),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.1),
                      border: Border.all(
                          color: AppColors.gold.withValues(alpha: 0.8),
                          width: 1.5),
                    ),
                    child:
                        Icon(a.role.icon, color: AppColors.sun, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('YOU ARE SIGNED IN AS',
                            style: text.labelSmall?.copyWith(
                                color: AppColors.goldLight,
                                letterSpacing: 1.4)),
                        const SizedBox(height: 2),
                        Text(a.role.label,
                            style: AppTypography.serif(28,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(g.promise,
                  style: text.bodyLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                      height: 1.45)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Fact(
                value: '${g.canDo.length}',
                label: 'things you can do',
                icon: Icons.task_alt_rounded,
                onTap: () => _go(1)),
            const SizedBox(width: 10),
            _Fact(
                value: '${g.handledByOthers.length}',
                label: 'looked after by others',
                icon: Icons.handshake_rounded,
                onTap: () => _go(2)),
            const SizedBox(width: 10),
            _Fact(
                value: '${g.duties.length}',
                label: 'responsibilities',
                icon: Icons.assignment_turned_in_rounded,
                onTap: () => _go(3)),
          ],
        ),
        ),
        const SizedBox(height: 18),
        const _Note(
          icon: Icons.lightbulb_outline_rounded,
          text: 'Thanal shows each person only what their role needs. '
              'If something isn’t on your screen, it isn’t broken — '
              'someone else looks after it, and this guide tells you who.',
        ),
      ],
    );
  }

  Widget _canPage() {
    final g = _guide;
    return _TourPage(
      overline: 'STEP 2 OF 5',
      title: 'What you can do',
      subtitle:
          'As ${_article(widget.account.role.label)} ${widget.account.role.label}, these are yours to use.',
      children: [
        _ItemCard(children: [
          for (final (i, item) in g.canDo.indexed)
            _ItemRow(
              item: item,
              last: i == g.canDo.length - 1,
              leading: _Bubble(
                  icon: item.icon,
                  background: AppColors.sage,
                  color: AppColors.forest),
              trailing: const Icon(Icons.check_circle_rounded,
                  color: AppColors.success, size: 22),
            ),
        ]),
      ],
    );
  }

  Widget _othersPage() {
    final g = _guide;
    final list = g.handledByOthers;
    return _TourPage(
      overline: 'STEP 3 OF 5',
      title: 'Others look after',
      subtitle: list.isEmpty
          ? 'Nothing in Thanal is hidden from you.'
          : 'You won’t see these. That’s on purpose — here’s who to ask.',
      children: [
        if (list.isEmpty)
          const _Note(
            icon: Icons.shield_rounded,
            text: 'You have full access. With it comes responsibility: every '
                'change anyone makes — including yours — is kept in the '
                'activity log.',
          )
        else
          _ItemCard(children: [
            for (final (i, item) in list.indexed)
              _ItemRow(
                item: item,
                last: i == list.length - 1,
                leading: _Bubble(
                    icon: item.icon,
                    background: AppColors.neutralSoft,
                    color: AppColors.textSecondary),
                trailing: const Icon(Icons.lock_outline_rounded,
                    color: AppColors.muted, size: 20),
              ),
          ]),
        if (_guide.askForAccess != null) ...[
          const SizedBox(height: 14),
          _Note(
            icon: Icons.info_outline_rounded,
            text: 'Need more access for your work? Ask '
                '${_guide.askForAccess} to change your role — the app '
                'updates the next time you sign in.',
          ),
        ],
      ],
    );
  }

  Widget _dutiesPage() {
    final g = _guide;
    final text = Theme.of(context).textTheme;
    return _TourPage(
      overline: 'STEP 4 OF 5',
      title: 'Your responsibilities',
      subtitle: 'What the house counts on you for, every day.',
      children: [
        _ItemCard(children: [
          for (final (i, item) in g.duties.indexed)
            _ItemRow(
              item: item,
              last: i == g.duties.length - 1,
              leading: Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration:
                    const BoxDecoration(shape: BoxShape.circle, gradient: _gold),
                child: Text('${i + 1}',
                    style: AppTypography.stat(18)
                        .copyWith(color: Colors.white)),
              ),
            ),
        ]),
        const SizedBox(height: 24),
        Text('HOUSE RULES FOR EVERYONE',
            style: text.labelSmall?.copyWith(color: AppColors.goldDeep)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppColors.sand.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(24),
            border:
                Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              for (final (i, item) in g.houseRules.indexed)
                _ItemRow(
                  item: item,
                  last: i == g.houseRules.length - 1,
                  divider: AppColors.gold.withValues(alpha: 0.25),
                  leading: Icon(item.icon, color: AppColors.goldDeep, size: 24),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _placesPage() {
    final g = _guide;
    return _TourPage(
      overline: 'STEP 5 OF 5',
      title: 'Find your way',
      subtitle: 'Your menu has just these sections.',
      children: [
        _ItemCard(children: [
          for (final (i, item) in g.places.indexed)
            _ItemRow(
              item: item,
              last: i == g.places.length - 1,
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.greenGradient,
                  border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.6), width: 1),
                ),
                child: Icon(item.icon, color: AppColors.sun, size: 21),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        const _Note(
          icon: Icons.replay_rounded,
          text: 'You can open this guide again any time: '
              'Profile → My role & access.',
        ),
      ],
    );
  }

  static String _article(String word) =>
      'aeiou'.contains(word[0].toLowerCase()) ? 'an' : 'a';
}

// ---------------------------------------------------------------- Parts

const _gold = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE6BB72), Color(0xFFB0712A)],
);

Widget _emblem(double size) => Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border:
            Border.all(color: AppColors.gold.withValues(alpha: 0.8), width: 1.4),
        boxShadow: [
          BoxShadow(
              color: AppColors.gold.withValues(alpha: 0.3), blurRadius: 20),
        ],
      ),
      child: BrandMark(size: size, shadow: false),
    );

class _TourPage extends StatelessWidget {
  const _TourPage({
    this.overline,
    this.title,
    this.subtitle,
    required this.children,
  });

  final String? overline;
  final String? title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(builder: (context, c) {
      final side = c.maxWidth > 720 ? 48.0 : 20.0;
      return ListView(
        padding: EdgeInsets.fromLTRB(side, 18, side, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (overline != null) ...[
                    Text(overline!,
                        style: text.labelSmall?.copyWith(
                            color: AppColors.goldDeep, letterSpacing: 1.6)),
                    const SizedBox(height: 6),
                  ],
                  if (title != null) ...[
                    Text(title!, style: AppTypography.serif(32)),
                    const SizedBox(height: 6),
                  ],
                  if (subtitle != null) ...[
                    Text(subtitle!,
                        style: text.bodyLarge
                            ?.copyWith(color: AppColors.textSecondary)),
                    const SizedBox(height: 22),
                  ],
                  ...children,
                ],
              ),
            ),
          ),
        ],
      );
    });
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.surface, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.06),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(children: children),
      );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.leading,
    required this.last,
    this.trailing,
    this.divider,
  });

  final GuideItem item;
  final Widget leading;
  final Widget? trailing;
  final bool last;
  final Color? divider;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(color: divider ?? AppColors.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 44, child: Center(child: leading)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal)),
                const SizedBox(height: 2),
                Text(item.detail,
                    style: text.bodyMedium?.copyWith(
                        color: AppColors.textSecondary, height: 1.35)),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(
      {required this.icon, required this.background, required this.color});
  final IconData icon;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 21),
      );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.goldDeep, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.charcoal, height: 1.45)),
            ),
          ],
        ),
      );
}

class _Fact extends StatelessWidget {
  const _Fact(
      {required this.value,
      required this.label,
      required this.icon,
      required this.onTap});
  final String value;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.goldDeep, size: 20),
                const SizedBox(height: 8),
                Text(value, style: AppTypography.figure(26, height: 1)),
                const SizedBox(height: 4),
                Text(label,
                    maxLines: 2,
                    style: text.bodySmall?.copyWith(
                        color: AppColors.textSecondary, height: 1.25)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  const _RolePill({required this.role, required this.icon});
  final String role;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 16, 7),
        decoration: BoxDecoration(
          gradient: _gold,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
                color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 14),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(role,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

enum _StepState { done, current, todo }

class _SideStep extends StatelessWidget {
  const _SideStep({
    required this.number,
    required this.label,
    required this.state,
    required this.onTap,
  });

  final int number;
  final String label;
  final _StepState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final current = state == _StepState.current;
    final done = state == _StepState.done;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: current ? Colors.white.withValues(alpha: 0.10) : null,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: done || current ? _gold : null,
                border: done || current
                    ? null
                    : Border.all(
                        color: Colors.white.withValues(alpha: 0.4)),
              ),
              child: done
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 18)
                  : Text('$number',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Colors.white
                          .withValues(alpha: current ? 1 : 0.7),
                      fontWeight:
                          current ? FontWeight.w700 : FontWeight.w500)),
            ),
          ],
        ),
      ),
    );
  }
}
