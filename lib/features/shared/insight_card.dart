import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/insights/insights.dart';

/// "At a glance": a written summary of someone's record, a status and one
/// suggested next step. Used on donor, visitor and resident profiles.
class InsightCard extends StatefulWidget {
  const InsightCard({
    super.key,
    required this.insight,
    this.title = 'At a glance',
    this.collapsedLines = 4,
  });

  final Insight insight;
  final String title;

  /// Lines shown before "Show more".
  final int collapsedLines;

  @override
  State<InsightCard> createState() => _InsightCardState();
}

class _InsightCardState extends State<InsightCard> {
  bool _open = false;

  static (Color, Color) _tone(InsightTone t) => switch (t) {
        InsightTone.good => (AppColors.success, AppColors.successSoft),
        InsightTone.steady => (AppColors.info, AppColors.infoSoft),
        InsightTone.watch => (AppColors.warning, AppColors.warningSoft),
        InsightTone.alert => (AppColors.attention, AppColors.attentionSoft),
        InsightTone.quiet => (AppColors.textSecondary, AppColors.neutralSoft),
      };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final i = widget.insight;
    final (fg, bg) = _tone(i.tone);
    final extra = i.lines.length - widget.collapsedLines;
    final shown =
        _open || extra <= 1 ? i.lines : i.lines.take(widget.collapsedLines);

    return Container(
      key: const ValueKey('insight-card'),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0D1E293B), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 4),
            child: Row(
              children: [
                const Icon(Icons.short_text_rounded,
                    size: 20, color: AppColors.goldDeep),
                const SizedBox(width: 8),
                Expanded(child: Text(widget.title, style: text.titleMedium)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(i.status,
                      style: text.labelMedium?.copyWith(
                          color: fg, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                for (final l in shown)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(l.icon,
                              size: 18, color: AppColors.primary),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(l.text,
                              style: text.bodyMedium?.copyWith(
                                  color: AppColors.charcoal, height: 1.4)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (extra > 1)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _open = !_open),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: Text(_open ? 'Show less' : 'Show $extra more'),
              ),
            )
          else
            const SizedBox(height: 12),
          if (i.next != null)
            Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: AppColors.warningSoft.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lightbulb_outline_rounded,
                      size: 18, color: AppColors.goldDeep),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: 'Next step  ',
                            style: text.labelMedium?.copyWith(
                                color: AppColors.goldDeep,
                                fontWeight: FontWeight.w800)),
                        TextSpan(text: i.next),
                      ]),
                      style: text.bodyMedium?.copyWith(
                          color: AppColors.charcoal, height: 1.4),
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
