import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/care_repository.dart';
import '../../data/guests/donor.dart';
import '../../data/guests/guest_visit.dart';
import '../../state/app_scope.dart';
import '../visitors/guest_sheets.dart' show sendThankYou;
import 'donor_link.dart';
import 'amount_check.dart';
import '../../core/widgets/when_picker.dart';

/// What arrived without anyone visiting.
enum _Kind {
  money('Money', Icons.volunteer_activism_outlined, GuestPurpose.donateMoney),
  meal('Meal sponsorship', Icons.restaurant_outlined, GuestPurpose.sponsorMeal),
  items('Things', Icons.inventory_2_outlined, GuestPurpose.donateItems);

  const _Kind(this.label, this.icon, this.purpose);
  final String label;
  final IconData icon;
  final GuestPurpose purpose;
}

/// Record money or things that came without a visit — UPI, bank transfer,
/// a cheque by post, a shop delivering rice. Creates a receipt for money.
///
/// [amount] and [notes] pre-fill the form (e.g. after a donor scanned the
/// UPI QR on the Scan & Support screen).
Future<void> showDonationSheet(BuildContext context,
        {Donor? donor, int? amount, String? notes}) =>
    showAppSheet<void>(
      context,
      title: 'Record a donation',
      subtitle: 'Money, a meal sponsorship or things received',
      builder: (_) =>
          _DonationForm(donor: donor, amount: amount, notes: notes),
    );

class _DonationForm extends StatefulWidget {
  const _DonationForm({this.donor, this.amount, this.notes});
  final Donor? donor;
  final int? amount;
  final String? notes;

  @override
  State<_DonationForm> createState() => _DonationFormState();
}

class _DonationFormState extends State<_DonationForm> {
  Donor? _donor;
  _Kind _kind = _Kind.money;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _amount = TextEditingController();
  final _ref = TextEditingController();
  final _occasion = TextEditingController();
  final _item = TextEditingController();
  final _notes = TextEditingController();
  final _items = <String>[];
  PayMode _pay = PayMode.upi;
  MealSlot? _meal;
  DateTime _received = DateTime.now();
  DateTime _serveOn = DateTime.now();
  bool _thank = true;
  final _extras = ProfileExtras();

  @override
  void initState() {
    super.initState();
    if (widget.donor != null) _use(widget.donor!, notify: false);
    if (widget.amount != null) _amount.text = '${widget.amount}';
    if (widget.notes != null) _notes.text = widget.notes!;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _amount, _ref, _occasion, _item, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _use(Donor d, {bool notify = true}) {
    void apply() {
      _donor = d;
      _name.text = d.organisation.isNotEmpty ? d.organisation : d.name;
      _phone.text = d.phone;
    }

    notify ? setState(apply) : apply();
  }

  bool get _money => _kind != _Kind.items;
  int get _amountValue => int.tryParse(_amount.text) ?? 0;

  String get _phoneValue => _phone.text.trim();

  bool get _canThank =>
      _phoneValue.length == 10 && (_donor == null || _donor!.okToContact);

  List<String> get _missing => [
        if (_money && _amountValue <= 0) 'the amount',
        if (_kind == _Kind.meal && _meal == null) 'which meal',
        if (_kind == _Kind.items && _items.isEmpty) 'what came',
        if (_phoneValue.isNotEmpty && _phoneValue.length != 10)
          'a 10-digit phone',
      ];

  String get _refLabel => switch (_kind) {
        _Kind.items => 'How did it come?',
        _ => switch (_pay) {
            PayMode.upi => 'UTR / transaction ID',
            PayMode.bank => 'Bank reference (UTR)',
            PayMode.cheque => 'Cheque number & bank',
            PayMode.cash => 'Who brought the cash?',
          },
      };

  void _addItem([String? v]) {
    final t = (v ?? _item.text).trim();
    if (t.isEmpty || _items.contains(t)) return;
    setState(() {
      _items.add(t);
      if (v == null) _item.clear();
    });
  }

  Future<void> _pickDate(DateTime current, ValueChanged<DateTime> set,
      {bool future = false}) async {
    final now = DateTime.now();
    final d = await pickDate(
      context,
      initial: current,
      first: now.subtract(const Duration(days: 365)),
      last: future ? now.add(const Duration(days: 365)) : now,
      title: 'Which day?',
    );
    if (d != null) setState(() => set(d));
  }

  GuestVisit _build(String? donorId) {
    final d = _donor;
    final r = _received;
    return GuestVisit(
      id: '',
      name: d == null ? _name.text.trim() : d.name,
      organisation: d?.organisation ?? '',
      phone: _phoneValue,
      purpose: _kind.purpose,
      status: GuestStatus.done,
      checkIn: DateTime(r.year, r.month, r.day, DateTime.now().hour,
          DateTime.now().minute),
      occasion: [
        _occasion.text.trim(),
        if (_kind == _Kind.meal && !_sameDay(_serveOn, r))
          'Serve on ${Formatters.dayDate(_serveOn)}',
      ].where((x) => x.isNotEmpty).join(' · '),
      meal: _kind == _Kind.meal ? _meal : null,
      servings: _kind == _Kind.meal ? CareRepository.house.residents : 0,
      items: _kind == _Kind.items ? List.of(_items) : const [],
      amount: _money ? _amountValue : 0,
      payMode: _money ? _pay : null,
      reference: _ref.text.trim(),
      notes: _notes.text.trim(),
      donorId: donorId,
      inPerson: false,
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final missing = _missing;
    final match = _donor == null
        ? AppScope.of(context).guests.donorByPhone(_phoneValue)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------------------------------------------------------- From
        if (_donor != null)
          DonorLinkCard(
            donor: _donor!,
            title: 'FROM',
            onAction: () => setState(() {
              _donor = null;
              _name.clear();
              _phone.clear();
            }),
          )
        else ...[
          DonorFinder(
              onPick: _use, label: 'Given before? Find their profile'),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'From',
            hint: 'Name or group — leave empty if anonymous',
            controller: _name,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Phone',
            hint: 'Optional — to thank them',
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            onChanged: (_) => setState(() {}),
          ),
          if (match != null) ...[
            const SizedBox(height: AppSpacing.sm),
            DonorLinkCard(
              donor: match,
              title: 'THIS NUMBER HAS A PROFILE',
              actionLabel: 'Use it',
              onAction: () => _use(match),
            ),
          ],
          if (_name.text.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            ProfileExtrasEditor(
              extras: _extras,
              name: _name.text,
              existing: profileFor(AppScope.of(context).guests,
                  name: _name.text, phone: _phoneValue),
              onChanged: () => setState(() {}),
            ),
          ],
        ],

        // ---------------------------------------------------------- What
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('What came?', required: true),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<_Kind>(
          options: [
            for (final k in _Kind.values) ChoiceOption(k, k.label, icon: k.icon),
          ],
          selected: {_kind},
          onChanged: (s) => setState(() {
            _kind = s.first;
            _ref.clear();
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_money) ...[
          AppTextField(
            label: 'Amount',
            required: true,
            controller: _amount,
            prefixIcon: Icons.currency_rupee_rounded,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            helper: amountInWords(_amount.text),
            warn: _amountValue >= bigAmount,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
          const FieldLabel('Received by'),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<PayMode>(
            options: const [
              ChoiceOption(PayMode.upi, 'UPI', icon: Icons.qr_code_2_rounded),
              ChoiceOption(PayMode.bank, 'Bank transfer',
                  icon: Icons.account_balance_outlined),
              ChoiceOption(PayMode.cheque, 'Cheque',
                  icon: Icons.receipt_long_outlined),
              ChoiceOption(PayMode.cash, 'Cash', icon: Icons.payments_outlined),
            ],
            selected: {_pay},
            onChanged: (s) => setState(() => _pay = s.first),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_kind == _Kind.meal) ...[
          const FieldLabel('Which meal?', required: true),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<MealSlot>(
            options: [for (final m in MealSlot.values) ChoiceOption(m, m.label)],
            selected: {?_meal},
            onChanged: (s) => setState(() => _meal = s.first),
          ),
          const SizedBox(height: AppSpacing.md),
          _DateBox(
            label: 'Serve on',
            date: _serveOn,
            onTap: () => _pickDate(_serveOn, (d) => _serveOn = d, future: true),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_kind == _Kind.items) ...[
          const FieldLabel('What came?', required: true),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Item',
                  hint: 'e.g. Rice 100 kg',
                  controller: _item,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: IconButton.filled(
                  tooltip: 'Add item',
                  onPressed: _addItem,
                  style: IconButton.styleFrom(
                      backgroundColor: AppColors.forest,
                      minimumSize: const Size(52, 52)),
                  icon: const Icon(Icons.add_rounded, color: AppColors.ivory),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in _items)
                InputChip(
                  label: Text(i),
                  onDeleted: () => setState(() => _items.remove(i)),
                  backgroundColor: AppColors.sage,
                  side: BorderSide.none,
                ),
              for (final q in const [
                'Rice', 'Groceries', 'Vegetables', 'Clothes', 'Medicines',
                'Adult diapers'
              ])
                if (!_items.any((i) => i.startsWith(q)))
                  ActionChip(
                    label: Text('+ $q'),
                    onPressed: () => _addItem(q),
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: AppColors.hairline),
                  ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FieldLabel(_refLabel),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<String>(
            options: const [
              ChoiceOption('Shop delivery', 'Shop delivery',
                  icon: Icons.storefront_outlined),
              ChoiceOption('Courier', 'Courier',
                  icon: Icons.local_shipping_outlined),
              ChoiceOption('Dropped at office', 'Dropped at office',
                  icon: Icons.door_front_door_outlined),
            ],
            selected: {if (_ref.text.isNotEmpty) _ref.text},
            onChanged: (s) => setState(() => _ref.text = s.first),
          ),
          const SizedBox(height: AppSpacing.md),
        ] else ...[
          AppTextField(
            label: _refLabel,
            hint: 'Optional',
            controller: _ref,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppTextField(
          label: _kind == _Kind.meal ? 'Occasion' : 'For',
          hint: _kind == _Kind.meal
              ? 'Optional — e.g. In memory of father'
              : 'Optional — e.g. medicines, Onam, general',
          controller: _occasion,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: AppSpacing.md),
        _DateBox(
          label: 'Received on',
          date: _received,
          onTap: () => _pickDate(_received, (d) => _received = d),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Notes',
          hint: 'Optional',
          controller: _notes,
          maxLines: 2,
        ),
        // The new-profile card above already says a profile will be made.
        if (_donor == null &&
            (_name.text.trim().isEmpty ||
                profileFor(AppScope.of(context).guests,
                        name: _name.text, phone: _phoneValue) !=
                    null)) ...[
          const SizedBox(height: AppSpacing.md),
          TrackedOnProfile(
            existing: profileFor(AppScope.of(context).guests,
                name: _name.text, phone: _phoneValue),
            name: _name.text,
          ),
        ],
        if (_canThank) ...[
          const SizedBox(height: AppSpacing.md),
          SwitchRow(
            title: 'Send a thank-you on WhatsApp',
            subtitle: _money
                ? 'With the receipt number.'
                : 'Opens WhatsApp with a ready message.',
            value: _thank,
            onChanged: (v) => setState(() => _thank = v),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Still needed: ${missing.join(', ')}',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        AsyncButton(
          label: _money ? 'Save & make receipt' : 'Save donation',
          icon: Icons.check_rounded,
          onPressed: missing.isNotEmpty
              ? null
              : () async {
                  if (_money &&
                      !await confirmBigAmount(context, _amountValue)) {
                    return;
                  }
                  if (!context.mounted) return;
                  final guests = AppScope.read(context).guests;
                  // Every gift is kept on a donor profile.
                  final donorId =
                      await ensureDonorFor(guests, _build(null),
                          picked: _donor, extras: _extras);
                  final saved = await guests.recordGift(_build(donorId));
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  showToast(
                      saved.receiptNo.isEmpty
                          ? 'From ${saved.who}'
                          : 'Receipt ${saved.receiptNo} · ${saved.who}',
                      title: 'Donation recorded');
                  if (_canThank && _thank && await sendThankYou(saved)) {
                    await guests.markThanked(saved.id);
                  }
                },
        ),
      ],
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox(
      {required this.label, required this.date, required this.onTap});
  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        const SizedBox(height: AppSpacing.xs),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_outlined,
                      size: 20, color: AppColors.forest),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                        [
                          if (['Today', 'Yesterday', 'Tomorrow']
                              .contains(Formatters.relativeDay(date)))
                            Formatters.relativeDay(date),
                          Formatters.dayDate(date),
                        ].join(' · '),
                        style: text.bodyLarge),
                  ),
                  const Text('Change',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
