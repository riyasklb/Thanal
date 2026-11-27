import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models.dart';

/// Segmented progress for multi-step flows.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.step, required this.count});

  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${step + 1} of $count',
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 4,
                decoration: BoxDecoration(
                  color: i <= step ? AppColors.primary : AppColors.hairline,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
          ],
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

class HomeOption extends StatelessWidget {
  const HomeOption({
    super.key,
    required this.home,
    required this.selected,
    required this.onTap,
  });

  final CareHome home;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final free = home.capacity - home.residents;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onTap: onTap,
        semanticLabel: '${home.name}, $free beds free',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.hairline,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(home.name, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text('$free beds free · ${home.staffOnDuty} staff on duty',
                        style: text.bodySmall),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.primary : AppColors.muted,
              ),
            ],
          ),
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
        if (!last) const Divider(color: Color(0xFFDCD9CC)),
      ],
    );
  }
}

/// Free beds to offer for a home (prototype — will come from bed register).
List<String> bedsFor(CareHome? home) {
  if (home == null) return const [];
  return switch (home.careType) {
    CareType.children => const [
        'Lotus dorm · Bed 7',
        'Banyan dorm · Bed 3',
        'Jasmine dorm · Bed 9'
      ],
    CareType.palliative => const [
        'Ward 1 · Bed 12',
        'Ward 3 · Bed 2',
        'Ward 3 · Bed 5'
      ],
    CareType.specialNeeds => const ['Hostel 1 · Room 8', 'Hostel 2 · Room 3'],
    CareType.recovery => const ['Unit 2 · Bed 4', 'Unit 2 · Bed 9'],
    CareType.women => const ['Wing B · Room 6', 'Wing C · Room 11'],
    CareType.elders => const [
        'Block A · Room 9',
        'Block C · Room 14',
        'Block D · Room 5'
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
