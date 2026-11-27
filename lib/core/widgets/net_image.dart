import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Photo from a bundled asset (`assets/...`) or the network (`https://...`).
/// Decodes at display size, fades in when ready, shows a soft cream
/// placeholder while loading and [fallback] if it can't be loaded.
class NetImage extends StatelessWidget {
  const NetImage(
    this.source, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.fallback,
    this.semanticLabel,
  });

  final String source;
  final BoxFit fit;
  final Alignment alignment;
  final Widget? fallback;
  final String? semanticLabel;

  bool get _isAsset => source.startsWith('assets/');

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth.isFinite ? c.maxWidth : 400.0;
      final h = c.maxHeight.isFinite ? c.maxHeight : w;
      // Decode by the larger side so `cover` never upsamples.
      final cache = ((w > h ? w : h) * dpr).round().clamp(64, 1600);
      final placeholder = fallback ?? const ColoredBox(color: AppColors.cream);

      Widget frame(BuildContext context, Widget child, int? frame, bool sync) {
        if (sync) return child;
        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.cream),
            AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
              child: child,
            ),
          ],
        );
      }

      Widget error(BuildContext context, Object _, StackTrace? _) =>
          placeholder;

      return _isAsset
          ? Image.asset(
              source,
              fit: fit,
              alignment: alignment,
              width: double.infinity,
              height: double.infinity,
              cacheWidth: cache,
              semanticLabel: semanticLabel,
              excludeFromSemantics: semanticLabel == null,
              frameBuilder: frame,
              errorBuilder: error,
            )
          : Image.network(
              source,
              fit: fit,
              alignment: alignment,
              width: double.infinity,
              height: double.infinity,
              cacheWidth: cache,
              semanticLabel: semanticLabel,
              excludeFromSemantics: semanticLabel == null,
              frameBuilder: frame,
              errorBuilder: error,
            );
    });
  }
}
