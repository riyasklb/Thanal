import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static ThemeData light() {
    final textTheme = AppTypography.textTheme();
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: AppColors.ivory,
      secondary: AppColors.gold,
      onSecondary: AppColors.forest,
      surface: AppColors.ivory,
      onSurface: AppColors.charcoal,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.hairline,
      outlineVariant: AppColors.hairline,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.ivory,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      highlightColor: Colors.transparent,
      dividerTheme: const DividerThemeData(
        color: AppColors.hairline,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.forest,
        contentTextStyle:
            textTheme.bodyMedium?.copyWith(color: AppColors.ivory),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: const AppBarTheme(
        systemOverlayStyle: overlayStyle,
      ),
      datePickerTheme: _datePicker(textTheme),
      timePickerTheme: _timePicker(textTheme),
    );
  }

  static WidgetStateProperty<Color?> _pick(
          {required Color selected, required Color normal, Color? disabled}) =>
      WidgetStateProperty.resolveWith((s) {
        if (s.contains(WidgetState.disabled)) return disabled;
        if (s.contains(WidgetState.selected)) return selected;
        return normal;
      });

  /// The clock wants a Color that changes when selected (WidgetStateColor).
  static Color _pickColor({required Color selected, required Color normal}) =>
      WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? selected : normal);

  static final _okButton = TextButton.styleFrom(
    backgroundColor: AppColors.forest,
    foregroundColor: AppColors.ivory,
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
  );
  static final _cancelButton = TextButton.styleFrom(
    foregroundColor: AppColors.textSecondary,
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
  );

  /// Every calendar in the app: cream card, green selected day, a gold ring
  /// on today, faded days that can't be chosen.
  static DatePickerThemeData _datePicker(TextTheme t) => DatePickerThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        headerBackgroundColor: AppColors.forest,
        headerForegroundColor: AppColors.ivory,
        headerHelpStyle: t.labelMedium
            ?.copyWith(letterSpacing: 1.4, fontWeight: FontWeight.w700),
        headerHeadlineStyle:
            AppTypography.serif(32, color: AppColors.ivory),
        weekdayStyle: t.labelMedium?.copyWith(
            color: AppColors.muted, fontWeight: FontWeight.w700),
        dayStyle: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
        dayForegroundColor: _pick(
          selected: AppColors.ivory,
          normal: AppColors.charcoal,
          disabled: AppColors.muted.withValues(alpha: 0.35),
        ),
        dayBackgroundColor:
            _pick(selected: AppColors.forest, normal: Colors.transparent),
        dayOverlayColor: WidgetStatePropertyAll(
            AppColors.forest.withValues(alpha: 0.08)),
        todayForegroundColor: _pick(
          selected: AppColors.ivory,
          normal: AppColors.goldDeep,
          disabled: AppColors.muted.withValues(alpha: 0.35),
        ),
        todayBackgroundColor:
            _pick(selected: AppColors.forest, normal: Colors.transparent),
        todayBorder: const BorderSide(color: AppColors.gold, width: 1.6),
        yearStyle: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
        yearForegroundColor: _pick(
          selected: AppColors.ivory,
          normal: AppColors.charcoal,
          disabled: AppColors.muted.withValues(alpha: 0.35),
        ),
        yearBackgroundColor:
            _pick(selected: AppColors.forest, normal: Colors.transparent),
        subHeaderForegroundColor: AppColors.charcoal,
        dividerColor: AppColors.hairline,
        cancelButtonStyle: _cancelButton,
        confirmButtonStyle: _okButton,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.hairline),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.hairline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
          ),
        ),
      );

  /// Every clock in the app, in the same colours.
  static TimePickerThemeData _timePicker(TextTheme t) => TimePickerThemeData(
        backgroundColor: AppColors.card,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        helpTextStyle: t.labelMedium?.copyWith(
            color: AppColors.goldDeep,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700),
        hourMinuteShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg)),
        hourMinuteColor:
            _pickColor(selected: AppColors.forest, normal: AppColors.cream),
        hourMinuteTextColor:
            _pickColor(selected: AppColors.ivory, normal: AppColors.charcoal),
        dialBackgroundColor: AppColors.cream,
        dialHandColor: AppColors.forest,
        dialTextColor:
            _pickColor(selected: AppColors.ivory, normal: AppColors.charcoal),
        dayPeriodShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md)),
        dayPeriodBorderSide: const BorderSide(color: AppColors.hairline),
        dayPeriodColor:
            _pickColor(selected: AppColors.sand, normal: Colors.transparent),
        dayPeriodTextColor:
            _pickColor(selected: AppColors.goldDeep, normal: AppColors.textSecondary),
        entryModeIconColor: AppColors.muted,
        cancelButtonStyle: _cancelButton,
        confirmButtonStyle: _okButton,
      );

  /// Dark status-bar icons on ivory; transparent bars for edge-to-edge.
  static const overlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
}
