import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'pressable.dart';

/// Label-above text field on a soft cream fill. Large, calm, thumb-friendly.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.warn = false,
    this.error,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.sentences,
    this.maxLines = 1,
    this.onChanged,
    this.required = false,
    this.enabled = true,
    this.prefixIcon,
    this.inputFormatters,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;

  /// Shows [helper] as a warning (attention colour).
  final bool warn;
  final String? error;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final bool required;
  final bool enabled;
  final IconData? prefixIcon;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: c, width: w),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label, required: required),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          key: ValueKey('input-$label'),
          controller: controller,
          onChanged: onChanged,
          enabled: enabled,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          maxLines: maxLines,
          inputFormatters: inputFormatters,
          // Enter moves to the next field; long notes still get new lines.
          textInputAction:
              maxLines == 1 ? TextInputAction.next : TextInputAction.newline,
          // Keep the label above and the hint below in view when the
          // keyboard pushes the form up.
          scrollPadding: const EdgeInsets.fromLTRB(20, 72, 20, 96),
          style: text.bodyLarge?.copyWith(color: AppColors.charcoal),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: text.bodyLarge?.copyWith(color: AppColors.muted),
            helperText: error == null ? helper : null,
            helperStyle: text.bodySmall?.copyWith(
                color: warn ? AppColors.attention : null,
                fontWeight: warn ? FontWeight.w600 : null),
            helperMaxLines: 2,
            errorText: error,
            errorStyle: text.bodySmall?.copyWith(color: AppColors.attention),
            prefixIcon: prefixIcon == null
                ? null
                : Icon(prefixIcon, size: 20, color: AppColors.muted),
            filled: true,
            fillColor: enabled ? AppColors.surface : AppColors.cream,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            enabledBorder: border(AppColors.hairline),
            disabledBorder: border(AppColors.cream),
            focusedBorder: border(AppColors.primary, 1.4),
            errorBorder: border(AppColors.attention),
            focusedErrorBorder: border(AppColors.attention, 1.4),
          ),
        ),
      ],
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Text.rich(
      TextSpan(
        text: text,
        children: [
          if (required)
            const TextSpan(
              text: '  •',
              style: TextStyle(color: AppColors.attention),
            ),
        ],
      ),
      style: t.labelLarge,
      semanticsLabel: required ? '$text, required' : text,
    );
  }
}

class ChoiceOption<T> {
  const ChoiceOption(this.value, this.label, {this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Wrapping pill choices — single or multi select.
class ChoiceWrap<T> extends StatelessWidget {
  const ChoiceWrap({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.multi = false,
  });

  final List<ChoiceOption<T>> options;
  final Set<T> selected;
  final ValueChanged<Set<T>> onChanged;
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final o in options)
          Builder(builder: (context) {
            final on = selected.contains(o.value);
            return Semantics(
              selected: on,
              inMutuallyExclusiveGroup: !multi,
              child: Pressable(
                onTap: () {
                  final next = {...selected};
                  if (multi) {
                    on ? next.remove(o.value) : next.add(o.value);
                  } else {
                    next
                      ..clear()
                      ..add(o.value);
                  }
                  onChanged(next);
                },
                semanticLabel: o.label,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints:
                      const BoxConstraints(minHeight: AppSpacing.minTouch),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: on ? AppColors.forest : AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                        color: on ? AppColors.forest : AppColors.hairline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (on && multi) ...[
                        const Icon(Icons.check_rounded,
                            size: 16, color: AppColors.gold),
                        const SizedBox(width: 6),
                      ] else if (o.icon != null) ...[
                        Icon(o.icon,
                            size: 17,
                            color: on ? AppColors.gold : AppColors.muted),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        o.label,
                        style: text.labelLarge?.copyWith(
                          color: on ? AppColors.ivory : AppColors.charcoal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Title + subtitle row with a switch — whole row is the tap target.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Pressable(
        onTap: () => onChanged(!value),
        pressedScale: 0.99,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.labelLarge),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: text.bodySmall),
                    ],
                  ],
                ),
              ),
              // Clear on/off: green with a white thumb when on, a light
              // track with an outlined grey thumb when off (never "disabled"
              // looking).
              Switch(
                value: value,
                onChanged: onChanged,
                activeTrackColor: AppColors.primary,
                activeThumbColor: AppColors.surface,
                inactiveTrackColor: AppColors.cream,
                inactiveThumbColor: AppColors.muted,
                trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
                    s.contains(WidgetState.selected)
                        ? AppColors.primary
                        : AppColors.muted.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Big selectable card used for the first decision in a flow.
class OptionCard extends StatelessWidget {
  const OptionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tint,
    required this.accent,
    required this.selected,
    required this.onTap,
    this.horizontal = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  /// Icon beside the text instead of above it — for lists of choices.
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onTap: onTap,
        semanticLabel: '$title. $subtitle',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.hairline,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: horizontal
              ? Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration:
                          BoxDecoration(color: tint, shape: BoxShape.circle),
                      child: Icon(icon, size: 22, color: accent),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: text.titleSmall),
                          const SizedBox(height: 2),
                          Text(subtitle,
                              style: text.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    if (selected)
                      const Icon(Icons.check_circle_rounded,
                          color: AppColors.primary, size: 22),
                  ],
                )
              : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration:
                        BoxDecoration(color: tint, shape: BoxShape.circle),
                    child: Icon(icon, size: 20, color: accent),
                  ),
                  const Spacer(),
                  AnimatedOpacity(
                    opacity: selected ? 1 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(Icons.check_circle_rounded,
                        color: AppColors.primary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(title, style: text.titleSmall),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: text.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
