import 'package:flutter/widgets.dart';

/// 4-pt spacing scale and shared radii, so every section breathes the same.
abstract final class AppSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const section = 36.0;

  /// Horizontal page gutter.
  static const gutter = 20.0;

  /// Minimum interactive size (Apple HIG 44pt, Material 48dp → we use 44+).
  static const minTouch = 44.0;

  static const pagePadding = EdgeInsets.symmetric(horizontal: gutter);
}

abstract final class AppRadius {
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 28.0;
  static const pill = 999.0;
}
