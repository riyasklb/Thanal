import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/chevron_button.dart';

/// Section title used inside profile tabs, with optional action.
class ProfileSection extends StatelessWidget {
  const ProfileSection({
    super.key,
    required this.title,
    required this.child,
    this.actionLabel,
    this.actionIcon = Icons.add_rounded,
    this.onAction,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final String? actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, 24, AppSpacing.gutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(title,
                          style: text.titleLarge?.copyWith(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppColors.charcoal,
                              letterSpacing: -0.3)),
                    ),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: text.bodySmall?.copyWith(fontSize: 12.5)),
                  ],
                ),
              ),
              if (actionLabel != null)
                TextButton.icon(
                  onPressed: onAction,
                  icon: Icon(actionIcon, size: 18),
                  label: Text(actionLabel!),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.forest,
                    textStyle: text.labelLarge?.copyWith(fontSize: 13.5),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// White card used for grouped rows inside profile tabs.
class InfoCard extends StatelessWidget {
  const InfoCard({super.key, required this.children, this.padding});

  final List<Widget> children;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.symmetric(vertical: 4),
      decoration: HomeCard.decoration(),
      child: Column(children: children),
    );
  }
}

/// Label / value line for "About" style lists.
class FactRow extends StatelessWidget {
  const FactRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: AppColors.goldDeep),
              const SizedBox(width: 10),
              SizedBox(
                width: 104,
                child: Text(label,
                    style: text.bodySmall?.copyWith(fontSize: 13)),
              ),
              Expanded(
                child: Text(value,
                    style: text.labelLarge?.copyWith(fontSize: 13.5)),
              ),
            ],
          ),
        ),
        if (!last) const Divider(indent: 42, endIndent: 14),
      ],
    );
  }
}

/// Small tinted pill.
class Tag extends StatelessWidget {
  const Tag({
    super.key,
    required this.label,
    this.icon,
    this.color = AppColors.textSecondary,
    this.background = AppColors.cream,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: color, fontSize: 11.5)),
        ],
      ),
    );
  }
}

/// Gentle empty line inside a section.
class SoftEmpty extends StatelessWidget {
  const SoftEmpty({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.goldDeep),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.charcoal, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
