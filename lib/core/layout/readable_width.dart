import 'package:flutter/widgets.dart';

import '../theme/app_colors.dart';

/// Keeps a one-column page (a form, a checklist, a log) at a comfortable
/// width on tablets, centred on the cream page. Phones are unchanged.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child, this.maxWidth = 880});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth <= maxWidth + 120) return child;
      return ColoredBox(
        color: AppColors.ivory,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: maxWidth, height: c.maxHeight, child: child),
        ),
      );
    });
  }
}
