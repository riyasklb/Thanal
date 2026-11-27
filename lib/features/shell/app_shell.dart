import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../home/presentation/home_screen.dart';
import '../more/more_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/residents_screen.dart';
import '../shared/quick_capture_sheet.dart';
import 'placeholder_tab.dart';

/// Root scaffold: Home · Residents · [lotus] · Staff · Schedule.
/// The full module menu opens from the profile photo on Home.
/// Tabs stay alive and cross-fade; Android back returns to Home.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  final _visited = <int>{0};

  static const _destinations = [
    NavDestination(
        label: 'Home',
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded),
    NavDestination(
        label: 'Residents',
        icon: Icons.people_outline_rounded,
        activeIcon: Icons.people_rounded),
    NavDestination(
        label: 'Staff',
        icon: Icons.diversity_3_outlined,
        activeIcon: Icons.diversity_3_rounded),
    NavDestination(
        label: 'Schedule',
        icon: Icons.calendar_month_outlined,
        activeIcon: Icons.calendar_month_rounded),
  ];

  void _select(int i) => setState(() {
        _index = i;
        _visited.add(i);
      });

  void _openResident(String id) => ResidentProfileScreen.open(context, id);

  void _openMenu() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const MoreScreen(standalone: true),
      ));

  Widget _page(int i) => switch (i) {
        0 => HomeScreen(
            onOpenResidents: () => _select(1),
            onOpenResident: _openResident,
            onOpenProfile: _openMenu,
          ),
        1 => const ResidentsScreen(),
        2 => const PlaceholderTab(
            title: 'Staff',
            icon: Icons.diversity_3_outlined,
            message: 'Duty rosters, attendance and shift handover notes.',
          ),
        _ => const PlaceholderTab(
            title: 'Schedule',
            icon: Icons.calendar_month_outlined,
            message: 'Doctor rounds, therapy, visits and celebrations.',
          ),
      };

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            for (var i = 0; i < _destinations.length; i++)
              if (_visited.contains(i))
                _FadeThroughTab(active: i == _index, child: _page(i)),
          ],
        ),
        bottomNavigationBar: FloatingNavBar(
          destinations: _destinations,
          selectedIndex: _index,
          onSelected: _select,
          onCenterTap: () => showQuickCapture(context),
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
