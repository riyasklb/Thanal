import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/chevron_button.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../data/models.dart';

/// Split card: the headline figure on a curved forest panel, three
/// supporting figures beside it, and a chevron into Residents.
class HouseStatsCard extends StatelessWidget {
  const HouseStatsCard(
      {super.key,
      required this.house,
      this.onTap,
      this.staffCount,
      this.middle});

  final HouseInfo house;

  /// Figure shown between In Hospital and Staff (Donations this month, or
  /// Visitors now for roles that don't see money). Has its own tap.
  final HouseFigure? middle;

  /// People in the staff list (falls back to the house figure while loading).
  final int? staffCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);

    return Padding(
      padding: AppSpacing.pagePadding,
      child: Pressable(
        onTap: onTap,
        pressedScale: 0.985,
        semanticLabel:
            '${house.atHome} residents at home, ${house.inHospital} in hospital, ${middle == null ? '' : '${middle!.value} ${middle!.label}, '}${staffCount ?? house.staffOnDuty} staff. Open residents',
        child: Container(
          height: 104 * scale,
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(HomeCard.radius),
            border: Border.all(color: AppColors.surface, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppColors.forest.withValues(alpha: 0.10),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(HomeCard.radius - 1),
            child: Row(
              children: [
                // Headline panel
                Flexible(
                  flex: 36,
                  child: ClipPath(
                    clipper: _CurveClipper(),
                    child: Container(
                      decoration: const BoxDecoration(
                          gradient: AppColors.greenGradient),
                      padding: const EdgeInsets.fromLTRB(10, 8, 22, 8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.groups_outlined,
                              size: 22, color: AppColors.gold),
                          const SizedBox(height: 4),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: reduce ? 1 : 0, end: 1),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (context, t, _) => FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                Formatters.number((house.atHome * t).round()),
                                style: AppTypography.figure(28,
                                    color: AppColors.ivory, height: 1),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Residents at Home',
                                style: text.bodySmall?.copyWith(
                                    color: AppColors.ivory, fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Supporting figures
                Flexible(
                  flex: 64,
                  child: Row(
                    children: [
                      _Figure(
                          value: '${house.inHospital}',
                          label: 'In Hospital',
                          icon: Icons.bed_outlined),
                      if (middle != null) ...[
                        const _Divider(),
                        _Figure(
                            value: middle!.value,
                            label: middle!.label,
                            icon: middle!.icon,
                            onTap: middle!.onTap),
                      ],
                      const _Divider(),
                      _Figure(
                          value: '${staffCount ?? house.staffOnDuty}',
                          label: 'Staff',
                          icon: Icons.diversity_3_outlined),
                      const Padding(
                        padding: EdgeInsets.only(right: 10, left: 2),
                        child: ChevronButton(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One supporting figure for [HouseStatsCard.middle].
class HouseFigure {
  const HouseFigure(
      {required this.value, required this.label, required this.icon, this.onTap});

  final String value;
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
}

class _Figure extends StatelessWidget {
  const _Figure(
      {required this.value, required this.label, required this.icon, this.onTap});

  final String value;
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final figure = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: AppColors.goldDeep),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: AppTypography.figure(20, weight: FontWeight.w600,
                      height: 1)),
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.charcoal,
                      fontSize: 11.5,
                      height: 1.2,
                    ),
              ),
            ),
          ],
        ),
      );
    return Expanded(
      child: onTap == null
          ? figure
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: figure,
            ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        margin: const EdgeInsets.symmetric(vertical: 24),
        color: AppColors.hairline,
      );
}

/// Forest panel whose right edge sweeps in a soft S-curve.
class _CurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width - 28, 0)
    ..cubicTo(s.width - 6, 0, s.width - 24, s.height, s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
