import 'package:flutter/material.dart';

import '../../core/layout/readable_width.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/widgets/profile_parts.dart';
import '../shared/page_header.dart';
import 'alert_card.dart';

/// All AI alerts across the house, grouped by urgency.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ReadableWidth(child: AlertsScreen())));

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  AlertSeverity? _severity;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final store = AppScope.of(context).store;
    final all = store.alerts;
    final shown =
        _severity == null ? all : all.where((a) => a.severity == _severity).toList();

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: PageHeader(
                title: 'AI alerts',
                subtitle: '${all.length} open · from residents’ records',
                trailing: Pressable(
                  onTap: store.analysing ? null : store.analyse,
                  semanticLabel: 'Re-analyse records',
                  child: Container(
                    width: AppSpacing.minTouch,
                    height: AppSpacing.minTouch,
                    decoration: const BoxDecoration(
                        color: AppColors.forest, shape: BoxShape.circle),
                    child: store.analysing
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.gold))
                        : const Icon(Icons.refresh_rounded,
                            color: AppColors.gold, size: 22),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: SoftEmpty(
                  icon: Icons.auto_awesome_rounded,
                  text: store.analysing
                      ? 'Analysing every resident’s records…'
                      : 'Alerts are generated from each resident’s records. Tap “Why?” to see the evidence, and always confirm with the nurse or doctor.',
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 58,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  children: [
                    _SevChip(
                      label: 'All',
                      count: all.length,
                      color: AppColors.forest,
                      selected: _severity == null,
                      onTap: () => setState(() => _severity = null),
                    ),
                    for (final s in AlertSeverity.values)
                      if (all.any((a) => a.severity == s))
                        _SevChip(
                          label: s.label,
                          count: all.where((a) => a.severity == s).length,
                          color: s.color,
                          selected: _severity == s,
                          onTap: () => setState(() => _severity = s),
                        ),
                  ],
                ),
              ),
            ),
            if (shown.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      store.analysing ? '' : 'Nothing to review — all clear. ✓',
                      style: text.bodyLarge,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                    20, 8, 20, MediaQuery.paddingOf(context).bottom + 32),
                sliver: SliverList.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => AlertCard(
                    key: ValueKey(shown[i].id),
                    alert: shown[i],
                    showResident: true,
                    onOpenResident: () =>
                        ResidentProfileScreen.open(context, shown[i].residentId),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SevChip extends StatelessWidget {
  const _SevChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Pressable(
        onTap: onTap,
        semanticLabel: '$label, $count alerts',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: selected ? color : AppColors.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!selected) ...[
                Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 6),
              ],
              Text('$label  $count',
                  style: text.labelLarge?.copyWith(
                      fontSize: 13,
                      color: selected ? Colors.white : AppColors.charcoal)),
            ],
          ),
        ),
      ),
    );
  }
}
