import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/toast.dart';
import '../../state/app_scope.dart';

String _hrs(int h) => '$h hr${h == 1 ? '' : 's'}';

/// "Visitors are checked out automatically after 4 hrs" — under the
/// Visitors numbers. Managers can tap Change.
class AutoCheckoutBar extends StatelessWidget {
  const AutoCheckoutBar({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final h = app.guests.autoCheckoutHours;
    final admin = app.auth.role.seesOverview;
    final text = Theme.of(context).textTheme;
    return Material(
      color: h == null ? AppColors.cream : AppColors.sage,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        key: const ValueKey('auto-checkout-bar'),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: () => showAutoCheckoutSheet(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 9, 8, 9),
          child: Row(
            children: [
              Icon(h == null ? Icons.timer_off_outlined : Icons.timer_outlined,
                  size: 18,
                  color: h == null ? AppColors.textSecondary : AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  h == null
                      ? const TextSpan(text: 'Auto check-out is off')
                      : TextSpan(children: [
                          const TextSpan(text: 'Visitors are checked out automatically after '),
                          TextSpan(
                              text: _hrs(h),
                              style: const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                  style: text.bodySmall?.copyWith(
                      fontSize: 13, color: AppColors.charcoal),
                ),
              ),
              Text(admin ? 'Change' : 'How it works',
                  style: text.labelMedium?.copyWith(
                      color: AppColors.primary, fontWeight: FontWeight.w700)),
              const Icon(Icons.chevron_right_rounded,
                  size: 18, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Explains auto check-out; managers pick the hours (or turn it off).
Future<void> showAutoCheckoutSheet(BuildContext context) {
  final admin = AppScope.read(context).auth.role.seesOverview;
  return showAppSheet<void>(
    context,
    title: 'Auto check-out',
    subtitle: admin
        ? 'Visitors who forget to check out are checked out for you.'
        : 'Set by the managers.',
    builder: (_) => const _AutoCheckoutForm(),
  );
}

class _AutoCheckoutForm extends StatefulWidget {
  const _AutoCheckoutForm();

  @override
  State<_AutoCheckoutForm> createState() => _AutoCheckoutFormState();
}

class _AutoCheckoutFormState extends State<_AutoCheckoutForm> {
  static const _choices = <int?>[2, 3, 4, 6, 8, null];
  late int? _pick = AppScope.read(context).guests.autoCheckoutHours;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final admin = app.auth.role.seesOverview;
    final text = Theme.of(context).textTheme;
    final h = _pick;

    Widget point(IconData icon, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(s,
                      style: text.bodyMedium
                          ?.copyWith(color: AppColors.charcoal, height: 1.35))),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Column(
            children: [
              point(Icons.schedule_rounded,
                  'Anyone still checked in ${h == null ? 'after the set time' : '${_hrs(h)} after arriving'} is checked out automatically — guests at the gate and family visiting residents.'),
              point(Icons.history_rounded,
                  'Their check-out time is the moment the time ran out, and their visit shows “Checked out automatically”.'),
              point(Icons.cloud_done_outlined,
                  'The house does this every few minutes, even when no tablet is open.'),
              point(Icons.edit_note_rounded,
                  'Leaving earlier? Check them out as usual and note what they gave.'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('CHECK OUT AFTER', style: text.labelSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in _choices)
              ChoiceChip(
                key: ValueKey('auto-hours-${c ?? 'off'}'),
                label: Text(c == null ? 'Off' : _hrs(c)),
                selected: _pick == c,
                showCheckmark: false,
                onSelected: admin ? (_) => setState(() => _pick = c) : null,
                selectedColor: AppColors.forest,
                labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _pick == c ? Colors.white : AppColors.charcoal),
              ),
          ],
        ),
        if (!admin) ...[
          const SizedBox(height: 12),
          Text('Only managers can change this.',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary)),
        ] else ...[
          const SizedBox(height: 18),
          AsyncButton(
            key: const ValueKey('auto-checkout-save'),
            label: 'Save',
            icon: Icons.check_rounded,
            onPressed: () async {
              await app.guests.setAutoCheckout(_pick);
              if (!context.mounted) return;
              Navigator.pop(context);
              showToast(
                  _pick == null
                      ? 'Visitors stay checked in until someone checks them out.'
                      : 'Visitors will be checked out after ${_hrs(_pick!)}.',
                  title: _pick == null ? 'Auto check-out off' : 'Auto check-out on');
            },
          ),
        ],
      ],
    );
  }
}

/// On a visitor who is in the house: "Auto check-out at 3:15 PM", turning
/// amber with a countdown in the last 30 minutes. Ticks every minute.
class AutoOutHint extends StatefulWidget {
  const AutoOutHint({super.key, required this.checkIn});

  final DateTime checkIn;

  @override
  State<AutoOutHint> createState() => _AutoOutHintState();
}

class _AutoOutHintState extends State<AutoOutHint> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(
        const Duration(minutes: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final at = AppScope.of(context).guests.autoOutAt(widget.checkIn);
    if (at == null) return const SizedBox.shrink();
    final left = at.difference(DateTime.now());
    final soon = left.inMinutes <= 30;
    final text = Theme.of(context).textTheme;
    final label = left.isNegative
        ? 'Checking out automatically now'
        : soon
            ? 'Auto check-out in ${left.inMinutes < 1 ? 'under a minute' : '${left.inMinutes} min'}'
            : 'Auto check-out at ${Formatters.time(at)}';
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined,
              size: 13, color: soon ? AppColors.warning : AppColors.muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelSmall?.copyWith(
                    fontSize: 11.5,
                    letterSpacing: 0,
                    fontWeight: soon ? FontWeight.w700 : FontWeight.w500,
                    color: soon ? AppColors.warning : AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}

/// In history: "Checked out automatically after 4 hrs".
class AutoCheckedOutLine extends StatelessWidget {
  const AutoCheckedOutLine(
      {super.key, required this.checkIn, required this.checkOut});

  final DateTime checkIn;
  final DateTime checkOut;

  @override
  Widget build(BuildContext context) {
    final mins = checkOut.difference(checkIn).inMinutes;
    final hrs = (mins / 60).round();
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_off_outlined,
              size: 13, color: AppColors.goldDeep),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
                'Checked out automatically after ${_hrs(hrs < 1 ? 1 : hrs)} · ${Formatters.time(checkOut)}',
                style: text.labelSmall?.copyWith(
                    fontSize: 11.5, letterSpacing: 0, color: AppColors.goldDeep)),
          ),
        ],
      ),
    );
  }
}
