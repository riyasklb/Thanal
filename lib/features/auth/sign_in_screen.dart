import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/auth/auth_api.dart';
import '../../state/app_scope.dart';
import '../home/presentation/widgets/brand_mark.dart';
import 'pin_pad.dart';

enum _Step { phone, secret, newPin, confirmPin }

/// Sign in with mobile number + 6-digit PIN. The first time (or after a
/// reset) the person types the one-time code their manager gave them in
/// place of the PIN, then chooses their own PIN.
///
/// [setup]: already signed in with a one-time code — go straight to
/// choosing a PIN.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.setup = false});

  final bool setup;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _phone = TextEditingController();
  late _Step _step = widget.setup ? _Step.newPin : _Step.phone;
  String _digits = '';
  String? _error;
  bool _busy = false;
  String _newPin = '';

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  String get _number => _phone.text.replaceAll(RegExp(r'\D'), '');

  Future<void> _continue() async {
    if (_number.length != 10) throw 'Mobile number should be 10 digits.';
    FocusScope.of(context).unfocus();
    setState(() {
      _digits = '';
      _error = null;
      _step = _Step.secret;
    });
    if (AppScope.read(context).quick.isOnFor(_number)) _quick();
  }

  /// Fingerprint / phone lock instead of typing the PIN.
  Future<void> _quick() async {
    if (_busy) return;
    final app = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final (pin, problem) = await app.quick.pinFor(_number);
    if (!mounted) return;
    if (pin == null) {
      setState(() {
        _busy = false;
        _error = problem;
      });
      return;
    }
    try {
      await app.auth.signIn(_number, pin);
    } catch (e) {
      if (!mounted) return;
      final msg = '$e';
      if (msg.startsWith('Wrong')) {
        // PIN was changed or reset since: forget the old copy.
        await app.quick.forget(_number);
        _fail('Your PIN has changed. Please type your new PIN.');
      } else {
        _fail(msg);
      }
    }
  }

  Future<void> _back() async {
    if (widget.setup) {
      // Not finished setting a PIN: sign out and start again.
      await AppScope.read(context).auth.signOut();
      return;
    }
    setState(() {
      _step = _Step.phone;
      _digits = '';
      _error = null;
    });
  }

  void _type(String d) {
    if (_busy || _digits.length >= 6) return;
    setState(() {
      _digits += d;
      _error = null;
    });
    if (_digits.length == 6) _submit();
  }

  void _fail(String message, {_Step? goTo}) {
    HapticFeedback.heavyImpact();
    setState(() {
      _error = message;
      _digits = '';
      _busy = false;
      if (goTo != null) _step = goTo;
    });
  }

  Future<void> _submit() async {
    final auth = AppScope.read(context).auth;
    final quick = AppScope.read(context).quick;
    final entered = _digits;
    switch (_step) {
      case _Step.secret:
        setState(() => _busy = true);
        try {
          // The gate swaps this page for the app, or for "choose your PIN".
          await auth.signIn(_number, entered);
          await quick.update(_number, entered);
        } catch (e) {
          if (mounted) _fail('$e');
        }
      case _Step.newPin:
        final phone = auth.current?.phone ?? _number;
        final weak = AuthApi.weakPin(entered, phone);
        if (weak != null) return _fail(weak);
        setState(() {
          _newPin = entered;
          _digits = '';
          _step = _Step.confirmPin;
        });
      case _Step.confirmPin:
        if (entered != _newPin) {
          return _fail('The two PINs didn’t match. Choose again.',
              goTo: _Step.newPin);
        }
        setState(() => _busy = true);
        try {
          final phone = auth.current!.phone;
          await auth.setPin(entered);
          await quick.update(phone, entered);
        } catch (e) {
          if (mounted) _fail('$e', goTo: _Step.newPin);
        }
      case _Step.phone:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final onPhone = _step == _Step.phone;
    final name = AppScope.of(context).auth.current?.firstName;

    final (title, subtitle) = switch (_step) {
      _Step.phone => ('Sign in', 'Use the mobile number your manager added.'),
      _Step.secret => (
          'Enter your PIN',
          'First time? Enter the 6-digit one-time code your manager gave you.'
        ),
      _Step.newPin => (
          name == null ? 'Choose your PIN' : 'Welcome, $name',
          'Now choose your own 6-digit PIN. Don’t share it with anyone.'
        ),
      _Step.confirmPin => ('Enter it again', 'Just to be sure.'),
    };

    return PopScope(
      canPop: onPhone,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _back();
      },
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: AppSpacing.minTouch,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: onPhone
                            ? null
                            : IconButton(
                                key: const ValueKey('sign-in-back'),
                                tooltip: widget.setup
                                    ? 'Sign out'
                                    : 'Change number',
                                onPressed: _busy ? null : _back,
                                style: IconButton.styleFrom(
                                    backgroundColor: AppColors.cream),
                                icon: const Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    size: 18),
                              ),
                      ),
                    ),
                    SizedBox(height: onPhone ? AppSpacing.xl : AppSpacing.xs),
                    Center(child: BrandMark(size: onPhone ? 76 : 56)),
                    const SizedBox(height: AppSpacing.sm),
                    if (onPhone) ...[
                      Text('Thanal',
                          textAlign: TextAlign.center,
                          style: AppTypography.serif(34)),
                      const SizedBox(height: 2),
                      Text('Gandhibhavan International Trust · Pathanapuram',
                          textAlign: TextAlign.center,
                          style: text.bodySmall),
                      const SizedBox(height: AppSpacing.section),
                    ],
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Column(
                        key: ValueKey(_step),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(title,
                              textAlign:
                                  onPhone ? TextAlign.start : TextAlign.center,
                              style: AppTypography.serif(onPhone ? 26 : 24)),
                          const SizedBox(height: 4),
                          Text(subtitle,
                              textAlign:
                                  onPhone ? TextAlign.start : TextAlign.center,
                              style: text.bodyMedium),
                          if (_step == _Step.secret) ...[
                            const SizedBox(height: 4),
                            Text('+91 $_number',
                                textAlign: TextAlign.center,
                                style: text.labelLarge
                                    ?.copyWith(color: AppColors.forest)),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          if (onPhone) ..._phoneStep(text) else ..._pinStep(text),
                        ],
                      ),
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

  List<Widget> _phoneStep(TextTheme text) => [
        AppTextField(
          label: 'Mobile number',
          controller: _phone,
          hint: '10-digit number',
          keyboardType: TextInputType.phone,
          prefixIcon: Icons.phone_iphone_rounded,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AsyncButton(
          key: const ValueKey('sign-in-continue'),
          label: 'Continue',
          icon: Icons.arrow_forward_rounded,
          onPressed: _continue,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            const Icon(Icons.info_outline_rounded,
                size: 16, color: AppColors.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                  'No login yet, or forgot your PIN? Your manager can set it up in a minute.',
                  style: text.bodySmall),
            ),
          ],
        ),
      ];

  List<Widget> _pinStep(TextTheme text) => [
        PinDots(filled: _digits.length, error: _error != null),
        SizedBox(
          height: 56,
          child: Center(
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: AppColors.forest))
                : _error != null
                    ? Text(_error!,
                        key: const ValueKey('pin-error'),
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(
                            color: AppColors.attention,
                            fontWeight: FontWeight.w600))
                    : null,
          ),
        ),
        PinKeypad(
          enabled: !_busy,
          onDigit: _type,
          onBackspace: () {
            if (_digits.isEmpty) return;
            setState(() => _digits = _digits.substring(0, _digits.length - 1));
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_step == _Step.secret &&
            AppScope.of(context).quick.isOnFor(_number)) ...[
          OutlinedButton.icon(
            key: const ValueKey('sign-in-quick'),
            onPressed: _busy ? null : _quick,
            icon: Icon(AppScope.of(context).quick.hasBiometrics
                ? Icons.fingerprint_rounded
                : Icons.phonelink_lock_rounded),
            label: Text(AppScope.of(context).quick.hasBiometrics
                ? 'Use fingerprint'
                : 'Use phone lock'),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (_step == _Step.secret)
          Text('Forgot your PIN? Ask your manager to reset it.',
              textAlign: TextAlign.center, style: text.bodySmall),
      ];
}
