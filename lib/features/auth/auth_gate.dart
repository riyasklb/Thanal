import 'package:flutter/material.dart';

import '../../state/app_scope.dart';
import '../onboarding/welcome_tour.dart';
import '../shell/app_shell.dart';
import '../splash/splash_screen.dart';
import 'sign_in_screen.dart';

/// Sign-in page until someone is signed in (and has their own PIN), then
/// the app for their role. The splash plays first, and stays until both its
/// short intro has finished and the sign-in check is done.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _introDone = false;

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final me = auth.current;

    final Widget child;
    if (!auth.ready || !_introDone) {
      child = SplashScreen(
        key: const ValueKey('splash'),
        onIntroDone: () => setState(() => _introDone = true),
      );
    } else if (me == null) {
      child = const SignInScreen(key: ValueKey('sign-in'));
    } else if (me.mustSetPin) {
      child = const SignInScreen(key: ValueKey('set-pin'), setup: true);
    } else {
      // A fresh shell per person and role — with a short guide to that
      // role the first time they open it on this device.
      child = WelcomeGate(
        key: ValueKey('${me.id}-${me.role.key}'),
        account: me,
        child: const AppShell(),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: child,
    );
  }
}
