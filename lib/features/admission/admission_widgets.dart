import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models.dart';

/// Segmented progress with short step names, so people always know where
/// they are and what comes next.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.step, required this.labels});

  final int step;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: 'Step ${step + 1} of ${labels.length}: ${labels[step]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= step ? AppColors.primary : AppColors.hairline,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      fontSize: 10.5,
                      letterSpacing: 0.2,
                      color: i == step
                          ? AppColors.forest
                          : i < step
                              ? AppColors.textSecondary
                              : AppColors.muted,
                      fontWeight: i == step ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Small section heading inside a step, with an optional hint line.
class StepSection extends StatelessWidget {
  const StepSection(this.title, {super.key, this.hint, this.trailing});

  final String title;
  final String? hint;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800, fontSize: 16.5)),
                if (hint != null) ...[
                  const SizedBox(height: 2),
                  Text(hint!,
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Sticky Back / Continue bar that respects the home indicator.
class FlowBottomBar extends StatelessWidget {
  const FlowBottomBar({
    super.key,
    required this.primaryLabel,
    required this.onPrimary,
    this.showBack = false,
    this.onBack,
  });

  final bool showBack;
  final String primaryLabel;
  final VoidCallback? onBack;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter, 12, AppSpacing.gutter, bottom > 0 ? bottom : 12),
      decoration: const BoxDecoration(
        color: AppColors.ivory,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        children: [
          if (showBack) ...[
            OutlinedButton(
              onPressed: onBack,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(96, 52),
                foregroundColor: AppColors.charcoal,
                side: const BorderSide(color: AppColors.hairline),
                shape: const StadiumBorder(),
                textStyle: text.labelLarge,
              ),
              child: const Text('Back'),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: FilledButton(
              onPressed: onPrimary,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: AppColors.forest,
                foregroundColor: AppColors.ivory,
                shape: const StadiumBorder(),
                textStyle: text.labelLarge?.copyWith(fontSize: 15),
              ),
              child: Text(primaryLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class ErrorNote extends StatelessWidget {
  const ErrorNote(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 16, color: AppColors.attention),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.attention),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Review line — tap to jump back to the step that owns it.
class ReviewRow extends StatelessWidget {
  const ReviewRow(this.label, this.value,
      {super.key, required this.onTap, this.last = false});

  final String label;
  final String value;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Semantics(
          button: true,
          label: '$label: $value. Edit',
          excludeSemantics: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  SizedBox(
                      width: 108, child: Text(label, style: text.bodySmall)),
                  Expanded(child: Text(value, style: text.labelLarge)),
                  const Icon(Icons.edit_outlined,
                      size: 16, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
        if (!last) const Divider(color: AppColors.hairline),
      ],
    );
  }
}

/// A free bed offered at admission.
@immutable
class BedOption {
  const BedOption(this.label, this.note);
  final String label;
  final String note;
}

/// Free beds by care type and gender (prototype — will come from the bed
/// register). Men and women are never offered the same room.
List<BedOption> bedsFor(CareType? type, String? gender) {
  if (type == null) return const [];
  final female = gender == 'Female';
  return switch (type) {
    CareType.children => female
        ? const [
            BedOption('Lotus dorm · Bed 7', 'Girls · near warden room'),
            BedOption('Jasmine dorm · Bed 9', 'Girls · ground floor'),
          ]
        : const [
            BedOption('Banyan dorm · Bed 3', 'Boys · near warden room'),
            BedOption('Banyan dorm · Bed 12', 'Boys · first floor'),
          ],
    CareType.palliative => const [
        BedOption('Ward 1 · Bed 12', 'Oxygen point · near nurse station'),
        BedOption('Ward 3 · Bed 2', 'Air mattress'),
        BedOption('Ward 3 · Bed 5', 'Window side'),
      ],
    CareType.specialNeeds => female
        ? const [BedOption('Hostel 2 · Room 3', 'Ground floor · ramp access')]
        : const [BedOption('Hostel 1 · Room 8', 'Ground floor · ramp access')],
    CareType.recovery => const [
        BedOption('Unit 2 · Bed 4', 'Counselling block'),
        BedOption('Unit 2 · Bed 9', 'Counselling block'),
      ],
    CareType.women => const [
        BedOption('Wing B · Room 6', 'Women’s wing · ground floor'),
        BedOption('Wing C · Room 11', 'Women’s wing · first floor'),
      ],
    CareType.elders => female
        ? const [
            BedOption('Block B · Room 4', 'Women · ground floor'),
            BedOption('Block C · Room 14', 'Women · lift access'),
          ]
        : const [
            BedOption('Block A · Room 9', 'Men · ground floor'),
            BedOption('Block D · Room 5', 'Men · lift access'),
          ],
  };
}

enum LeaveChoice { save, discard, stay }

Future<LeaveChoice?> showLeaveSheet(BuildContext context) {
  return showModalBottomSheet<LeaveChoice>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (context) {
      final text = Theme.of(context).textTheme;
      Widget option(LeaveChoice value, String label, IconData icon,
              {Color color = AppColors.charcoal}) =>
          ListTile(
            minTileHeight: 56,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            leading: Icon(icon, color: color),
            title: Text(label, style: text.titleSmall?.copyWith(color: color)),
            onTap: () => Navigator.pop(context, value),
          );
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.xs),
              child: Text('Leave this admission?', style: text.titleLarge),
            ),
            option(LeaveChoice.save, 'Save as draft',
                Icons.bookmark_outline_rounded),
            option(LeaveChoice.discard, 'Discard',
                Icons.delete_outline_rounded,
                color: AppColors.attention),
            option(LeaveChoice.stay, 'Keep editing', Icons.edit_outlined),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      );
    },
  );
}
