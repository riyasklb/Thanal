import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// Six dots that fill as digits are typed; shakes red on [error].
class PinDots extends StatelessWidget {
  const PinDots({
    super.key,
    required this.filled,
    this.length = 6,
    this.error = false,
  });

  final int filled;
  final int length;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$filled of $length digits entered',
      child: TweenAnimationBuilder<double>(
        key: ValueKey(error),
        tween: Tween(begin: error ? 1 : 0, end: 0),
        duration: const Duration(milliseconds: 380),
        builder: (context, t, child) => Transform.translate(
          offset: Offset(
              error ? 10 * t * ((t * 10).floor().isEven ? 1 : -1) : 0, 0),
          child: child,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                margin: const EdgeInsets.symmetric(horizontal: 8),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < filled
                      ? (error ? AppColors.attention : AppColors.forest)
                      : Colors.transparent,
                  border: Border.all(
                    color: error
                        ? AppColors.attention
                        : (i < filled ? AppColors.forest : AppColors.muted),
                    width: 1.6,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Large number keys — easier than the phone keyboard, and the number
/// never shows on screen.
class PinKeypad extends StatelessWidget {
  const PinKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget key(String d) => _Key(
          key: ValueKey('pin-key-$d'),
          label: d,
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  onDigit(d);
                }
              : null,
        );
    Widget row(List<Widget> keys) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: keys,
        );
    return Column(
      children: [
        row([key('1'), key('2'), key('3')]),
        row([key('4'), key('5'), key('6')]),
        row([key('7'), key('8'), key('9')]),
        row([
          const SizedBox(width: _Key.size, height: _Key.size),
          key('0'),
          _Key(
            key: const ValueKey('pin-key-back'),
            icon: Icons.backspace_outlined,
            semantic: 'Delete',
            onTap: enabled
                ? () {
                    HapticFeedback.selectionClick();
                    onBackspace();
                  }
                : null,
          ),
        ]),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({super.key, this.label, this.icon, this.semantic, this.onTap});

  static const size = 74.0;

  final String? label;
  final IconData? icon;
  final String? semantic;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Semantics(
        button: true,
        label: semantic ?? label,
        excludeSemantics: true,
        child: Material(
          color: label == null ? Colors.transparent : AppColors.surface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Center(
                child: label != null
                    ? Text(label!,
                        style: AppTypography.stat(28)
                            .copyWith(color: AppColors.charcoal))
                    : Icon(icon, color: AppColors.charcoal, size: 24),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
