import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/feedback.dart';
import '../../core/widgets/pressable.dart';
import '../admission/admission_screen.dart';
import '../donors/donation_sheet.dart';
import '../medication/medication_round_screen.dart';
import '../visitors/guest_sheets.dart';

class _Capture {
  const _Capture(this.label, this.icon, this.tint, this.accent);

  final String label;
  final IconData icon;
  final Color tint;
  final Color accent;
}

const _captures = [
  _Capture('Care note', Icons.edit_note_rounded, AppColors.sage, AppColors.primary),
  _Capture('Medication', Icons.medication_outlined, AppColors.blush, AppColors.attention),
  _Capture('Vitals', Icons.monitor_heart_outlined, AppColors.mist, AppColors.info),
  _Capture('Incident', Icons.report_gmailerrorred_rounded, AppColors.attentionSoft, AppColors.attention),
  _Capture('Visitor', Icons.how_to_reg_outlined, AppColors.sage, AppColors.forest),
  _Capture('Admission', Icons.person_add_alt_outlined, AppColors.sand, AppColors.goldDeep),
  _Capture('Donation', Icons.volunteer_activism_outlined, AppColors.sand, AppColors.goldDeep),
  _Capture('Expense', Icons.receipt_long_outlined, AppColors.mist, AppColors.info),
  _Capture('Help request', Icons.support_outlined, AppColors.blush, AppColors.warning),
];

/// The centre "+" — every frequent entry within two taps.
Future<void> showQuickCapture(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (sheetContext) {
      final text = Theme.of(sheetContext).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Quick capture', style: text.titleLarge),
              const SizedBox(height: 2),
              Text('Record it now — details can follow.',
                  style: text.bodyMedium),
              const SizedBox(height: AppSpacing.lg),
              LayoutBuilder(builder: (context, c) {
                final w = (c.maxWidth - AppSpacing.sm * 2) / 3;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final item in _captures)
                      SizedBox(
                        width: w,
                        child: Pressable(
                          onTap: () {
                            Navigator.pop(sheetContext);
                            switch (item.label) {
                              case 'Admission':
                                AdmissionScreen.open(context);
                              case 'Medication':
                                MedicationRoundScreen.open(context);
                              case 'Visitor':
                                showCheckInChooser(context);
                              case 'Donation':
                                showDonationSheet(context);
                              default:
                                showSoon(context, item.label);
                            }
                          },
                          semanticLabel: 'Record ${item.label}',
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.lg),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                      color: item.tint,
                                      shape: BoxShape.circle),
                                  child: Icon(item.icon,
                                      size: 21, color: item.accent),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(item.label,
                                    style: text.labelMedium,
                                    textAlign: TextAlign.center),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              }),
            ],
          ),
        ),
      );
    },
  );
}
