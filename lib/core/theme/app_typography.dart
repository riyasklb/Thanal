import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Manrope for display, headings and numbers; Inter for reading text.
abstract final class AppTypography {
  /// Where to find 🎂 🎉 🙏 when the text font has none: Apple's font on
  /// iPhone/iPad, Google's on Android. Without it iOS can show a "?" box.
  static const emojiFallback = ['Apple Color Emoji', 'Noto Color Emoji'];

  static TextStyle _manrope(double size, FontWeight weight,
          {double height = 1.2, double letterSpacing = 0, Color? color}) =>
      GoogleFonts.manrope(
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        color: color ?? AppColors.charcoal,
      ).copyWith(fontFamilyFallback: emojiFallback);

  static TextStyle _inter(double size, FontWeight weight,
          {double height = 1.45, double letterSpacing = 0, Color? color}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        color: color ?? AppColors.charcoal,
      ).copyWith(fontFamilyFallback: emojiFallback);

  static TextTheme textTheme() => TextTheme(
        // Display — hero heading & big numbers
        displaySmall: _manrope(32, FontWeight.w700,
            height: 1.12, letterSpacing: -0.9),
        // Headlines — section titles
        headlineSmall: _manrope(22, FontWeight.w700,
            height: 1.2, letterSpacing: -0.4),
        titleLarge: _manrope(19, FontWeight.w700, letterSpacing: -0.3),
        titleMedium: _manrope(16, FontWeight.w700, letterSpacing: -0.2),
        titleSmall: _manrope(14.5, FontWeight.w600, letterSpacing: -0.1),
        // Body
        bodyLarge: _inter(16, FontWeight.w400,
            height: 1.5, color: AppColors.textSecondary),
        bodyMedium: _inter(14, FontWeight.w400,
            color: AppColors.textSecondary),
        bodySmall: _inter(12.5, FontWeight.w400,
            color: AppColors.textSecondary),
        // Labels
        labelLarge: _inter(14, FontWeight.w600, height: 1.2),
        labelMedium: _inter(12.5, FontWeight.w600, height: 1.2),
        labelSmall: _inter(11, FontWeight.w600,
            height: 1.2, letterSpacing: 1.1, color: AppColors.goldDeep),
      );

  /// Display headings — greetings, page titles, names, section titles.
  /// Was an editorial serif (Playfair Display); now the app's own sans
  /// (Manrope) throughout, so every screen reads in one plain, modern type.
  /// Kept as its own style (same name and options) so headings stay
  /// distinct by weight and size, and the type can be changed in one place.
  static TextStyle serif(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color color = AppColors.charcoal,
    double height = 1.12,
    FontStyle style = FontStyle.normal,
    double letterSpacing = -0.3,
  }) =>
      GoogleFonts.manrope(
        fontSize: size,
        // Manrope is lighter than Playfair at the same weight: one step up.
        fontWeight: _heavier(weight),
        color: color,
        height: height,
        fontStyle: style,
        // Big headings sit tighter, like the rest of the app.
        letterSpacing: size >= 28 ? -0.8 : size >= 20 ? -0.4 : letterSpacing.clamp(-0.3, 0.2),
      ).copyWith(
        fontFamilyFallback: emojiFallback,
        fontFeatures: const [FontFeature.liningFigures()],
      );

  static FontWeight _heavier(FontWeight w) => switch (w) {
        FontWeight.w400 || FontWeight.w500 => FontWeight.w600,
        FontWeight.w600 => FontWeight.w700,
        _ => FontWeight.w800,
      };

  /// Big standalone numbers — counts, totals, amounts, dates, pass numbers:
  /// a clean, even sans with digits that line up, so ₹1,500 and 36 read at
  /// a glance. Same named options as [serif], so either can be swapped in.
  static TextStyle figure(
    double size, {
    FontWeight weight = FontWeight.w800,
    Color color = AppColors.charcoal,
    double height = 1.1,
  }) =>
      GoogleFonts.manrope(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: size >= 24 ? -0.8 : -0.3,
      ).copyWith(
        fontFamilyFallback: emojiFallback,
        fontFeatures: const [FontFeature.liningFigures(), FontFeature.tabularFigures()],
      );

  /// Tabular numerals for statistics (Manrope figures stay aligned).
  static TextStyle stat(double size) => _manrope(size, FontWeight.w700,
          height: 1.0, letterSpacing: -1.0)
      .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
