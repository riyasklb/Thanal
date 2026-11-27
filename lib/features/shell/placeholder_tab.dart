import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/floating_nav_bar.dart';

/// Elegant stand-in for tabs that are not designed yet.
class PlaceholderTab extends StatelessWidget {
  const PlaceholderTab({
    super.key,
    required this.title,
    required this.icon,
    required this.message,
  });

  final String title;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter, AppSpacing.lg, AppSpacing.gutter, 0),
            child: Semantics(
              header: true,
              child: Text(title, style: text.displaySmall),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(
                    bottom: FloatingNavBar.occupiedHeight(context)),
                child: EmptyState(
                  icon: icon,
                  title: '$title is on its way',
                  message: message,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
