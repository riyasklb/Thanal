import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/throttled_network_image.dart';
import '../../data/auth/account.dart';
import '../../data/auth/app_role.dart';

class AccountAvatar extends StatelessWidget {
  const AccountAvatar({super.key, required this.account, this.size = 44});

  final Account account;
  final double size;

  @override
  Widget build(BuildContext context) => MonogramAvatar(
        name: account.name,
        size: size,
        background: account.role.tint,
        foreground: account.role.accent,
        image: account.photoUrl == null
            ? null
            : ThrottledNetworkImage(account.photoUrl!),
      );
}

class RoleChip extends StatelessWidget {
  const RoleChip(this.role, {super.key, this.dense = false});

  final AppRole role;
  final bool dense;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(
            horizontal: dense ? 7 : 10, vertical: dense ? 2 : 5),
        decoration: BoxDecoration(
          color: role.tint,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(role.icon, size: dense ? 12 : 15, color: role.accent),
            SizedBox(width: dense ? 4 : 6),
            Text(role.label,
                style: TextStyle(
                    fontSize: dense ? 11 : 12.5,
                    fontWeight: FontWeight.w700,
                    color: role.accent)),
          ],
        ),
      );
}

/// "Signed in 2 hours ago" · "Waiting for first sign-in" · "Turned off".
(String, Color) accountStatus(Account a) {
  if (!a.active) return ('Login turned off', AppColors.muted);
  if (a.mustSetPin) {
    return (
      a.lastSignIn == null ? 'Waiting for first sign-in' : 'PIN reset · waiting',
      AppColors.goldDeep
    );
  }
  if (a.lastSignIn == null) return ('Not signed in yet', AppColors.muted);
  return ('Signed in ${Formatters.ago(a.lastSignIn!).toLowerCase()}',
      AppColors.success);
}

/// Shows a one-time code to pass on in person (or by WhatsApp).
Future<void> showCodeSheet(BuildContext context,
    {required Account account, required String code, bool reset = false}) {
  return showAppSheet<void>(
    context,
    title: reset ? 'New code for ${account.firstName}' : 'Login ready',
    subtitle: reset
        ? 'Their old PIN no longer works.'
        : '${account.name} · ${account.role.label}',
    builder: (sheet) {
      final text = Theme.of(sheet).textTheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 22),
            decoration: BoxDecoration(
              gradient: AppColors.greenGradient,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: Column(
              children: [
                Text('ONE-TIME CODE',
                    style: text.labelSmall?.copyWith(
                        color: AppColors.ivory.withValues(alpha: 0.75))),
                const SizedBox(height: 8),
                Semantics(
                  label: 'Code ${code.split('').join(' ')}',
                  child: Text(
                    '${code.substring(0, 3)} ${code.substring(3)}',
                    key: const ValueKey('one-time-code'),
                    style: AppTypography.stat(40).copyWith(
                        color: AppColors.sun, letterSpacing: 6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final (i, line) in [
            'Tell ${account.firstName} this code — best in person.',
            'On the sign-in page they type their mobile number '
                '(${account.phoneMasked}), then this code.',
            'Then they choose their own 6-digit PIN. The code works only once.',
          ].indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                        color: AppColors.cream, shape: BoxShape.circle),
                    child: Text('${i + 1}',
                        style: text.labelSmall
                            ?.copyWith(color: AppColors.forest)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(line, style: text.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: () => launchUrl(
              Uri.parse('https://wa.me/91${account.phone}?text=${Uri.encodeComponent(
                  'Hello ${account.firstName}, your Thanal login is ready. '
                  'Open the Thanal app, enter your mobile number and this one-time code: $code. '
                  'Then choose your own PIN. Please don’t share the code.')}'),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.chat_outlined),
            label: Text('Send to ${account.firstName} on WhatsApp'),
          ),
          const SizedBox(height: AppSpacing.xs),
          FilledButton(
            key: const ValueKey('code-done'),
            onPressed: () => Navigator.pop(sheet),
            child: const Text('Done'),
          ),
        ],
      );
    },
  );
}
