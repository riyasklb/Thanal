import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/responsive.dart';

class CensusFigure {
  const CensusFigure(this.value, this.label, this.icon);

  final int value;
  final String label;
  final IconData icon;
}

/// C. Census — today's headcount set like an editorial pull-quote on one
/// soft cream surface, separated by hairlines (not dashboard widgets).
class CensusOverview extends StatelessWidget {
  const CensusOverview({
    super.key,
    required this.eyebrow,
    required this.trailing,
    required this.figures,
  });

  final String eyebrow;
  final String trailing;
  final List<CensusFigure> figures;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(eyebrow.toUpperCase(), style: text.labelSmall),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Container(
                  height: 1,
                  color: AppColors.gold.withValues(alpha: 0.35),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(trailing, style: text.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.lg, horizontal: AppSpacing.xxs),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  for (var i = 0; i < figures.length; i++) ...[
                    if (i > 0)
                      const VerticalDivider(
                        width: 1,
                        indent: 6,
                        endIndent: 6,
                        color: Color(0xFFDCD9CC),
                      ),
                    Expanded(child: _Figure(figure: figures[i], index: i)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.figure, required this.index});

  final CensusFigure figure;
  final int index;

  String _format(int v) {
    final s = v.toString();
    return s.length > 3
        ? '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}'
        : s;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: '${figure.value} ${figure.label.replaceAll('\n', ' ')}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(figure.icon, size: 18, color: AppColors.goldDeep),
            const SizedBox(height: AppSpacing.sm),
            TweenAnimationBuilder<double>(
              key: ValueKey(figure.value),
              tween: Tween(begin: reduce ? 1 : 0, end: 1),
              duration: Duration(milliseconds: 900 + index * 150),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _format((figure.value * t).round()),
                  style: AppTypography.stat(context.rs(28)),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(figure.label, style: text.bodySmall?.copyWith(height: 1.3)),
          ],
        ),
      ),
    );
  }
}
