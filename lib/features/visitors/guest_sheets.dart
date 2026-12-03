import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/care_repository.dart';
import '../../data/guests/donor.dart';
import '../../data/guests/guest_visit.dart';
import '../../state/app_scope.dart';
import '../donors/donor_link.dart';
import '../residents/sheets/visitor_sheets.dart';
import '../donors/amount_check.dart';
import '../../core/widgets/when_picker.dart';

/// Who walks the guest round: the person at the gate first, then roles.
List<String> _escorts(BuildContext context) => [
      ?AppScope.read(context).auth.current?.name,
      'Duty in-charge',
      'Warden',
      'Security guard',
      'Volunteer coordinator',
    ];

void _toast(BuildContext context, String msg, {String? title}) =>
    showToast(msg, title: title);

// ---------------------------------------------------------------- Chooser

/// First question at the gate: is this person here for a resident, or for
/// the house?
Future<void> showCheckInChooser(BuildContext context) async {
  final choice = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (sheet) {
      final text = Theme.of(sheet).textTheme;
      Widget option(int v, IconData icon, Color tint, Color accent,
              String title, String hint) =>
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                onTap: () => Navigator.pop(sheet, v),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration:
                            BoxDecoration(color: tint, shape: BoxShape.circle),
                        child: Icon(icon, color: accent),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                style: text.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(hint,
                                style:
                                    text.bodySmall?.copyWith(fontSize: 12.5)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.muted),
                    ],
                  ),
                ),
              ),
            ),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Who is at the gate?',
                  style: AppTypography.serif(24, height: 1.2)),
              const SizedBox(height: 14),
              option(0, Icons.family_restroom_outlined, AppColors.sage,
                  AppColors.forest, 'Visiting a resident',
                  'Family, relatives, guardians, officials'),
              option(1, Icons.volunteer_activism_outlined, AppColors.sand,
                  AppColors.goldDeep, 'Guest or well-wisher',
                  'Donors, meal sponsors, groups, volunteers'),
              TextButton.icon(
                onPressed: () => Navigator.pop(sheet, 2),
                icon: const Icon(Icons.event_outlined, size: 18),
                label: const Text('Book a visit for later'),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size.fromHeight(48)),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (!context.mounted || choice == null) return;
  switch (choice) {
    case 0:
      await showCheckInSheet(context);
    case 1:
      await showGuestSheet(context);
    case 2:
      await showGuestSheet(context, booking: true);
  }
}

// ------------------------------------------------------------- Guest form

/// Walk-in check-in (pass issued now) or a booking for later.
Future<void> showGuestSheet(BuildContext context,
        {bool booking = false, Donor? donor, DateTime? date}) =>
    showAppSheet<void>(
      context,
      title: booking ? 'Book a visit' : 'Check in a guest',
      subtitle: booking
          ? 'A donor, sponsor or group coming later'
          : 'Donor, sponsor, group or well-wisher',
      builder: (_) => _GuestForm(booking: booking, donor: donor, date: date),
    );

class _GuestForm extends StatefulWidget {
  const _GuestForm({required this.booking, this.donor, this.date});
  final bool booking;
  final Donor? donor;
  final DateTime? date;

  @override
  State<_GuestForm> createState() => _GuestFormState();
}

class _GuestFormState extends State<_GuestForm> {
  GuestPurpose? _purpose;
  bool _choosing = false;
  final _name = TextEditingController();
  final _org = TextEditingController();
  final _phone = TextEditingController();
  final _occasion = TextEditingController();
  final _activity = TextEditingController();
  final _amount = TextEditingController();
  final _item = TextEditingController();
  final _notes = TextEditingController();
  int _group = 1;
  final _items = <String>[];
  MealSlot? _meal;
  late final _servings = TextEditingController(
      text: '${CareRepository.house.residents}');
  PayMode _pay = PayMode.upi;
  String? _escort;
  bool _photos = false;
  late DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 11, minute: 0);
  Donor? _donor;
  bool _saveProfile = false;
  bool _consent = false;

  @override
  void initState() {
    super.initState();
    if (widget.date != null) _date = widget.date!;
    if (widget.donor != null) _useDonor(widget.donor!, notify: false);
  }

  void _useDonor(Donor d, {bool notify = true}) {
    void apply() {
      _donor = d;
      _name.text = d.name;
      _phone.text = d.phone;
      _org.text = d.organisation;
      _saveProfile = false;
    }

    notify ? setState(apply) : apply();
  }

  @override
  void dispose() {
    for (final c in [
      _name, _org, _phone, _occasion, _activity, _amount, _item, _notes,
      _servings
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  DateTime get _when {
    final t = _purpose == GuestPurpose.sponsorMeal && _meal != null
        ? TimeOfDay(hour: _meal!.hour, minute: _meal!.minute)
        : _time;
    return DateTime(_date.year, _date.month, _date.day, t.hour, t.minute);
  }

  /// What still blocks the button, in plain words.
  List<String> get _missing {
    final p = _purpose;
    final phone = _phone.text.trim();
    return [
      if (p == null) 'what brings them',
      if (_name.text.trim().length < 2 && _org.text.trim().length < 2) 'a name',
      if (phone.isNotEmpty && phone.length != 10) 'a 10-digit phone',
      if (p == GuestPurpose.sponsorMeal && _meal == null) 'which meal',
      if (!widget.booking && p == GuestPurpose.donateItems && _items.isEmpty)
        'the items',
      if (!widget.booking &&
          p == GuestPurpose.donateMoney &&
          (int.tryParse(_amount.text) ?? 0) <= 0)
        'the amount',
      if (!widget.booking && _escort == null) 'who escorts them',
      if (_donor == null && _saveProfile && !_consent)
        'their OK to save a profile',
    ];
  }

  void _addItem([String? v]) {
    final item = (v ?? _item.text).trim();
    if (item.isEmpty || _items.contains(item)) return;
    setState(() {
      _items.add(item);
      if (v == null) _item.clear();
    });
  }

  GuestVisit _build([String? donorId]) {
    final p = _purpose!;
    return GuestVisit(
      id: '',
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      organisation: _org.text.trim(),
      groupSize: _group,
      purpose: p,
      status: widget.booking ? GuestStatus.expected : GuestStatus.inHouse,
      expectedAt: widget.booking ? _when : null,
      occasion: _occasion.text.trim(),
      meal: p == GuestPurpose.sponsorMeal ? _meal : null,
      servings: p == GuestPurpose.sponsorMeal
          ? int.tryParse(_servings.text) ?? 0
          : 0,
      items: List.of(_items),
      amount: int.tryParse(_amount.text) ?? 0,
      payMode: (int.tryParse(_amount.text) ?? 0) > 0 ? _pay : null,
      activity: _activity.text.trim(),
      escort: _escort ?? '',
      photoConsent: _photos,
      notes: _notes.text.trim(),
      donorId: donorId ?? _donor?.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = _purpose;
    final missing = _missing;
    final phoneMatch = _donor == null
        ? AppScope.of(context).guests.donorByPhone(_phone.text.trim())
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_donor != null)
          DonorLinkCard(
            donor: _donor!,
            title: 'ADDING TO THEIR RECORD',
            onAction: () => setState(() => _donor = null),
          )
        else
          DonorFinder(onPick: _useDonor),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('What brings them?', required: true),
        const SizedBox(height: AppSpacing.xs),
        if (p != null && !_choosing)
          // Collapsed: just the choice, so the questions sit right below.
          Row(
            children: [
              Expanded(
                child: _PurposeTile(
                    purpose: p,
                    selected: true,
                    onTap: () => setState(() => _choosing = true)),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => setState(() => _choosing = true),
                style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                child: const Text('Change'),
              ),
            ],
          )
        else
          LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in GuestPurpose.values)
                  SizedBox(
                    width: w,
                    child: _PurposeTile(
                      purpose: g,
                      selected: p == g,
                      onTap: () => setState(() {
                        _purpose = g;
                        _choosing = false;
                        if (g.isGroup && _group == 1) _group = 10;
                      }),
                    ),
                  ),
              ],
            );
          }),
        if (p != null) ...[
          const SizedBox(height: AppSpacing.lg),
          if (p.isGroup || p == GuestPurpose.official || p == GuestPurpose.donateItems) ...[
            AppTextField(
              label: p == GuestPurpose.official
                  ? 'Department / office'
                  : 'Group or organisation',
              hint: p == GuestPurpose.official
                  ? 'e.g. Social Justice Dept.'
                  : 'Optional — e.g. NSS, SN College',
              controller: _org,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppTextField(
            label: p.isGroup ? 'Contact person' : 'Name',
            required: true,
            controller: _name,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Phone',
                  hint: 'To thank them',
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _Stepper(
                label: 'People',
                value: _group,
                onChanged: (v) => setState(() => _group = v),
              ),
            ],
          ),
          if (phoneMatch != null) ...[
            const SizedBox(height: AppSpacing.sm),
            DonorLinkCard(
              donor: phoneMatch,
              title: 'THIS NUMBER HAS A PROFILE',
              actionLabel: 'Use it',
              onAction: () => _useDonor(phoneMatch),
            ),
          ],
          ..._purposeFields(context, p),
          if (widget.booking) ...[
            const SizedBox(height: AppSpacing.md),
            _WhenRow(
              date: _date,
              time: p == GuestPurpose.sponsorMeal && _meal != null
                  ? null
                  : _time,
              mealLabel: p == GuestPurpose.sponsorMeal && _meal != null
                  ? '${_meal!.label} · ${Formatters.timeOfDay(_meal!.hour, _meal!.minute)}'
                  : null,
              onDate: (d) => setState(() => _date = d),
              onTime: (t) => setState(() => _time = t),
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.md),
            const FieldLabel('Escorted by', required: true),
            const SizedBox(height: AppSpacing.xs),
            ChoiceWrap<String>(
              options: [for (final e in _escorts(context)) ChoiceOption(e, e)],
              selected: {?_escort},
              onChanged: (s) => setState(() => _escort = s.first),
            ),
            const SizedBox(height: AppSpacing.md),
            HouseRules(
              photoConsent: _photos,
              onPhotoConsent: (v) => setState(() => _photos = v),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Notes',
            hint: 'Optional',
            controller: _notes,
            maxLines: 2,
          ),
          if (_donor == null && phoneMatch == null) ...[
            const SizedBox(height: AppSpacing.md),
            SaveDonorToggle(
              value: _saveProfile,
              consent: _consent,
              onChanged: (v) => setState(() => _saveProfile = v),
              onConsent: (v) => setState(() => _consent = v),
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.lg),
        if (missing.isNotEmpty && p != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Still needed: ${missing.join(', ')}',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        AsyncButton(
          label: widget.booking
              ? 'Book visit'
              : 'Check in & give pass',
          icon: widget.booking ? Icons.event_available_outlined : Icons.badge_outlined,
          onPressed: missing.isNotEmpty
              ? null
              : () async {
                  if (!await confirmBigAmount(
                      context, int.tryParse(_amount.text) ?? 0)) {
                    return;
                  }
                  if (!context.mounted) return;
                  final guests = AppScope.read(context).guests;
                  String? donorId;
                  if (_donor == null && _saveProfile) {
                    donorId = (await guests
                            .saveDonor(donorFromVisit(_build())))
                        .id;
                  }
                  if (widget.booking) {
                    final g = await guests.book(_build(donorId));
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    _toast(context, title: 'Visit booked',
                        '${g.who} on ${Formatters.dayDate(g.expectedAt!)}, ${Formatters.time(g.expectedAt!)}');
                  } else {
                    final g = await guests.walkIn(_build(donorId));
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    await showPassDialog(context, g);
                  }
                },
        ),
      ],
    );
  }

  List<Widget> _purposeFields(BuildContext context, GuestPurpose p) {
    switch (p) {
      case GuestPurpose.donateItems:
        return [
          const SizedBox(height: AppSpacing.md),
          FieldLabel('What are they giving?', required: !widget.booking),
          const SizedBox(height: AppSpacing.xs),
          _ItemsEditor(
            items: _items,
            controller: _item,
            quick: const [
              'Rice', 'Vegetables', 'Clothes', 'Bedsheets', 'Adult diapers',
              'Medicines', 'Toiletries', 'Groceries'
            ],
            onAdd: _addItem,
            onRemove: (i) => setState(() => _items.remove(i)),
          ),
        ];
      case GuestPurpose.sponsorMeal:
        return [
          const SizedBox(height: AppSpacing.md),
          const FieldLabel('Which meal?', required: true),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<MealSlot>(
            options: [
              for (final m in MealSlot.values)
                ChoiceOption(m,
                    '${m.label} · ${Formatters.timeOfDay(m.hour, m.minute)}'),
            ],
            selected: {?_meal},
            onChanged: (s) => setState(() => _meal = s.first),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Occasion',
            hint: 'e.g. Son’s birthday · In memory of father',
            controller: _occasion,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: AppSpacing.md),
          _AmountRow(
            amount: _amount,
            servings: _servings,
            pay: _pay,
            onPay: (m) => setState(() => _pay = m),
            onChanged: () => setState(() {}),
          ),
        ];
      case GuestPurpose.celebrate:
        return [
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Occasion',
            hint: 'e.g. Daughter’s 10th birthday',
            controller: _occasion,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: AppSpacing.md),
          const FieldLabel('Bringing'),
          const SizedBox(height: AppSpacing.xs),
          _ItemsEditor(
            items: _items,
            controller: _item,
            quick: const ['Cake', 'Sweets', 'Gifts', 'Lunch', 'Programme'],
            onAdd: _addItem,
            onRemove: (i) => setState(() => _items.remove(i)),
          ),
        ];
      case GuestPurpose.donateMoney:
        return [
          const SizedBox(height: AppSpacing.md),
          _AmountRow(
            amount: _amount,
            pay: _pay,
            onPay: (m) => setState(() => _pay = m),
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 6),
          Text('A receipt number is created when they check out.',
              style: Theme.of(context).textTheme.bodySmall),
        ];
      case GuestPurpose.volunteer:
      case GuestPurpose.groupVisit:
        return [
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'What will they do?',
            hint: p == GuestPurpose.volunteer
                ? 'e.g. Cleaning, teaching children, medical camp'
                : 'e.g. Meet elders, cultural programme',
            controller: _activity,
          ),
        ];
      case GuestPurpose.enquiry:
      case GuestPurpose.official:
        return const [];
    }
  }
}

// --------------------------------------------------------- Pass & arrival

/// Big, readable pass number for the gate, with the house rules.
Future<void> showPassDialog(BuildContext context, GuestVisit g) {
  HapticFeedback.mediumImpact();
  return showDialog<void>(
    context: context,
    builder: (c) {
      final text = Theme.of(c).textTheme;
      return AlertDialog(
        backgroundColor: AppColors.ivory,
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('VISITOR PASS', style: text.labelSmall),
            const SizedBox(height: 6),
            Container(
              width: 120,
              height: 120,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                  gradient: AppColors.greenGradient, shape: BoxShape.circle),
              child: Text('${g.passNo}',
                  style: AppTypography.figure(56, color: AppColors.sun)),
            ),
            const SizedBox(height: 14),
            Text(g.who,
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(
                '${g.groupSize > 1 ? '${g.groupSize} people · ' : ''}${g.purpose.label}',
                style: text.bodySmall),
            const SizedBox(height: 12),
            Text(
                'Hand over pass ${g.passNo}. ${g.escort.isEmpty ? 'A staff member' : g.escort} will stay with them and collect the pass on the way out.',
                textAlign: TextAlign.center,
                style: text.bodyMedium),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.forest,
                minimumSize: const Size.fromHeight(48),
                shape: const StadiumBorder()),
            child: const Text('Done'),
          ),
        ],
      );
    },
  );
}

/// A booked guest has arrived: choose the escort, confirm house rules, issue
/// a pass.
Future<void> showArriveSheet(BuildContext context, GuestVisit g) =>
    showAppSheet<void>(
      context,
      title: '${g.who} has arrived',
      subtitle:
          '${g.purpose.label}${g.groupSize > 1 ? ' · ${g.groupSize} people' : ''} · booked for ${Formatters.time(g.expectedAt!)}',
      builder: (_) => _ArriveForm(guest: g),
    );

class _ArriveForm extends StatefulWidget {
  const _ArriveForm({required this.guest});
  final GuestVisit guest;

  @override
  State<_ArriveForm> createState() => _ArriveFormState();
}

class _ArriveFormState extends State<_ArriveForm> {
  String? _escort;
  bool _photos = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.guest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (g.summary != g.purpose.label)
          _InfoLine(icon: g.purpose.icon, text: g.summary),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Escorted by', required: true),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          options: [for (final e in _escorts(context)) ChoiceOption(e, e)],
          selected: {?_escort},
          onChanged: (s) => setState(() => _escort = s.first),
        ),
        const SizedBox(height: AppSpacing.md),
        HouseRules(
          photoConsent: _photos,
          onPhotoConsent: (v) => setState(() => _photos = v),
        ),
        const SizedBox(height: AppSpacing.lg),
        AsyncButton(
          label: 'Check in & give pass',
          icon: Icons.badge_outlined,
          onPressed: _escort == null
              ? null
              : () async {
                  final updated = await AppScope.read(context)
                      .guests
                      .arrive(g.id, escort: _escort!, photoConsent: _photos);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  await showPassDialog(context, updated);
                },
        ),
      ],
    );
  }
}

// --------------------------------------------------------------- Check out

/// Record what was actually given, issue a receipt, and say thank you.
Future<void> showGuestCheckOutSheet(BuildContext context, GuestVisit g) =>
    showAppSheet<void>(
      context,
      title: 'Check out ${g.who}',
      subtitle:
          'Pass ${g.passNo} · in since ${Formatters.time(g.checkIn!)} · ${Formatters.duration(g.duration)}',
      builder: (_) => _CheckOutGuestForm(guest: g),
    );

class _CheckOutGuestForm extends StatefulWidget {
  const _CheckOutGuestForm({required this.guest});
  final GuestVisit guest;

  @override
  State<_CheckOutGuestForm> createState() => _CheckOutGuestFormState();
}

class _CheckOutGuestFormState extends State<_CheckOutGuestForm> {
  late final _items = List<String>.of(widget.guest.items);
  final _item = TextEditingController();
  late final _amount = TextEditingController(
      text: widget.guest.amount > 0 ? '${widget.guest.amount}' : '');
  late final _servings = TextEditingController(
      text: widget.guest.servings > 0 ? '${widget.guest.servings}' : '');
  late PayMode _pay = widget.guest.payMode ?? PayMode.upi;
  final _notes = TextEditingController();
  late bool _thank = widget.guest.phone.length == 10;
  bool _saveProfile = false;
  bool _consent = false;
  late bool _addToMatch = true;

  @override
  void dispose() {
    for (final c in [_item, _amount, _servings, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.guest;
    final p = g.purpose;
    final text = Theme.of(context).textTheme;
    final match = g.donorId == null
        ? AppScope.of(context).guests.donorByPhone(g.phone)
        : null;
    final blocked = g.donorId == null && match == null && _saveProfile && !_consent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Items are listed (editable) below — don't repeat them here.
        if (p != GuestPurpose.donateItems && g.summary != p.label)
          _InfoLine(icon: p.icon, text: g.summary),
        if (p == GuestPurpose.donateItems || p == GuestPurpose.celebrate) ...[
          const SizedBox(height: AppSpacing.md),
          FieldLabel(p == GuestPurpose.donateItems
              ? 'Items received'
              : 'What they brought'),
          const SizedBox(height: AppSpacing.xs),
          _ItemsEditor(
            items: _items,
            controller: _item,
            quick: const [],
            onAdd: ([v]) {
              final t = (v ?? _item.text).trim();
              if (t.isEmpty) return;
              setState(() {
                _items.add(t);
                _item.clear();
              });
            },
            onRemove: (i) => setState(() => _items.remove(i)),
          ),
          if (p == GuestPurpose.donateItems)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Store keeper adds these to the stock register.',
                  style: text.bodySmall),
            ),
        ],
        if (p == GuestPurpose.sponsorMeal ||
            p == GuestPurpose.donateMoney ||
            p == GuestPurpose.celebrate) ...[
          const SizedBox(height: AppSpacing.md),
          _AmountRow(
            amount: _amount,
            servings: p == GuestPurpose.sponsorMeal ? _servings : null,
            pay: _pay,
            onPay: (m) => setState(() => _pay = m),
            onChanged: () => setState(() {}),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Notes',
          hint: 'Optional — e.g. wants to come again in December',
          controller: _notes,
          maxLines: 2,
        ),
        if (g.phone.length == 10) ...[
          const SizedBox(height: AppSpacing.md),
          SwitchRow(
            title: 'Send a thank-you on WhatsApp',
            subtitle: 'Opens WhatsApp with a ready message to ${g.name.isEmpty ? g.who : g.name}.',
            value: _thank,
            onChanged: (v) => setState(() => _thank = v),
          ),
        ],
        if (g.donorId == null) ...[
          const SizedBox(height: AppSpacing.md),
          if (match != null)
            SwitchRow(
              title: 'Add to ${match.who}’s record',
              subtitle: 'This phone number already has a donor profile.',
              value: _addToMatch,
              onChanged: (v) => setState(() => _addToMatch = v),
            )
          else
            SaveDonorToggle(
              value: _saveProfile,
              consent: _consent,
              onChanged: (v) => setState(() => _saveProfile = v),
              onConsent: (v) => setState(() => _consent = v),
            ),
        ],
        if (blocked)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Tick that they agreed, or turn off saving.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        const SizedBox(height: AppSpacing.lg),
        AsyncButton(
          label: 'Check out',
          icon: Icons.logout_rounded,
          onPressed: blocked ? null : () async {
            final amount = int.tryParse(_amount.text) ?? 0;
            if (!await confirmBigAmount(context, amount)) return;
            if (!context.mounted) return;
            final guests = AppScope.read(context).guests;
            final done = await guests.checkOut(
              g.id,
              items: _items,
              amount: amount,
              payMode: amount > 0 ? _pay : null,
              servings: int.tryParse(_servings.text),
              notes: _notes.text.trim(),
            );
            if (match != null && _addToMatch) {
              await guests.linkDonor(done.id, match.id);
            } else if (match == null && g.donorId == null && _saveProfile) {
              final d = await guests.saveDonor(donorFromVisit(done));
              await guests.linkDonor(done.id, d.id);
            }
            if (!context.mounted) return;
            Navigator.pop(context);
            _toast(
                context,
                done.receiptNo.isEmpty
                    ? '${done.who} checked out · pass ${done.passNo} returned'
                    : 'Checked out · receipt ${done.receiptNo}');
            if (_thank) {
              final sent = await sendThankYou(done);
              if (sent) await guests.markThanked(done.id);
            }
          },
        ),
      ],
    );
  }
}

/// Ready-to-send thank-you, specific to what they did.
String thankYouMessage(GuestVisit g) {
  final what = switch (g.purpose) {
    GuestPurpose.sponsorMeal =>
      'sponsoring ${g.meal?.label.toLowerCase() ?? 'a meal'} for our residents${g.occasion.isEmpty ? '' : ' (${g.occasion})'}',
    GuestPurpose.donateItems => g.items.isEmpty
        ? 'your kind donation'
        : 'your gift of ${g.items.join(', ')}',
    GuestPurpose.donateMoney =>
      'your donation of ${Formatters.inr(g.amount)}${g.receiptNo.isEmpty ? '' : ' (receipt ${g.receiptNo})'}',
    GuestPurpose.celebrate =>
      'celebrating ${g.occasion.isEmpty ? 'your special day' : g.occasion} with our residents',
    GuestPurpose.volunteer => 'giving your time and care to our residents',
    GuestPurpose.groupVisit => 'visiting us with your group',
    _ => 'visiting Gandhibhavan',
  };
  final name = g.name.isEmpty ? g.who : g.name;
  final when = g.inPerson ? ' today' : '';
  return 'Dear $name, thank you for $what$when. Your kindness brings comfort '
      'and joy to everyone at Gandhibhavan. 🙏\n'
      '— Gandhibhavan International Trust, Pathanapuram';
}

Future<bool> sendThankYou(GuestVisit g) async {
  if (g.phone.length != 10) return false;
  final uri = Uri.parse(
      'https://wa.me/91${g.phone}?text=${Uri.encodeComponent(thankYouMessage(g))}');
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

Future<void> callGuest(GuestVisit g) async {
  if (g.phone.isEmpty) return;
  try {
    await launchUrl(Uri.parse('tel:${g.phone}'));
  } catch (_) {}
}

// ------------------------------------------------------------ Small parts

/// The three rules every guest hears at the gate.
class HouseRules extends StatelessWidget {
  const HouseRules(
      {super.key, required this.photoConsent, required this.onPhotoConsent});

  final bool photoConsent;
  final ValueChanged<bool> onPhotoConsent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget rule(IconData icon, String t) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 17, color: AppColors.forest),
              const SizedBox(width: 8),
              Expanded(child: Text(t, style: text.bodySmall?.copyWith(fontSize: 13, color: AppColors.charcoal))),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: BoxDecoration(
        color: AppColors.sage.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tell them before they go in',
              style: text.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          rule(Icons.person_pin_circle_outlined,
              'Stay with your escort the whole time.'),
          rule(Icons.no_photography_outlined,
              'No photos or videos of residents. Never of children.'),
          rule(Icons.block_outlined,
              'Children’s dorms and wards are not open to guests.'),
          const Divider(color: AppColors.hairline),
          Row(
            children: [
              Expanded(
                child: Text('In-charge allowed photos (no faces)',
                    style: text.bodySmall?.copyWith(
                        color: AppColors.charcoal,
                        fontWeight: FontWeight.w600)),
              ),
              Switch(
                value: photoConsent,
                onChanged: onPhotoConsent,
                activeTrackColor: AppColors.primary,
                activeThumbColor: AppColors.surface,
                inactiveTrackColor: AppColors.cream,
                inactiveThumbColor: AppColors.muted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PurposeTile extends StatelessWidget {
  const _PurposeTile(
      {required this.purpose, required this.selected, required this.onTap});

  final GuestPurpose purpose;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = purpose;
    return Semantics(
      selected: selected,
      button: true,
      label: p.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.forest : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                  color: selected ? AppColors.forest : AppColors.hairline),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.ivory.withValues(alpha: 0.14)
                        : p.tint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(p.icon,
                      size: 18, color: selected ? AppColors.sun : p.accent),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(p.label,
                      maxLines: 2,
                      style: text.titleSmall?.copyWith(
                          fontSize: 13.5,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? AppColors.ivory
                              : AppColors.charcoal)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper(
      {required this.label, required this.value, required this.onChanged});

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget btn(IconData icon, VoidCallback? onTap, String tip) => IconButton(
          tooltip: tip,
          onPressed: onTap,
          icon: Icon(icon, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.cream,
            foregroundColor: AppColors.forest,
            minimumSize: const Size(44, 44),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        const SizedBox(height: AppSpacing.xs),
        Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              btn(Icons.remove_rounded,
                  value > 1 ? () => onChanged(value - 1) : null, 'Fewer'),
              SizedBox(
                width: 36,
                child: Text('$value',
                    textAlign: TextAlign.center,
                    style: text.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ),
              btn(Icons.add_rounded,
                  value < 500 ? () => onChanged(value + 1) : null, 'More'),
            ],
          ),
        ),
      ],
    );
  }
}

class _ItemsEditor extends StatelessWidget {
  const _ItemsEditor({
    required this.items,
    required this.controller,
    required this.quick,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> items;
  final TextEditingController controller;
  final List<String> quick;
  final void Function([String? value]) onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final remaining = quick.where((q) => !items.contains(q)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (items.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in items)
                InputChip(
                  label: Text(i),
                  onDeleted: () => onRemove(i),
                  backgroundColor: AppColors.sand,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (remaining.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in remaining)
                ActionChip(
                  avatar: const Icon(Icons.add_rounded,
                      size: 16, color: AppColors.forest),
                  label: Text(q),
                  onPressed: () => onAdd(q),
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.hairline),
                  shape: const StadiumBorder(),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => onAdd(),
                decoration: InputDecoration(
                  hintText: 'Item and quantity — e.g. Rice 50 kg',
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide: const BorderSide(color: AppColors.hairline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide:
                        const BorderSide(color: AppColors.primary, width: 1.4),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add item',
              onPressed: () => onAdd(),
              style: IconButton.styleFrom(
                  backgroundColor: AppColors.forest,
                  foregroundColor: AppColors.ivory,
                  minimumSize: const Size(50, 50)),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.amount,
    required this.pay,
    required this.onPay,
    required this.onChanged,
    this.servings,
  });

  final TextEditingController amount;
  final TextEditingController? servings;
  final PayMode pay;
  final ValueChanged<PayMode> onPay;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final hasAmount = (int.tryParse(amount.text) ?? 0) > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Amount',
                hint: 'Optional',
                prefixIcon: Icons.currency_rupee_rounded,
                controller: amount,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                helper: amountInWords(amount.text),
                warn: (int.tryParse(amount.text) ?? 0) >= bigAmount,
                onChanged: (_) => onChanged(),
              ),
            ),
            if (servings != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  label: 'Plates',
                  controller: servings,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                ),
              ),
            ],
          ],
        ),
        if (hasAmount) ...[
          const SizedBox(height: AppSpacing.sm),
          ChoiceWrap<PayMode>(
            options: const [
              ChoiceOption(PayMode.upi, 'UPI', icon: Icons.qr_code_2_rounded),
              ChoiceOption(PayMode.cash, 'Cash', icon: Icons.payments_outlined),
              ChoiceOption(PayMode.cheque, 'Cheque',
                  icon: Icons.receipt_long_outlined),
            ],
            selected: {pay},
            onChanged: (s) => onPay(s.first),
          ),
        ],
      ],
    );
  }
}

class _WhenRow extends StatelessWidget {
  const _WhenRow({
    required this.date,
    required this.time,
    required this.onDate,
    required this.onTime,
    this.mealLabel,
  });

  final DateTime date;
  final TimeOfDay? time;
  final String? mealLabel;
  final ValueChanged<DateTime> onDate;
  final ValueChanged<TimeOfDay> onTime;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget box(IconData icon, String label, String value, VoidCallback? onTap) =>
        Expanded(
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: onTap,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 19, color: AppColors.forest),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: text.bodySmall),
                          Text(value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return Row(
      children: [
        box(Icons.event_outlined, 'Date', Formatters.dayDate(date), () async {
          final d = await pickDate(
            context,
            initial: date,
            first: DateTime.now(),
            last: DateTime.now().add(const Duration(days: 365)),
            title: 'Which day?',
          );
          if (d != null) onDate(d);
        }),
        const SizedBox(width: AppSpacing.sm),
        box(
          Icons.schedule_rounded,
          mealLabel != null ? 'Meal' : 'Time',
          mealLabel ?? time!.format(context),
          mealLabel != null
              ? null
              : () async {
                  final t = await showTimePicker(
                      context: context, initialTime: time!);
                  if (t != null) onTime(t);
                },
        ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.goldDeep),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.charcoal))),
        ],
      ),
    );
  }
}
