import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../state/app_scope.dart';
import '../home/presentation/widgets/brand_mark.dart';
import '../shell/app_shell.dart';
import 'lock_screen.dart';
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
    final app = AppScope.of(context);
    final auth = app.auth;
    final me = auth.current;

    final Widget child;
    if (!auth.ready) {
      child = _splash;
    } else if (me == null) {
      child = const SignInScreen(key: ValueKey('sign-in'));
    } else if (me.mustSetPin) {
      child = const SignInScreen(key: ValueKey('set-pin'), setup: true);
    } else if (app.lock.attachedFor != me.id) {
      // Reading the fingerprint setting — never flash the app open first.
      child = _splash;
    } else {
      // A fresh shell per person and role.
      child = AppShell(key: ValueKey('${me.id}-${me.role.key}'));
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: child,
    );
  }
}

/// Puts the fingerprint lock on top of every page (including pages opened
/// on top of the tabs), so nothing shows through while locked.
class LockLayer extends StatelessWidget {
  const LockLayer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final me = app.auth.current;
    final locked = app.lock.locked && me != null && !me.mustSetPin;
    return Stack(
      children: [
        ExcludeSemantics(
          excluding: locked,
          child: AbsorbPointer(absorbing: locked, child: child),
        ),
        if (locked)
          Positioned.fill(
            child: Navigator(
              key: const ValueKey('lock-navigator'),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => const LockScreen(),
                transitionDuration: Duration.zero,
              ),
            ),
          ),
      ],
    );
  }
}
