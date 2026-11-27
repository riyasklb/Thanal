import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Consistent bottom sheet: drag handle, serif title, scrollable body that
/// lifts above the keyboard, safe-area aware.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.ivory,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (sheet) {
      final text = Theme.of(sheet).textTheme;
      return Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(AppSpacing.gutter, 0, AppSpacing.gutter,
              MediaQuery.paddingOf(sheet).bottom + AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.serif(24)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle, style: text.bodyMedium),
              ],
              const SizedBox(height: AppSpacing.lg),
              builder(sheet),
            ],
          ),
        ),
      );
    },
  );
}

/// Primary button that runs an async action: shows a spinner, disables
/// itself while busy, and surfaces the error message inline if it fails.
class AsyncButton extends StatefulWidget {
  const AsyncButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
  });

  final String label;
  final IconData? icon;
  final bool danger;

  /// Return normally on success; throw to show an error.
  final Future<void> Function()? onPressed;

  @override
  State<AsyncButton> createState() => _AsyncButtonState();
}

class _AsyncButtonState extends State<AsyncButton> {
  bool _busy = false;
  String? _error;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onPressed!();
      HapticFeedback.mediumImpact();
    } catch (e) {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bg = widget.danger ? AppColors.attention : AppColors.forest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.attentionSoft,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 18, color: AppColors.attention),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(_error!,
                      style: text.bodySmall
                          ?.copyWith(color: AppColors.attention)),
                ),
              ],
            ),
          ),
        FilledButton(
          onPressed: widget.onPressed == null || _busy ? null : _run,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: bg,
            foregroundColor: AppColors.ivory,
            disabledBackgroundColor: bg.withValues(alpha: 0.5),
            disabledForegroundColor: AppColors.ivory,
            shape: const StadiumBorder(),
            textStyle: text.labelLarge?.copyWith(fontSize: 15),
          ),
          child: _busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: AppColors.ivory),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon, size: 19),
                      const SizedBox(width: 8),
                    ],
                    Text(widget.label),
                  ],
                ),
        ),
      ],
    );
  }
}
