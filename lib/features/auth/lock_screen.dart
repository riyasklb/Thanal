import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../state/app_scope.dart';
import '../home/presentation/widgets/brand_mark.dart';
import 'pin_pad.dart';

/// Shown when fingerprint unlock is on and the app is opened (or comes back
/// after a while). Fingerprint first; the PIN always works too.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _usePin = false;
  bool _busy = false;
  String _digits = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    // Ask straight away — one less tap.
    WidgetsBinding.instance.addPostFrameCallback((_) => _fingerprint());
  }

  Future<void> _fingerprint() async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final msg = await AppScope.read(context).lock.unlock();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = msg;
      if (msg != null) _usePin = true;
    });
  }

  void _type(String d) {
    if (_busy || _digits.length >= 6) return;
    setState(() {
      _digits += d;
      _error = null;
    });
    if (_digits.length == 6) _checkPin();
  }

  Future<void> _checkPin() async {
    final app = AppScope.read(context);
    setState(() => _busy = true);
    try {
      await app.auth.checkPin(_digits);
      app.lock.unlockedWithPin();
    } catch (e) {
      HapticFeedback.heavyImpact();
      if (mounted) {
        setState(() {
          _error = '$e';
          _digits = '';
          _busy = false;
        });
      }
    }
  }

  Future<void> _signOut() => AppScope.read(context).auth.signOut();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final me = app.auth.current;
    final fp = app.lock.hasBiometrics;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, AppSpacing.xxl, AppSpacing.gutter, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 56),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: BrandMark(size: 64)),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                        me == null
                            ? 'Welcome back'
                            : 'Welcome back, ${me.firstName}',
                        textAlign: TextAlign.center,
                        style: AppTypography.serif(26)),
                    const SizedBox(height: 4),
                    Text(
                        _usePin
                            ? 'Enter your 6-digit PIN.'
                            : fp
                                ? 'Touch the fingerprint sensor to open Thanal.'
                                : 'Use your phone’s PIN, pattern or face to open Thanal.',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium),
                    const SizedBox(height: AppSpacing.xl),
                    if (_usePin) ...[
                      PinDots(filled: _digits.length, error: _error != null),
                      SizedBox(
                        height: 56,
                        child: Center(child: _status(text)),
                      ),
                      PinKeypad(
                        enabled: !_busy,
                        onDigit: _type,
                        onBackspace: () {
                          if (_digits.isEmpty) return;
                          setState(() => _digits =
                              _digits.substring(0, _digits.length - 1));
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton.icon(
                        key: const ValueKey('lock-use-fingerprint'),
                        onPressed: _busy
                            ? null
                            : () {
                                setState(() {
                                  _usePin = false;
                                  _digits = '';
                                  _error = null;
                                });
                                _fingerprint();
                              },
                        icon: Icon(fp
                            ? Icons.fingerprint_rounded
                            : Icons.phonelink_lock_rounded),
                        label: Text(fp ? 'Use fingerprint' : 'Use phone lock'),
                      ),
                    ] else ...[
                      Center(
                        child: Semantics(
                          button: true,
                          label: fp
                              ? 'Unlock with fingerprint'
                              : 'Unlock with phone lock',
                          child: Material(
                            color: AppColors.forest,
                            shape: const CircleBorder(
                                side: BorderSide(
                                    color: AppColors.gold, width: 1.4)),
                            child: InkWell(
                              key: const ValueKey('lock-fingerprint'),
                              customBorder: const CircleBorder(),
                              onTap: _fingerprint,
                              child: SizedBox.square(
                                dimension: 112,
                                child: Icon(
                                    fp
                                        ? Icons.fingerprint_rounded
                                        : Icons.phonelink_lock_rounded,
                                    size: 56,
                                    color: AppColors.gold),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 64,
                        child: Center(child: _status(text)),
                      ),
                      OutlinedButton(
                        key: const ValueKey('lock-use-pin'),
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _usePin = true;
                                  _error = null;
                                }),
                        child: const Text('Use PIN instead'),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    TextButton(
                      key: const ValueKey('lock-sign-out'),
                      onPressed: _busy ? null : _signOut,
                      child: Text(
                          me == null ? 'Sign out' : 'Not ${me.firstName}? Sign out',
                          style: text.bodySmall
                              ?.copyWith(color: AppColors.textSecondary)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _status(TextTheme text) {
    if (_busy && _usePin) {
      return const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
              strokeWidth: 2.4, color: AppColors.forest));
    }
    if (_error == null) return null;
    return Text(_error!,
        key: const ValueKey('lock-error'),
        textAlign: TextAlign.center,
        style: text.bodySmall?.copyWith(
            color: AppColors.attention, fontWeight: FontWeight.w600));
  }
}
