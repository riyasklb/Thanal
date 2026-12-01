import 'package:flutter/material.dart';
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
        title: 'Thanal',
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
                context, OfflineBanner(child: ToastLayer(child: child!))),
          ),
        ),
        home: const AuthGate(),
      ),
    );
  }
}
