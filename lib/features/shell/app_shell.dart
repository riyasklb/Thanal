import 'package:flutter/material.dart';
import '../../core/layout/keyboard.dart';
import 'package:flutter/services.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/push/push_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../core/widgets/side_nav.dart';
import '../../data/auth/app_role.dart';
import '../../state/app_scope.dart';
import '../donors/donor_profile_screen.dart';
import '../donors/donors_screen.dart';
import '../events/events_screen.dart';
import '../overview/overview_screen.dart';
import '../../data/care/care_models.dart' show handoverEnabled;
import '../care/care_today_screen.dart';
import '../assets/assets_screen.dart';
import '../chat/chats_screen.dart';
import '../rooms/rooms_screen.dart';
import '../search/global_search_screen.dart';
import '../home/presentation/home_screen.dart';
import '../more/more_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/residents_screen.dart';
import '../team/team_screen.dart';
import '../visitors/visitors_screen.dart';

enum _Tab { home, residents, visitors, team, profile }

/// Root scaffold. The tabs follow the signed-in person's role:
///
/// * Super Admin / Manager: Home · Residents · [Donations] · Team · Profile
/// * Nurse:                 Home · Residents · [Visitors]  · Team · Profile
/// * Front office:          Home · Visitors  · [Donations] · Residents · Profile
///
/// Phones get the floating bottom bar; tablets (≥ 720 wide) get a left
/// menu with the same sections plus Visitors / Donations where allowed.
/// Tabs stay alive and cross-fade; Android back returns to Home.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

/// One line of the tablet menu: a tab, or a screen it opens.
class _SideEntry {
  const _SideEntry(this.item, {this.tab, this.open});

  final SideNavItem item;
  final _Tab? tab;
  final void Function(BuildContext context)? open;
}

class _AppShellState extends State<AppShell> {
  static const _sheetRadius = 40.0;
  int _index = 0;
  final _visited = <int>{0};

  /// Tablets: screens opened from a tab (a resident, Donations, a staff
  /// profile…) stack inside the cream page so the menu always stays.
  final _contentNav = GlobalKey<NavigatorState>();
  final _hero = HeroController();
  late final _stack = _StackObserver(_onStackChanged);

  /// Screens open on top of the tabs (tablet only).
  int _depth = 0;

  /// Menu line opened as a screen (Donations / Visitors), while it is open.
  String? _openLabel;

  void _onStackChanged(int depth) {
    if (!mounted) return;
    setState(() {
      _depth = depth;
      if (depth == 0) _openLabel = null;
    });
  }

  /// Where tablet screens are pushed (falls back to the app navigator).
  BuildContext get _pushContext => _contentNav.currentContext ?? context;

  @override
  void initState() {
    super.initState();
    PushService.instance.opened.addListener(_openPush);
    // Thanal may have been opened by tapping a notification before the
    // shell existed (closed app, or still on the sign-in page).
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPush());
  }

  @override
  void dispose() {
    PushService.instance.opened.removeListener(_openPush);
    _hero.dispose();
    super.dispose();
  }

  /// A tapped notification: open the screen it is about. On tablets it
  /// opens inside the cream page, so the side menu stays.
  void _openPush() {
    final tap = PushService.instance.opened.value;
    if (tap == null || !mounted) return;
    PushService.instance.opened.value = null;
    final role = AppScope.of(context).auth.role;
    switch (tap.kind) {
      case 'handover' when role.seesCare && handoverEnabled:
        CareTodayScreen.open(_pushContext);
      case 'request':
        TeamScreen.open(_pushContext, requests: true);
      case 'chat':
        if (Breakpoints.useSidebar(context)) setState(() => _openLabel = 'Chats');
        ChatsScreen.open(_pushContext,
            thread: tap.id, fromMenu: Breakpoints.useSidebar(context));
      case 'event':
        // Given a checklist item, or put in charge of an event.
        AppScope.read(context).events.load();
        EventsScreen.open(_pushContext, eventId: tap.id);
      case 'donor' when role.seesDonations:
        // A donor arrived on their birthday or another special day.
        AppScope.read(context).guests.load(quiet: true);
        DonorProfileScreen.open(_pushContext, tap.id ?? '');
      case 'asset':
        // An urgent repair (managers), or a problem you reported is fixed.
        AppScope.read(context).assets.load();
        if (Breakpoints.useSidebar(context)) setState(() => _openLabel = 'Assets');
        AssetsScreen.open(_pushContext,
            assetId: tap.id, fromMenu: Breakpoints.useSidebar(context));
    }
  }

  /// Closes screens opened on top of the tabs, one by one, the same way
  /// the back button would — so a half-filled admission still asks before
  /// it is thrown away. False when a screen stayed open.
  Future<bool> _closeOpenScreens() async {
    final nav = _contentNav.currentState;
    if (nav == null) return true;
    while (nav.canPop()) {
      final before = _topRoute(nav);
      await nav.maybePop();
      if (!mounted) return false;
      if (nav.canPop() && identical(_topRoute(nav), before)) return false;
    }
    return true;
  }

  static Route<dynamic>? _topRoute(NavigatorState nav) {
    Route<dynamic>? top;
    nav.popUntil((r) {
      top = r;
      return true;
    });
    return top;
  }

  static List<_Tab> _tabsFor(AppRole role) => switch (role) {
        AppRole.frontOffice => const [
            _Tab.home, _Tab.visitors, _Tab.residents, _Tab.profile,
          ],
        _ => const [_Tab.home, _Tab.residents, _Tab.team, _Tab.profile],
      };

  static NavDestination _destination(_Tab t, {int teamBadge = 0}) =>
      switch (t) {
        _Tab.home => const NavDestination(
            label: 'Home',
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded),
        _Tab.residents => const NavDestination(
            label: 'Residents',
            icon: Icons.people_outline_rounded,
            activeIcon: Icons.people_rounded),
        _Tab.visitors => const NavDestination(
            label: 'Visitors',
            icon: Icons.how_to_reg_outlined,
            activeIcon: Icons.how_to_reg_rounded),
        _Tab.team => NavDestination(
            label: 'Team',
            icon: Icons.groups_2_outlined,
            activeIcon: Icons.groups_2_rounded,
            badge: teamBadge),
        _Tab.profile => const NavDestination(
            label: 'Profile',
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded),
      };

  static SideNavItem _side(NavDestination d) => SideNavItem(
      label: d.label, icon: d.icon, activeIcon: d.activeIcon, badge: d.badge);

  /// Home · Residents · Visitors · Donations · Staff · Profile — only what
  /// this role may use.
  static List<_SideEntry> _menuFor(AppRole role, List<_Tab> tabs,
      {int teamBadge = 0, int chatBadge = 0, int assetBadge = 0}) {
    _SideEntry tab(_Tab t) =>
        _SideEntry(_side(_destination(t, teamBadge: teamBadge)), tab: t);
    return [
      tab(_Tab.home),
      if (role.seesOverview)
        _SideEntry(
          const SideNavItem(
              label: 'Overview',
              icon: Icons.insights_outlined,
              activeIcon: Icons.insights_rounded),
          open: (c) => OverviewScreen.open(c, fromMenu: true),
        ),
      if (role.seesCare)
        _SideEntry(
          const SideNavItem(
              label: 'Care',
              icon: Icons.medical_services_outlined,
              activeIcon: Icons.medical_services_rounded),
          open: (c) => CareTodayScreen.open(c, fromMenu: true),
        ),
      if (role.searchesPeople)
        _SideEntry(
          const SideNavItem(
              label: 'Search',
              icon: Icons.search_rounded,
              activeIcon: Icons.manage_search_rounded),
          open: (c) => GlobalSearchScreen.open(c, fromMenu: true),
        ),
      if (tabs.contains(_Tab.residents)) tab(_Tab.residents),
      if (role.seesRooms)
        _SideEntry(
          const SideNavItem(
              label: 'Rooms',
              icon: Icons.bedroom_parent_outlined,
              activeIcon: Icons.bedroom_parent_rounded),
          open: (c) => RoomsScreen.open(c, fromMenu: true),
        ),
      if (tabs.contains(_Tab.visitors))
        tab(_Tab.visitors)
      else if (role.seesVisitors)
        _SideEntry(_side(_destination(_Tab.visitors)),
            open: (c) => VisitorsScreen.open(c, fromMenu: true)),
      if (role.seesDonations)
        _SideEntry(
          const SideNavItem(
              label: 'Donations',
              icon: Icons.volunteer_activism_outlined,
              activeIcon: Icons.volunteer_activism_rounded),
          open: (c) => DonorsScreen.open(c, fromMenu: true),
        ),
      if (tabs.contains(_Tab.team))
        tab(_Tab.team)
      else
        _SideEntry(_side(_destination(_Tab.team, teamBadge: teamBadge)),
            open: (c) => TeamScreen.open(c, fromMenu: true)),
      _SideEntry(
        SideNavItem(
            label: 'Chats',
            icon: Icons.chat_bubble_outline_rounded,
            activeIcon: Icons.chat_bubble_rounded,
            badge: chatBadge),
        open: (c) => ChatsScreen.open(c, fromMenu: true),
      ),
      _SideEntry(
        SideNavItem(
            label: 'Assets',
            icon: Icons.chair_outlined,
            activeIcon: Icons.chair_rounded,
            badge: assetBadge),
        open: (c) => AssetsScreen.open(c, fromMenu: true),
      ),
      tab(_Tab.profile),
    ];
  }

  void _select(int i) => setState(() {
        _index = i;
        _visited.add(i);
      });

  void _selectTab(List<_Tab> tabs, _Tab t) {
    final i = tabs.indexOf(t);
    if (i >= 0) _select(i);
  }

  Widget _page(List<_Tab> tabs, int i) => switch (tabs[i]) {
        _Tab.home => HomeScreen(
            onOpenResidents: () => _selectTab(tabs, _Tab.residents),
            onOpenResident: (id) =>
                ResidentProfileScreen.open(_pushContext, id),
            onOpenProfile: () => _selectTab(tabs, _Tab.profile),
          ),
        _Tab.residents => const ResidentsScreen(),
        _Tab.visitors => const VisitorsScreen(asTab: true),
        _Tab.team => const TeamScreen(),
        _Tab.profile => const MoreScreen(),
      };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final role = app.auth.role;
    final tabs = _tabsFor(role);
    final donations = role.seesDonations;

    final pages = Stack(
      children: [
        for (var i = 0; i < tabs.length; i++)
          if (_visited.contains(i))
            _FadeThroughTab(active: i == _index, child: _page(tabs, i)),
      ],
    );

    final Widget scaffold;
    if (Breakpoints.useSidebar(context)) {
      final menu = _menuFor(role, tabs,
          teamBadge: app.team.badge,
          chatBadge: app.chat.unreadChats,
          // Problems waiting: only for the people who fix them.
          assetBadge: role.managesRooms ? app.assets.badge : 0);
      // Home's photo runs under the status bar: light icons there.
      final onHome = tabs[_index] == _Tab.home && _depth == 0;
      scaffold = AnnotatedRegion<SystemUiOverlayStyle>(
        value: onHome
            ? AppTheme.overlayStyle.copyWith(
                statusBarIconBrightness: Brightness.light,
                statusBarBrightness: Brightness.dark)
            : AppTheme.overlayStyle,
        child: Scaffold(
        backgroundColor: SideNav.color,
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: SideNav.background),
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IgnoreKeyboard(
              child: SideNav(
              items: [for (final e in menu) e.item],
              selectedIndex: _openLabel != null
                  ? menu.indexWhere((e) => e.item.label == _openLabel)
                  : menu.indexWhere((e) => e.tab == tabs[_index]),
              onSelected: (i) async {
                final e = menu[i];
                if (!await _closeOpenScreens() || !mounted) return;
                if (e.tab != null) {
                  setState(() => _openLabel = null);
                  _selectTab(tabs, e.tab!);
                } else {
                  setState(() => _openLabel = e.item.label);
                  e.open!(_pushContext);
                }
              },
            ),
            ),
            Expanded(
              // The page is a cream sheet with soft curved corners resting
              // on the green.
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(_sheetRadius)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 32,
                      offset: const Offset(-8, 0),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(_sheetRadius)),
                  child: ColoredBox(
                    color: AppColors.ivory,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeLeft: true,
                      // With the keyboard up, pages scroll as a whole
                      // instead of overflowing.
                      child: RoomToType(
                        child: HeroControllerScope(
                        controller: _hero,
                        child: Navigator(
                          key: _contentNav,
                          observers: [_stack],
                          pages: [
                            MaterialPage<void>(
                                key: const ValueKey('tabs'), child: pages),
                          ],
                          onDidRemovePage: (_) {},
                        ),
                      ),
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
    } else {
      scaffold = Scaffold(
        extendBody: true,
        body: pages,
        bottomNavigationBar: FloatingNavBar(
          destinations: [
            for (final t in tabs) _destination(t, teamBadge: app.team.badge)
          ],
          selectedIndex: _index,
          onSelected: _select,
          // Donations for the desk and managers; family visits for nurses.
          onCenterTap: donations
              ? () => DonorsScreen.open(context)
              : () => VisitorsScreen.open(context),
          centerLabel: donations ? 'Donations' : 'Visitors',
          centerIcon: donations
              ? Icons.volunteer_activism_outlined
              : Icons.how_to_reg_outlined,
        ),
      );
    }

    return PopScope(
      canPop: _index == 0 && _depth == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_depth > 0) {
          _contentNav.currentState?.maybePop();
        } else {
          _select(0);
        }
      },
      child: scaffold,
    );
  }
}

/// Counts the screens stacked above the tabs in the tablet page.
class _StackObserver extends NavigatorObserver {
  _StackObserver(this.onChanged);

  final void Function(int depth) onChanged;
  final _routes = <Route<dynamic>>[];

  bool _scheduled = false;

  void _report() {
    if (_scheduled) return;
    _scheduled = true;
    // Wait for the navigator to settle (a pop followed by a push counts
    // once), then rebuild the shell.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      final depth = _routes.whereType<PageRoute<dynamic>>().length - 1;
      onChanged(depth < 0 ? 0 : depth);
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _report();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _report();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _report();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _routes.remove(oldRoute);
    if (newRoute != null) _routes.add(newRoute);
    _report();
  }
}

class _FadeThroughTab extends StatelessWidget {
  const _FadeThroughTab({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const duration = Duration(milliseconds: 220);
    // The fade runs on the shell's ticker (outside TickerMode) so an
    // outgoing tab always finishes fading out. Only the tab's own
    // animations are paused while it's hidden.
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: AnimatedOpacity(
            opacity: active ? 1 : 0,
            duration: duration,
            curve: Curves.easeOut,
            child: AnimatedScale(
              scale: active ? 1 : 0.985,
              duration: duration,
              curve: Curves.easeOutCubic,
              child: TickerMode(
                enabled: active,
                // Opaque page background so tabs never show through
                // each other, even mid-transition.
                child: ColoredBox(color: AppColors.ivory, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
