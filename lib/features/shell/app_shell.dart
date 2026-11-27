import 'package:flutter/material.dart';

import '../../core/widgets/floating_nav_bar.dart';
import '../../state/app_scope.dart';
import '../home/presentation/home_screen.dart';
import '../more/more_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/residents_screen.dart';
import '../shared/quick_capture_sheet.dart';
import 'placeholder_tab.dart';

/// Root scaffold: Today · Residents · [+] · Schedule · More.
/// Tabs stay alive and cross-fade; Android back returns to Today.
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
        label: 'Today',
        icon: Icons.wb_sunny_outlined,
        activeIcon: Icons.wb_sunny_rounded),
    NavDestination(
        label: 'Residents',
        icon: Icons.people_outline_rounded,
        activeIcon: Icons.people_rounded),
    NavDestination(
        label: 'Schedule',
        icon: Icons.calendar_today_outlined,
        activeIcon: Icons.calendar_today_rounded),
    NavDestination(
        label: 'More',
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded),
  ];

  void _select(int i) => setState(() {
        _index = i;
        _visited.add(i);
      });

  void _openResident(String id) {
    final resident = AppScope.read(context).residentById(id);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ResidentProfileScreen(resident: resident),
    ));
  }

  Widget _page(int i) => switch (i) {
        0 => HomeScreen(
            onOpenResidents: () => _select(1),
            onOpenResident: _openResident,
            onOpenSchedule: () => _select(2),
            onOpenProfile: () => _select(3),
          ),
        1 => const ResidentsScreen(),
        2 => const PlaceholderTab(
            title: 'Schedule',
            icon: Icons.calendar_month_outlined,
            message:
                'Doctor rounds, therapy, hearings and visits across every home.',
          ),
        _ => const MoreScreen(),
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
    const duration = Duration(milliseconds: 240);
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: TickerMode(
            enabled: active,
            child: AnimatedOpacity(
              opacity: active ? 1 : 0,
              duration: duration,
              curve: Curves.easeOut,
              child: AnimatedScale(
                scale: active ? 1 : 0.985,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
