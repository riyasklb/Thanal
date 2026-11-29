import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/giving_info.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/toast.dart';
import '../../data/care_repository.dart';
import '../shared/page_header.dart';
import 'donation_sheet.dart';

/// What a gift is for — shown to the donor and kept on the record.
enum GivePurpose {
  general('Where most needed', Icons.favorite_border_rounded),
  food('Food & meals', Icons.restaurant_outlined),
  care('Medicines & care', Icons.medical_services_outlined),
  college('Medical College project', Icons.local_hospital_outlined);

  const GivePurpose(this.label, this.icon);
  final String label;
  final IconData icon;
}

const _presets = [500, 1000, 2500, 5000];

/// "Scan & Support": the trust's UPI QR, bank accounts and drop-off
/// details, ready to show a donor standing at the desk. A full-screen
/// donor view turns the tablet towards them; once they have paid, the
/// gift is recorded with one tap.
class GiveScreen extends StatefulWidget {
  const GiveScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const GiveScreen()));

  @override
  State<GiveScreen> createState() => _GiveScreenState();
}

class _GiveScreenState extends State<GiveScreen> {
  int? _preset; // null = any amount
  bool _other = false;
  final _otherCtrl = TextEditingController();
  GivePurpose _purpose = GivePurpose.general;

  @override
  void dispose() {
    _otherCtrl.dispose();
    super.dispose();
  }

  int? get _amount {
    if (_other) {
      final v = int.tryParse(_otherCtrl.text.trim());
      return v == null || v <= 0 ? null : v;
    }
    return _preset;
  }

  String get _qr => GivingInfo.upiQr(amount: _amount);

  Future<void> _showToDonor() async {
    final record = await Navigator.of(context, rootNavigator: true)
        .push<bool>(PageRouteBuilder(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 350),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, _, _) =>
          DonorDisplay(qr: _qr, amount: _amount, purpose: _purpose),
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ));
    if (record == true && mounted) await _record();
  }

  Future<void> _record() => showDonationSheet(
        context,
        amount: _amount,
        notes: [
          if (_purpose != GivePurpose.general) 'For: ${_purpose.label}',
          'Paid by scanning the QR on the tablet',
        ].join(' · '),
      );

  Future<void> _share() async {
    final text =
        GivingInfo.shareText(amount: _amount, purpose: _purpose.label);
    final ok = await launchUrl(
      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok) {
      await Clipboard.setData(ClipboardData(text: text));
      showToast('Paste them into any message.',
          title: 'Giving details copied', tone: ToastTone.info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 820;
          final header = PageHeader(
            title: 'Scan & Support',
            subtitle: 'A donor at the desk can pay by UPI or bank transfer',
            trailing: IconButton(
              tooltip: 'Send giving details on WhatsApp',
              onPressed: _share,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.cream,
                minimumSize:
                    const Size(AppSpacing.minTouch, AppSpacing.minTouch),
              ),
              icon: const Icon(Icons.share_outlined, color: AppColors.forest),
            ),
          );

          final qr = _QrCard(
            key: const ValueKey('give-qr'),
            data: _qr,
            amount: _amount,
            purpose: _purpose,
          );
          final choose = _ChooseCard(
            preset: _preset,
            other: _other,
            otherCtrl: _otherCtrl,
            purpose: _purpose,
            onPreset: (v) => setState(() {
              _other = false;
              _preset = v;
            }),
            onOther: () => setState(() => _other = true),
            onOtherChanged: () => setState(() {}),
            onPurpose: (p) => setState(() => _purpose = p),
          );
          final actions = _Actions(
            onShow: _showToDonor,
            onRecord: _record,
            onShare: _share,
          );
          const banks = _BanksCard();
          const things = _ThingsCard();

          if (wide) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(bottom: bottom + 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              qr,
                              const SizedBox(height: 16),
                              actions,
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 11,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              choose,
                              const SizedBox(height: 16),
                              banks,
                              const SizedBox(height: 16),
                              things,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.only(bottom: bottom + 40),
            children: [
              header,
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    choose,
                    const SizedBox(height: 16),
                    qr,
                    const SizedBox(height: 16),
                    actions,
                    const SizedBox(height: 16),
                    banks,
                    const SizedBox(height: 16),
                    things,
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

// ------------------------------------------------------------------ cards

BoxDecoration _cardDecoration() => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      border: Border.all(color: AppColors.hairline),
      boxShadow: const [
        BoxShadow(
            color: Color(0x0F1E293B), blurRadius: 24, offset: Offset(0, 10)),
      ],
    );

Widget _label(BuildContext context, String s) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(s, style: Theme.of(context).textTheme.labelSmall),
    );

/// The QR as a donor sees it: brand band, code, payee and UPI ID.
class _QrCard extends StatelessWidget {
  const _QrCard({
    super.key,
    required this.data,
    required this.amount,
    required this.purpose,
  });

  final String data;
  final int? amount;
  final GivePurpose purpose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: const BoxDecoration(gradient: AppColors.greenGradient),
            child: Row(
              children: [
                const _Logo(size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SCAN TO DONATE',
                          style: text.labelSmall?.copyWith(
                              color: AppColors.sun, letterSpacing: 1.4)),
                      const SizedBox(height: 2),
                      Text(GivingInfo.trustName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall
                              ?.copyWith(color: AppColors.ivory)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Column(
              children: [
                LayoutBuilder(builder: (context, c) {
                  final size = c.maxWidth.clamp(160.0, 300.0);
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _Qr(key: ValueKey(data), data: data, size: size),
                  );
                }),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    amount == null ? 'Any amount' : Formatters.inr(amount!),
                    key: ValueKey(amount),
                    style: AppTypography.stat(30)
                        .copyWith(color: AppColors.charcoal),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  amount == null
                      ? 'The donor types the amount in their UPI app'
                      : 'Their UPI app opens with this amount filled in',
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
                const SizedBox(height: 14),
                const _UpiIdRow(),
                const SizedBox(height: 14),
                const _UpiApps(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Qr extends StatelessWidget {
  const _Qr({super.key, required this.data, required this.size});
  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'UPI QR code for ${GivingInfo.trustName}',
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.hairline),
          ),
          child: QrImageView(
            data: data,
            size: size,
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
            eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square, color: Color(0xFF111827)),
            dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Color(0xFF111827)),
          ),
        ),
      );
}

class _Logo extends StatelessWidget {
  const _Logo({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.06),
        decoration: const BoxDecoration(
            color: Colors.white, shape: BoxShape.circle),
        child: ClipOval(
          child: Image.asset('assets/images/gandhibhavan_logo.png',
              fit: BoxFit.contain),
        ),
      );
}

class _UpiIdRow extends StatelessWidget {
  const _UpiIdRow();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      semanticLabel: 'Copy UPI ID',
      onTap: () => _copy(GivingInfo.upiId, 'UPI ID copied'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('UPI ID  ', style: text.bodySmall),
            Text(GivingInfo.upiId,
                style: text.titleSmall?.copyWith(letterSpacing: 0.2)),
            const SizedBox(width: 8),
            const Icon(Icons.copy_rounded, size: 16, color: AppColors.goldDeep),
          ],
        ),
      ),
    );
  }
}

class _UpiApps extends StatelessWidget {
  const _UpiApps({this.onDark = false});
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    const apps = ['GPay', 'PhonePe', 'Paytm', 'BHIM', 'Any bank app'];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final a in apps)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: onDark ? Colors.white.withValues(alpha: 0.08) : null,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                  color: onDark
                      ? Colors.white.withValues(alpha: 0.25)
                      : AppColors.hairline),
            ),
            child: Text(a,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: onDark ? AppColors.ivory : AppColors.textSecondary,
                )),
          ),
      ],
    );
  }
}

/// Amount and purpose.
class _ChooseCard extends StatelessWidget {
  const _ChooseCard({
    required this.preset,
    required this.other,
    required this.otherCtrl,
    required this.purpose,
    required this.onPreset,
    required this.onOther,
    required this.onOtherChanged,
    required this.onPurpose,
  });

  final int? preset;
  final bool other;
  final TextEditingController otherCtrl;
  final GivePurpose purpose;
  final ValueChanged<int?> onPreset;
  final VoidCallback onOther;
  final VoidCallback onOtherChanged;
  final ValueChanged<GivePurpose> onPurpose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(context, 'AMOUNT'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Pill(
                label: 'Any amount',
                selected: !other && preset == null,
                onTap: () => onPreset(null),
              ),
              for (final p in _presets)
                _Pill(
                  label: Formatters.inr(p),
                  selected: !other && preset == p,
                  onTap: () => onPreset(p),
                ),
              _Pill(label: 'Other', selected: other, onTap: onOther),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: other
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextField(
                      key: const ValueKey('give-other-amount'),
                      controller: otherCtrl,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(7),
                      ],
                      onChanged: (_) => onOtherChanged(),
                      style: AppTypography.stat(22)
                          .copyWith(color: AppColors.charcoal),
                      decoration: const InputDecoration(
                        prefixText: '₹ ',
                        hintText: 'Amount',
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 20),
          _label(context, 'FOR'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in GivePurpose.values)
                _Pill(
                  label: p.label,
                  icon: p.icon,
                  selected: purpose == p,
                  onTap: () => onPurpose(p),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '“Any amount” is the same QR as the printed Federal Bank standee. '
            'Pick an amount when the donor has told you how much.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.forest : AppColors.cream,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 17,
                    color: selected ? AppColors.sun : AppColors.forest),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.ivory : AppColors.charcoal,
                  )),
            ],
          ),
        ),
      );
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.onShow,
    required this.onRecord,
    required this.onShare,
  });

  final VoidCallback onShow;
  final VoidCallback onRecord;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            key: const ValueKey('give-show'),
            onPressed: onShow,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.charcoal,
              minimumSize: const Size.fromHeight(56),
              textStyle:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            icon: const Icon(Icons.fullscreen_rounded),
            label: const Text('Turn towards the donor'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onRecord,
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Payment received'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onShare,
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Send details'),
                ),
              ),
            ],
          ),
        ],
      );
}

class _BanksCard extends StatelessWidget {
  const _BanksCard();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(context, 'BANK TRANSFER · NEFT / IMPS / RTGS'),
          Text(GivingInfo.trustName, style: text.titleMedium),
          const SizedBox(height: 4),
          for (final (i, a) in GivingInfo.banks.indexed) ...[
            if (i > 0) const Divider(height: 24),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                      color: AppColors.sand, shape: BoxShape.circle),
                  child: const Icon(Icons.account_balance_outlined,
                      size: 18, color: AppColors.goldDeep),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${a.bank} · ${a.branch}',
                      style: text.titleSmall),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _CopyLine(label: 'Account no.', value: a.accountNumber),
            _CopyLine(label: 'IFSC', value: a.ifsc),
          ],
        ],
      ),
    );
  }
}

class _CopyLine extends StatelessWidget {
  const _CopyLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _copy(value, '$label copied'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
        child: Row(
          children: [
            SizedBox(width: 96, child: Text(label, style: text.bodySmall)),
            Expanded(
              child: Text(value,
                  style: text.titleSmall?.copyWith(
                      letterSpacing: 0.6,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ),
            const Icon(Icons.copy_rounded, size: 18, color: AppColors.goldDeep),
          ],
        ),
      ),
    );
  }
}

class _ThingsCard extends StatelessWidget {
  const _ThingsCard();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(context, 'GIVING THINGS'),
          Text('Rice, clothes, medicines, bedding', style: text.titleMedium),
          const SizedBox(height: 4),
          Text('Bring them to the desk, or send them to:',
              style: text.bodySmall),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.place_outlined,
                  size: 20, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                child: Text(GivingInfo.shippingAddress,
                    style: text.bodyMedium?.copyWith(height: 1.45)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in GivingInfo.dropOffPhones)
                ActionChip(
                  avatar: const Icon(Icons.call_outlined,
                      size: 16, color: AppColors.forest),
                  label: Text(p),
                  onPressed: () => launchUrl(
                      Uri.parse('tel:${p.replaceAll(' ', '')}')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

void _copy(String value, String message) {
  Clipboard.setData(ClipboardData(text: value));
  HapticFeedback.selectionClick();
  showToast(message, tone: ToastTone.info);
}

// -------------------------------------------------------- donor display

/// Full screen, turned towards the donor: big QR, the amount, and a thank
/// you once they have paid. Returns true when staff want to record it.
class DonorDisplay extends StatefulWidget {
  const DonorDisplay({
    super.key,
    required this.qr,
    required this.amount,
    required this.purpose,
  });

  final String qr;
  final int? amount;
  final GivePurpose purpose;

  @override
  State<DonorDisplay> createState() => _DonorDisplayState();
}

class _DonorDisplayState extends State<DonorDisplay> {
  bool _thanked = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  String get _residents => Formatters.number(CareRepository.house.residents);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.forest,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.greenGradient),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: _thanked ? _thanks(context) : _scan(context),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: _StaffControls(
                  thanked: _thanked,
                  onPaid: () => setState(() => _thanked = true),
                  onClose: () => Navigator.of(context).pop(false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scan(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      key: const ValueKey('scan'),
      builder: (context, c) {
        final landscape = c.maxWidth > c.maxHeight * 1.1;
        final qrSize = landscape
            ? (c.maxHeight * 0.62).clamp(200.0, 460.0)
            : (c.maxWidth * 0.62).clamp(200.0, 460.0);

        final amount = Text(
          widget.amount == null
              ? 'Any amount you wish'
              : Formatters.inr(widget.amount!),
          style: widget.amount == null
              ? AppTypography.serif(26, color: AppColors.sun)
              : AppTypography.stat(44).copyWith(color: AppColors.sun),
        );

        final words = Column(
          crossAxisAlignment: landscape
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Logo(size: 76),
            const SizedBox(height: 22),
            Text('Scan & Support',
                textAlign: landscape ? TextAlign.start : TextAlign.center,
                style: AppTypography.serif(landscape ? 48 : 38,
                    color: AppColors.ivory)),
            const SizedBox(height: 10),
            Text(
              'Your gift feeds, heals and shelters\n$_residents people at Gandhibhavan.',
              textAlign: landscape ? TextAlign.start : TextAlign.center,
              style: text.titleMedium?.copyWith(
                  color: AppColors.ivory.withValues(alpha: 0.85),
                  height: 1.45,
                  fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 26),
            amount,
            if (widget.purpose != GivePurpose.general) ...[
              const SizedBox(height: 6),
              Text('for ${widget.purpose.label.toLowerCase()}',
                  style: text.titleMedium
                      ?.copyWith(color: AppColors.ivory.withValues(alpha: 0.8))),
            ],
          ],
        );

        final code = Container(
          padding: const EdgeInsets.fromLTRB(26, 26, 26, 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 40,
                  offset: Offset(0, 18)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QrImageView(
                data: widget.qr,
                size: qrSize,
                padding: EdgeInsets.zero,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square, color: Color(0xFF111827)),
                dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF111827)),
              ),
              const SizedBox(height: 14),
              Text('Scan with any UPI app',
                  style: text.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('ഏത് യുപിഐ ആപ്പ് ഉപയോഗിച്ചും സ്കാൻ ചെയ്യാം',
                  style: text.bodySmall),
              const SizedBox(height: 6),
              Text(GivingInfo.trustName.toUpperCase(),
                  style: text.labelSmall
                      ?.copyWith(color: AppColors.textSecondary)),
            ],
          ),
        );

        if (landscape) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(56, 40, 56, 32),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      words,
                      const SizedBox(height: 30),
                      const _UpiApps(onDark: true),
                    ],
                  ),
                ),
                const SizedBox(width: 40),
                code,
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 64, 24, 32),
          child: Column(
            children: [
              words,
              const SizedBox(height: 28),
              code,
              const SizedBox(height: 22),
              const _UpiApps(onDark: true),
            ],
          ),
        );
      },
    );
  }

  Widget _thanks(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      key: const ValueKey('thanks'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(
                    color: AppColors.gold, shape: BoxShape.circle),
                child: const Icon(Icons.favorite_rounded,
                    size: 60, color: AppColors.ivory),
              ),
            ),
            const SizedBox(height: 28),
            Text('Thank you',
                style: AppTypography.serif(56, color: AppColors.ivory)),
            const SizedBox(height: 6),
            Text('ഹൃദയം നിറഞ്ഞ നന്ദി',
                style: text.titleLarge?.copyWith(color: AppColors.sun)),
            const SizedBox(height: 16),
            Text(
              'Your kindness reaches the $_residents people\nwho call Gandhibhavan home.',
              textAlign: TextAlign.center,
              style: text.titleMedium?.copyWith(
                  color: AppColors.ivory.withValues(alpha: 0.85),
                  height: 1.45,
                  fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 40),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  key: const ValueKey('display-record'),
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: AppColors.charcoal,
                    minimumSize: const Size(220, 54),
                  ),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Record & give receipt'),
                ),
                OutlinedButton.icon(
                  onPressed: () => setState(() => _thanked = false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ivory,
                    side: BorderSide(
                        color: AppColors.ivory.withValues(alpha: 0.4)),
                    minimumSize: const Size(180, 54),
                  ),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('Show QR again'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Small controls for staff, kept quiet so the donor sees the QR.
class _StaffControls extends StatelessWidget {
  const _StaffControls({
    required this.thanked,
    required this.onPaid,
    required this.onClose,
  });

  final bool thanked;
  final VoidCallback onPaid;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      foregroundColor: AppColors.ivory,
      backgroundColor: Colors.white.withValues(alpha: 0.10),
      minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      shape: const StadiumBorder(),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!thanked) ...[
          TextButton.icon(
            key: const ValueKey('display-paid'),
            onPressed: onPaid,
            style: style,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Paid'),
          ),
          const SizedBox(width: 8),
        ],
        IconButton(
          key: const ValueKey('display-close'),
          tooltip: 'Close',
          onPressed: onClose,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.10),
            minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
          ),
          icon: const Icon(Icons.close_rounded, color: AppColors.ivory),
        ),
      ],
    );
  }
}
