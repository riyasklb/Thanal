import 'package:flutter/material.dart';

import 'core/config/supabase_config.dart';
import 'core/layout/keyboard.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/offline_banner.dart';
import 'core/widgets/toast.dart';
import 'features/auth/auth_gate.dart';
import 'state/app_scope.dart';

class ThanalApp extends StatefulWidget {
  const ThanalApp({super.key});

  @override
  State<ThanalApp> createState() => _ThanalAppState();
}

class _ThanalAppState extends State<ThanalApp> {
  final _state = AppState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle,
      child: MaterialApp(
        title: SupabaseConfig.isProd ? 'Thanal' : 'Thanal UAT',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        // Honour large text, but cap it so layouts stay composed.
        builder: (context, child) => AppScope(
          state: _state,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            // Toasts float above every page, sheet and dialog; the offline
            // banner above those.
            child: KeyboardInset.watch(
                context,
                _EnvRibbon(
                    child: OfflineBanner(child: ToastLayer(child: child!)))),
          ),
        ),
        home: const AuthGate(),
      ),
    );
  }
}


/// An orange "UAT" ribbon in the corner of every screen of the testing
/// app, so nobody enters real residents into it by mistake. Not shown in
/// the live (prod) app.
class _EnvRibbon extends StatelessWidget {
  const _EnvRibbon({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (SupabaseConfig.isProd) return child;
    return Banner(
      message: 'UAT',
      location: BannerLocation.topEnd,
      color: const Color(0xFFE07B1F),
      textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2),
      child: child,
    );
  }
}
