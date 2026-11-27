import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/care_repository.dart';
import '../../data/models.dart';
import '../residents/resident_profile_screen.dart';

/// Warm confirmation with the new register number and next steps.
class AdmissionSuccessScreen extends StatelessWidget {
  const AdmissionSuccessScreen({
    super.key,
    required this.resident,
    required this.doctorReview,
  });

  final Resident resident;
  final bool doctorReview;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final home = CareRepository.homeById(resident.homeId);
    final steps = [
      if (doctorReview) 'Doctor review added to the next ward round',
      'Care plan draft due within 7 days',
      'Add a photo and documents (with consent)',
      if (resident.careType.isMinor) 'Next CWC review in 14 days',
    ];

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: Column(
            children: [
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: const Duration(milliseconds: 600),
                curve: Curves.elasticOut,
                builder: (context, s, child) =>
                    Transform.scale(scale: s, child: child),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppColors.forest,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.6), width: 6),
                  ),
                  child: const Icon(Icons.check_rounded,
                      size: 48, color: AppColors.gold),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Semantics(
                header: true,
                child: Text('Welcome to Gandhibhavan',
                    style: text.headlineSmall, textAlign: TextAlign.center),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${resident.displayName} is now in ${home.name} · ${resident.room}.',
                style: text.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text('Register no. ${resident.id}',
                    style: text.labelLarge),
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('NEXT STEPS', style: text.labelSmall),
                    const SizedBox(height: AppSpacing.sm),
                    for (final s in steps)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            const Icon(Icons.radio_button_unchecked_rounded,
                                size: 18, color: AppColors.primary),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: Text(s, style: text.bodyMedium)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(flex: 2),
              FilledButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => ResidentProfileScreen(resident: resident),
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: AppColors.forest,
                  foregroundColor: AppColors.ivory,
                  shape: const StadiumBorder(),
                  textStyle: text.labelLarge?.copyWith(fontSize: 15),
                ),
                child: const Text('Open profile'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: AppColors.primary,
                  textStyle: text.labelLarge,
                ),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
