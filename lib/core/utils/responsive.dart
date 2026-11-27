import 'package:flutter/widgets.dart';

/// Responsive helpers tuned for 360–430 pt phones.
extension Responsive on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  /// Gentle type scale: 0.92× on 360 pt Androids, 1.0× on iPhone 16
  /// (393 pt), up to 1.06× on Pro Max / large Androids.
  double get typeScale => (screenWidth / 393).clamp(0.92, 1.06);

  /// Scales a font size with [typeScale].
  double rs(double size) => size * typeScale;
}
