import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../state/app_scope.dart';
import '../home/presentation/widgets/brand_mark.dart';
import '../onboarding/welcome_tour.dart';
import '../shell/app_shell.dart';
import 'sign_in_screen.dart';

/// Sign-in page until someone is signed in (and has their own PIN), then
/// the app for their role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  static const _splash = ColoredBox(
    key: ValueKey('splash'),
    color: AppColors.ivory,
    child: Center(child: BrandMark(size: 76)),
  );

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final me = auth.current;

    final Widget child;
    if (!auth.ready) {
      child = _splash;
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
      duration: const Duration(milliseconds: 300),
      child: child,
    );
  }
}
