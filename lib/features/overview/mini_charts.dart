import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// One bar: a label under it, one or two stacked values.
class BarDatum {
  const BarDatum(this.label, this.value, {this.second = 0, this.tip = ''});
  final String label;
  final double value;

  /// Stacked on top of [value] in the second colour.
  final double second;

  /// Shown above the bar when it is highlighted.
  final String tip;

  double get total => value + second;
}

/// Simple animated column chart. The last bar is highlighted (this month,
/// this week) unless [highlight] says otherwise.
class MiniBarChart extends StatelessWidget {
  const MiniBarChart({
    super.key,
    required this.data,
    this.height = 150,
    this.color = AppColors.primary,
    this.secondColor = AppColors.gold,
    this.highlight,
  });

  final List<BarDatum> data;
  final double height;
  final Color color;
  final Color secondColor;
  final int? highlight;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final max = data.fold<double>(0, (m, d) => d.total > m ? d.total : m);
    final hi = highlight ?? data.length - 1;
    return SizedBox(
      height: height + 38,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, d) in data.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      SizedBox(
                        height: 16,
                        child: i == hi && d.tip.isNotEmpty
                            ? FittedBox(
                                child: Text(d.tip,
                                    style: text.labelSmall?.copyWith(
                                        color: AppColors.charcoal,
                                        letterSpacing: 0)),
                              )
                            : null,
                      ),
                      const SizedBox(height: 4),
                      _Bar(
                        height: height,
                        main: max == 0 ? 0 : d.value / max * t,
                        top: max == 0 ? 0 : d.second / max * t,
                        color: i == hi ? color : color.withValues(alpha: 0.35),
                        topColor: i == hi
                            ? secondColor
                            : secondColor.withValues(alpha: 0.4),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 12,
                        child: FittedBox(
                          child: Text(d.label,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight:
                                      i == hi ? FontWeight.w800 : FontWeight.w500,
                                  color: i == hi
                                      ? AppColors.charcoal
                                      : AppColors.textSecondary)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.height,
    required this.main,
    required this.top,
    required this.color,
    required this.topColor,
  });

  final double height;
  final double main;
  final double top;
  final Color color;
  final Color topColor;

  @override
  Widget build(BuildContext context) {
    final mainH = (height * main).clamp(main > 0 ? 3.0 : 0.0, height);
    final topH = (height * top).clamp(top > 0 ? 3.0 : 0.0, height);
    return SizedBox(
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (topH > 0)
            Container(
              height: topH,
              decoration: BoxDecoration(
                color: topColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              ),
            ),
          Container(
            height: mainH == 0 && topH == 0 ? 2 : mainH,
            decoration: BoxDecoration(
              color: mainH == 0 && topH == 0 ? AppColors.hairline : color,
              borderRadius: topH > 0
                  ? BorderRadius.zero
                  : const BorderRadius.vertical(top: Radius.circular(6)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal bars with a label, value and share — "who we care for".
class ShareBars extends StatelessWidget {
  const ShareBars({super.key, required this.rows});

  /// (label, count, colour, icon)
  final List<(String, int, Color, IconData)> rows;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = rows.fold(0, (s, r) => s + r.$2);
    final max = rows.fold(0, (m, r) => r.$2 > m ? r.$2 : m);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => Column(
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(r.$4, size: 18, color: r.$3),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 104,
                    child: Text(r.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium),
                  ),
                  Expanded(
                    child: Container(
                      height: 12,
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: AppColors.cream,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: FractionallySizedBox(
                        widthFactor: max == 0 ? 0 : r.$2 / max * t,
                        child: Container(
                          decoration: BoxDecoration(
                            color: r.$3,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 74,
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: '${r.$2}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.charcoal)),
                        TextSpan(
                            text: total == 0
                                ? ''
                                : '  ${(r.$2 * 100 / total).round()}%',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                      ]),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
