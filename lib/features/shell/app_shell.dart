import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../data/auth/app_role.dart';
import '../../state/app_scope.dart';
import '../donors/donors_screen.dart';
import '../home/presentation/home_screen.dart';
import '../more/more_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/residents_screen.dart';
import '../staff/staff_screen.dart';
import '../visitors/visitors_screen.dart';

enum _Tab { home, residents, visitors, staff, profile }

/// Root scaffold. The tabs follow the signed-in person's role:
///
/// * Super Admin / Manager: Home · Residents · [Donations] · Staff · Profile
/// * Nurse:                 Home · Residents · [Visitors]  · Staff · Profile
/// * Front office:          Home · Visitors  · [Donations] · Residents · Profile
///
/// Tabs stay alive and cross-fade; Android back returns to Home.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  final _visited = <int>{0};

  static List<_Tab> _tabsFor(AppRole role) => switch (role) {
        AppRole.frontOffice => const [
            _Tab.home, _Tab.visitors, _Tab.residents, _Tab.profile,
          ],
        _ => const [_Tab.home, _Tab.residents, _Tab.staff, _Tab.profile],
      };

  static NavDestination _destination(_Tab t) => switch (t) {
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
        _Tab.staff => const NavDestination(
            label: 'Staff',
            icon: Icons.diversity_3_outlined,
            activeIcon: Icons.diversity_3_rounded),
        _Tab.profile => const NavDestination(
            label: 'Profile',
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded),
      };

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
            onOpenResident: (id) => ResidentProfileScreen.open(context, id),
            onOpenProfile: () => _selectTab(tabs, _Tab.profile),
          ),
        _Tab.residents => const ResidentsScreen(),
        _Tab.visitors => const VisitorsScreen(asTab: true),
        _Tab.staff => const StaffScreen(),
        _Tab.profile => const MoreScreen(),
      };

  @override
  Widget build(BuildContext context) {
    final role = AppScope.of(context).auth.role;
    final tabs = _tabsFor(role);
    final donations = role.seesDonations;

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            for (var i = 0; i < tabs.length; i++)
              if (_visited.contains(i))
                _FadeThroughTab(active: i == _index, child: _page(tabs, i)),
          ],
        ),
        bottomNavigationBar: FloatingNavBar(
          destinations: [for (final t in tabs) _destination(t)],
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
      ),
    );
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
