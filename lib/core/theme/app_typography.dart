import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Manrope for display & headings, Inter for reading text.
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

  /// Editorial serif for Home display moments (greeting, section titles,
  /// headline figures).
  static TextStyle serif(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color color = AppColors.charcoal,
    double height = 1.12,
    FontStyle style = FontStyle.normal,
    double letterSpacing = -0.3,
  }) =>
      GoogleFonts.playfairDisplay(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        fontStyle: style,
        letterSpacing: letterSpacing,
      ).copyWith(fontFamilyFallback: emojiFallback);

  /// Tabular numerals for statistics (Manrope figures stay aligned).
  static TextStyle stat(double size) => _manrope(size, FontWeight.w700,
          height: 1.0, letterSpacing: -1.0)
      .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
