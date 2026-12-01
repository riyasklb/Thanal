import 'package:flutter/material.dart';
import '../../core/layout/keyboard.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../data/auth/auth_api.dart';
import '../../data/care_repository.dart';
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
///
/// Phones: the house photo on top, the form on a cream sheet below.
/// Tablets (landscape): the house and what Thanal is on the left, the form
/// on the right.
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
  void initState() {
    super.initState();
    _phone.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  String get _number => _phone.text.replaceAll(RegExp(r'\D'), '');

  // ------------------------------------------------------------- Logic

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

  // -------------------------------------------------------------- Layout

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = Breakpoints.useSidebar(context) && size.width >= 900;
    final onPhone = _step == _Step.phone;

    final form = AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: const Offset(0.04, 0), end: Offset.zero)
              .animate(a),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(_step), child: _form(wide)),
    );

    final Widget body;
    if (wide) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The keyboard covers the photo panel instead of squashing it.
          const Expanded(
              flex: 11,
              child: IgnoreKeyboard(
                  child: _BrandPanel(wide: true, compact: false))),
          Expanded(
            flex: 9,
            child: SafeArea(
              left: false,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 48, vertical: 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: form,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      final top = MediaQuery.paddingOf(context).top;
      final heroHeight = (onPhone ? 300.0 : 168.0) + top;
      body = Stack(
        children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            top: 0,
            left: 0,
            right: 0,
            height: heroHeight + 40,
            child: _BrandPanel(wide: false, compact: !onPhone),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            top: heroHeight,
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.ivory,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(34)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 24,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(AppSpacing.gutter, 26,
                    AppSpacing.gutter, MediaQuery.paddingOf(context).bottom + 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: form,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return PopScope(
      canPop: onPhone,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent),
        child: Scaffold(
          backgroundColor: AppColors.ivory,
          resizeToAvoidBottomInset: true,
          body: body,
        ),
      ),
    );
  }

  Widget _form(bool wide) {
    final text = Theme.of(context).textTheme;
    final name = AppScope.of(context).auth.current?.firstName;
    final setupStep = _step == _Step.newPin || _step == _Step.confirmPin;

    final (overline, title, subtitle) = switch (_step) {
      _Step.phone => (
          Formatters.greeting().toUpperCase(),
          'Sign in to Thanal',
          'Use the mobile number your manager added for you.',
        ),
      _Step.secret => (
          'STEP 2 · YOUR PIN',
          'Enter your PIN',
          'First time? Type the 6-digit one-time code your manager gave you.',
        ),
      _Step.newPin => (
          'LAST STEP · MAKE IT YOURS',
          name == null ? 'Choose your PIN' : 'Welcome, $name',
          'Choose your own 6-digit PIN. You’ll use it every time you sign in.',
        ),
      _Step.confirmPin => (
          'LAST STEP · CONFIRM',
          'Enter it once more',
          'Just to be sure you remember it.',
        ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) ...[
          if (_step != _Step.phone) _backLink(),
          const SizedBox(height: 8),
        ],
        if (setupStep) ...[
          _SetupProgress(confirming: _step == _Step.confirmPin),
          const SizedBox(height: 22),
        ],
        Row(
          children: [
            if (!wide && _step != _Step.phone) ...[
              IconButton(
                key: const ValueKey('sign-in-back'),
                tooltip: widget.setup ? 'Sign out' : 'Change number',
                onPressed: _busy ? null : _back,
                style: IconButton.styleFrom(
                    backgroundColor: AppColors.cream,
                    minimumSize: const Size(44, 44)),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(overline,
                  style: text.labelSmall?.copyWith(
                      color: AppColors.goldDeep, letterSpacing: 1.6)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(title, style: AppTypography.serif(wide ? 36 : 30)),
        const SizedBox(height: 6),
        Text(subtitle,
            style: text.bodyLarge?.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 24),
        if (_step == _Step.phone) ..._phoneStep(text) else ..._pinStep(text),
      ],
    );
  }

  Widget _backLink() => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const ValueKey('sign-in-back'),
          onPressed: _busy ? null : _back,
          style: TextButton.styleFrom(
              foregroundColor: AppColors.forest,
              padding: const EdgeInsets.symmetric(horizontal: 4)),
          icon: const Icon(Icons.arrow_back_rounded, size: 18),
          label: Text(widget.setup ? 'Sign out' : 'Use another number'),
        ),
      );

  List<Widget> _phoneStep(TextTheme text) => [
        _PhoneField(controller: _phone, onSubmitted: () async {
          try {
            await _continue();
          } catch (_) {}
        }),
        const SizedBox(height: 16),
        AsyncButton(
          key: const ValueKey('sign-in-continue'),
          label: 'Continue',
          icon: Icons.arrow_forward_rounded,
          onPressed: _continue,
        ),
        const SizedBox(height: 22),
        const _InfoCard(
          icon: Icons.vpn_key_rounded,
          title: 'First time here?',
          body: 'Your manager gives you a one-time code. Enter your number, '
              'type the code where it asks for your PIN, then choose your own PIN.',
        ),
        const SizedBox(height: 8),
        Center(child: _helpButton()),
        if (AppInfo.label.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(AppInfo.label,
              key: const ValueKey('app-version'),
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: AppColors.muted)),
        ],
      ];

  List<Widget> _pinStep(TextTheme text) {
    final quick = AppScope.of(context).quick;
    return [
      if (_step == _Step.secret) ...[
        Center(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
            decoration: BoxDecoration(
              color: AppColors.sage,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.phone_iphone_rounded,
                    size: 18, color: AppColors.forest),
                const SizedBox(width: 8),
                Text('+91 ${_spaced(_number)}',
                    style: text.titleSmall?.copyWith(
                        color: AppColors.forest,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
      ],
      PinDots(filled: _digits.length, error: _error != null),
      SizedBox(
        height: 52,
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
      const SizedBox(height: 12),
      if (_step == _Step.secret && quick.isOnFor(_number)) ...[
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            key: const ValueKey('sign-in-quick'),
            onPressed: _busy ? null : _quick,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.forest,
              side: const BorderSide(color: AppColors.forest, width: 1.2),
              shape: const StadiumBorder(),
            ),
            icon: Icon(quick.hasBiometrics
                ? Icons.fingerprint_rounded
                : Icons.phonelink_lock_rounded),
            label: Text(
                quick.hasBiometrics ? 'Use fingerprint' : 'Use phone lock'),
          ),
        ),
        const SizedBox(height: 8),
      ],
      if (_step == _Step.secret)
        Center(child: _helpButton(label: 'Forgot your PIN?'))
      else
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline_rounded,
                size: 16, color: AppColors.muted),
            const SizedBox(width: 6),
            Flexible(
              child: Text('Don’t use your mobile number or 123456.',
                  style: text.bodySmall),
            ),
          ],
        ),
    ];
  }

  Widget _helpButton({String label = 'Need help signing in?'}) =>
      TextButton.icon(
        key: const ValueKey('sign-in-help'),
        onPressed: () => _showHelp(context),
        style: TextButton.styleFrom(foregroundColor: AppColors.forest),
        icon: const Icon(Icons.help_outline_rounded, size: 18),
        label: Text(label),
      );

  static String _spaced(String n) =>
      n.length == 10 ? '${n.substring(0, 5)} ${n.substring(5)}' : n;
}

// ---------------------------------------------------------------- Help

Future<void> _showHelp(BuildContext context) => showAppSheet<void>(
      context,
      title: 'Help signing in',
      subtitle: 'Logins are set up by your manager — never by sign-up.',
      builder: (_) => const Column(
        children: [
          _HelpRow(
            icon: Icons.person_add_alt_1_rounded,
            title: 'I’m new',
            body: 'Ask your manager for a login. They add your mobile number '
                'and give you a one-time code to use the first time.',
          ),
          _HelpRow(
            icon: Icons.lock_reset_rounded,
            title: 'I forgot my PIN',
            body: 'Your manager can reset it in a minute and give you a new '
                'one-time code. Then you choose a new PIN.',
          ),
          _HelpRow(
            icon: Icons.timer_outlined,
            title: 'It says to wait',
            body: 'After 5 wrong tries the phone waits 5 minutes before you '
                'can try again. This keeps residents’ records safe.',
          ),
          _HelpRow(
            icon: Icons.phone_iphone_rounded,
            title: 'My number changed',
            body: 'Tell your manager your new number so they can update your '
                'login.',
            last: true,
          ),
        ],
      ),
    );

class _HelpRow extends StatelessWidget {
  const _HelpRow({
    required this.icon,
    required this.title,
    required this.body,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
                color: AppColors.sage, shape: BoxShape.circle),
            child: Icon(icon, color: AppColors.forest, size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: text.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(body,
                    style: text.bodyMedium
                        ?.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- Parts

const _gold = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE6BB72), Color(0xFFB0712A)],
);

/// The house photo under a forest wash, with the emblem and the name.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.wide, required this.compact});

  final bool wide;

  /// Phone PIN steps: a smaller header to leave room for the keypad.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final pad = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(CareRepository.heroImageUrl,
            fit: BoxFit.cover, alignment: const Alignment(0.2, 0)),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: wide ? Alignment.centerLeft : Alignment.topCenter,
              end: wide ? Alignment.centerRight : Alignment.bottomCenter,
              colors: [
                AppColors.forest.withValues(alpha: 0.94),
                AppColors.forest.withValues(alpha: wide ? 0.70 : 0.62),
                AppColors.forest.withValues(alpha: wide ? 0.45 : 0.88),
              ],
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
        if (wide)
          Padding(
            padding: EdgeInsets.fromLTRB(56, pad.top + 48, 48, pad.bottom + 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Emblem(size: 72),
                const SizedBox(height: 30),
                Text('Thanal',
                    style: AppTypography.serif(64,
                        color: Colors.white, height: 1)),
                const SizedBox(height: 10),
                Text('GANDHIBHAVAN INTERNATIONAL TRUST · PATHANAPURAM',
                    style: text.labelSmall?.copyWith(
                        color: AppColors.sun, letterSpacing: 1.8)),
                const SizedBox(height: 26),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Text(
                    'Every resident, every visitor, every gift — cared for together.',
                    style: AppTypography.serif(26,
                        color: Colors.white.withValues(alpha: 0.92),
                        weight: FontWeight.w500,
                        style: FontStyle.italic,
                        height: 1.3),
                  ),
                ),
                const Spacer(),
                const _Promise(
                    icon: Icons.badge_rounded,
                    text: 'One login for each person — never shared'),
                const _Promise(
                    icon: Icons.visibility_rounded,
                    text: 'You see exactly what your role needs'),
                const _Promise(
                    icon: Icons.history_rounded,
                    text: 'Every change is signed and kept safe'),
              ],
            ),
          )
        else
          Padding(
            padding: EdgeInsets.fromLTRB(24, pad.top + 18, 24, 56),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              // Keep the text lined up with the form's left edge.
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.bottomLeft,
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: compact
                  ? Row(
                      key: const ValueKey('compact'),
                      children: [
                        const _Emblem(size: 46),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Thanal',
                                  style: AppTypography.serif(28,
                                      color: Colors.white, height: 1)),
                              const SizedBox(height: 4),
                              Text('Gandhibhavan · Pathanapuram',
                                  style: text.bodySmall?.copyWith(
                                      color: Colors.white
                                          .withValues(alpha: 0.75))),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      key: const ValueKey('full'),
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _Emblem(size: 62),
                        const SizedBox(height: 18),
                        Text('Thanal',
                            style: AppTypography.serif(46,
                                color: Colors.white, height: 1)),
                        const SizedBox(height: 8),
                        Text('GANDHIBHAVAN INTERNATIONAL TRUST',
                            style: text.labelSmall?.copyWith(
                                color: AppColors.sun, letterSpacing: 1.6)),
                        const SizedBox(height: 4),
                        Text('Together for a happier tomorrow',
                            style: text.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85))),
                      ],
                    ),
            ),
          ),
      ],
    );
  }
}

class _Emblem extends StatelessWidget {
  const _Emblem({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: AppColors.gold.withValues(alpha: 0.85), width: 1.5),
          boxShadow: [
            BoxShadow(
                color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 22),
          ],
        ),
        child: BrandMark(size: size, shadow: false),
      );
}

class _Promise extends StatelessWidget {
  const _Promise({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.1),
                border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.6), width: 1),
              ),
              child: Icon(icon, color: AppColors.sun, size: 19),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(text,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      );
}

/// Big, friendly mobile-number field with the +91 prefix.
class _PhoneField extends StatelessWidget {
  const _PhoneField({required this.controller, required this.onSubmitted});

  final TextEditingController controller;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final digits = controller.text.replaceAll(RegExp(r'\D'), '').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Mobile number',
                style: text.labelLarge?.copyWith(
                    color: AppColors.charcoal, fontWeight: FontWeight.w700)),
            const Spacer(),
            Text('$digits / 10',
                style: text.bodySmall?.copyWith(
                    color: digits == 10 ? AppColors.success : AppColors.muted,
                    fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: digits == 10
                    ? AppColors.success.withValues(alpha: 0.6)
                    : AppColors.hairline,
                width: 1.4),
            boxShadow: [
              BoxShadow(
                color: AppColors.forest.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text('+91',
                    style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.forest)),
              ),
              Expanded(
                child: TextField(
                  key: const ValueKey('input-Mobile number'),
                  controller: controller,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => onSubmitted(),
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600, letterSpacing: 1.6),
                  decoration: InputDecoration(
                    hintText: '98765 43210',
                    hintStyle: text.titleLarge?.copyWith(
                        color: AppColors.muted.withValues(alpha: 0.5),
                        letterSpacing: 1.6),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isCollapsed: true,
                  ),
                ),
              ),
              if (digits == 10)
                const Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Icon(Icons.check_circle_rounded,
                      color: AppColors.success),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.sand.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration:
                const BoxDecoration(shape: BoxShape.circle, gradient: _gold),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: text.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(body,
                    style: text.bodyMedium?.copyWith(
                        color: AppColors.charcoal, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// First-time path: number ✓ → code ✓ → your PIN.
class _SetupProgress extends StatelessWidget {
  const _SetupProgress({required this.confirming});
  final bool confirming;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget dot(String label, {required bool done, bool current = false}) =>
        Column(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: done || current ? _gold : null,
                color: done || current ? null : AppColors.cream,
              ),
              child: Icon(done ? Icons.check_rounded : Icons.password_rounded,
                  size: 16,
                  color: done || current ? Colors.white : AppColors.muted),
            ),
            const SizedBox(height: 6),
            Text(label,
                style: text.labelSmall?.copyWith(
                    color: done || current
                        ? AppColors.goldDeep
                        : AppColors.muted)),
          ],
        );
    Widget line() => Expanded(
          child: Container(
            height: 2,
            margin: const EdgeInsets.only(bottom: 22, left: 6, right: 6),
            decoration: const BoxDecoration(gradient: _gold),
          ),
        );
    return Row(
      children: [
        dot('NUMBER', done: true),
        line(),
        dot('CODE', done: true),
        line(),
        dot(confirming ? 'CONFIRM' : 'YOUR PIN',
            done: false, current: true),
      ],
    );
  }
}
