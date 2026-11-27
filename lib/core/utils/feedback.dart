import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../widgets/floating_nav_bar.dart';

/// Lightweight "coming soon" toast that floats above the nav capsule.
void showSoon(BuildContext context, String feature) {
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text('$feature is coming in the next release.'),
      margin: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        FloatingNavBar.occupiedHeight(context) - AppSpacing.xs,
      ),
      duration: const Duration(seconds: 2),
    ),
  );
}
