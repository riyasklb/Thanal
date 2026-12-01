import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Screen sizes. Phones keep the bottom bar; tablets get the left menu.
abstract final class Breakpoints {
  /// From this width the left menu replaces the bottom bar.
  static const sidebar = 720.0;

  /// From this width the menu shows words beside the icons.
  static const wideSidebar = 1100.0;

  static bool useSidebar(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= sidebar;

  static bool wideMenu(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wideSidebar;

  /// A tablet (or unfolded foldable): the short side is at least 600 dp.
  static bool get isTabletDevice {
    final views = ui.PlatformDispatcher.instance.views;
    if (views.isEmpty) return false;
    final v = views.first;
    final size = v.physicalSize / v.devicePixelRatio;
    return size.shortestSide >= 600;
  }

  /// Tablets are held sideways (landscape) — for now the layout is made for
  /// that. Phones stay upright. To let tablets turn again, return
  /// `const <DeviceOrientation>[]` for tablets (and add portrait back in
  /// ios/Runner/Info.plist under UISupportedInterfaceOrientations~ipad).
  static Future<void> applyOrientation() =>
      SystemChrome.setPreferredOrientations(isTabletDevice
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp]);
}
