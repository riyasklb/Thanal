import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/guests/donor.dart';
import '../../state/app_scope.dart';

const donorTagOptions = [
  'Meal sponsor',
  'Every year',
  'Monthly',
  'Groceries',
  'Cash',
  'Volunteers',
  'Events',
  'Medical',
];

/// Create or edit a donor profile. Returns the saved donor.
Future<Donor?> showDonorForm(BuildContext context, {Donor? existing}) =>
    showAppSheet<Donor>(
      context,
      title: existing == null ? 'New donor profile' : 'Edit profile',
      subtitle: existing == null
          ? 'Only with their permission'
          : existing.who,
      builder: (_) => _DonorForm(existing: existing),
    );

class _DonorForm extends StatefulWidget {
  const _DonorForm({this.existing});
  final Donor? existing;

  @override
  State<_DonorForm> createState() => _DonorFormState();
}

class _DonorFormState extends State<_DonorForm> {
  late final Donor? e = widget.existing;
  late DonorKind _kind = e?.kind ?? DonorKind.person;
  late final _name = TextEditingController(text: e?.name ?? '');
  late final _org = TextEditingController(text: e?.organisation ?? '');
  late final _phone = TextEditingController(text: e?.phone ?? '');
  late final _place = TextEditingController(text: e?.place ?? '');
  late final _email = TextEditingController(text: e?.email ?? '');
  late final _notes = TextEditingController(text: e?.notes ?? '');
  late final _tags = <String>{...?e?.tags};
  late final _remember = <RememberDate>[...?e?.remember];
  late bool _contact = e?.okToContact ?? true;
  late bool _anonymous = e?.anonymous ?? false;
  bool _consent = false;

  // Their story — reasons and words only with their OK.
  late bool _storyOk = e?.storyOk ?? false;
  late final _reasons = <String>{...?e?.storyReasons};
  late final _words = TextEditingController(text: e?.storyWords ?? '');
  late String _heard = e?.heardVia ?? '';
  late final _causes = <String>{...?e?.caresFor};

  bool get _storyChanged =>
      _storyOk != (e?.storyOk ?? false) ||
      _words.text.trim() != (e?.storyWords ?? '') ||
      _heard != (e?.heardVia ?? '') ||
      !_sameSet(_reasons, e?.storyReasons ?? const []) ||
      !_sameSet(_causes, e?.caresFor ?? const []);

  static bool _sameSet(Set<String> a, List<String> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  void dispose() {
    for (final c in [_name, _org, _phone, _place, _email, _notes, _words]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _missing => [
        if (_name.text.trim().length < 2 &&
            _org.text.trim().length < 2)
          'a name',
        if (_phone.text.isNotEmpty && _phone.text.length != 10)
          'a 10-digit phone',
        if (e == null && !_consent) 'their permission',
      ];

  Future<void> _addDate() async {
    final label = TextEditingController();
    DateTime? date;
    final added = await showDialog<RememberDate>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: AppColors.ivory,
          title: const Text('A date to remember'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: 'What is it?',
                hint: 'e.g. Father’s memorial, son’s birthday',
                controller: label,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => set(() {}),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: c,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(1950),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) set(() => date = d);
                },
                icon: const Icon(Icons.event_outlined),
                label: Text(date == null
                    ? 'Choose the day'
                    : '${date!.day} ${Formatters.monthsShort[date!.month - 1]} · every year'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            FilledButton(
              onPressed: label.text.trim().isEmpty || date == null
                  ? null
                  : () => Navigator.pop(
                      c,
                      RememberDate(
                          label: label.text.trim(),
                          month: date!.month,
                          day: date!.day)),
              style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    label.dispose();
    if (added != null) setState(() => _remember.add(added));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final org = _kind == DonorKind.organisation;
    final missing = _missing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceWrap<DonorKind>(
          options: [
            for (final k in DonorKind.values)
              ChoiceOption(k, k.label, icon: k.icon),
          ],
          selected: {_kind},
          onChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: AppSpacing.md),
        if (org) ...[
          AppTextField(
            label: 'Organisation',
            required: true,
            hint: 'e.g. Rotary Club Pathanapuram',
            controller: _org,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppTextField(
          label: org ? 'Contact person' : 'Name',
          required: !org,
          hint: _kind == DonorKind.family ? 'e.g. Ramesh & Sindhu' : null,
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
            Expanded(
              child: AppTextField(
                label: 'Place',
                hint: 'Town',
                controller: _place,
                textCapitalization: TextCapitalization.words,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Email',
          hint: 'Optional — for receipts',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textCapitalization: TextCapitalization.none,
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Tags'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          multi: true,
          options: [for (final t in donorTagOptions) ChoiceOption(t, t)],
          selected: _tags,
          onChanged: (s) => setState(() {
            _tags
              ..clear()
              ..addAll(s);
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            const Expanded(child: FieldLabel('Dates to remember')),
            TextButton.icon(
              onPressed: _addDate,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
            ),
          ],
        ),
        if (_remember.isEmpty)
          Text('Memorials, birthdays or anniversaries they mark with us every year.',
              style: text.bodySmall)
        else
          for (final r in _remember)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(Icons.event_repeat_outlined,
                      size: 18, color: AppColors.goldDeep),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(
                          '${r.label} · ${r.day} ${Formatters.monthsShort[r.month - 1]}',
                          style: text.bodyMedium)),
                  IconButton(
                    tooltip: 'Remove date',
                    onPressed: () => setState(() => _remember.remove(r)),
                    icon: const Icon(Icons.close_rounded,
                        size: 18, color: AppColors.muted),
                  ),
                ],
              ),
            ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Notes',
          hint: 'What they like to give, how they like to be thanked…',
          controller: _notes,
          maxLines: 3,
        ),
        const SizedBox(height: AppSpacing.lg),
        _StoryHeader(text: text),
        const SizedBox(height: AppSpacing.sm),
        const FieldLabel('Where they’d like their gifts to go'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          multi: true,
          options: [for (final c in donorCauses) ChoiceOption(c, c)],
          selected: _causes,
          onChanged: (v) => setState(() {
            _causes
              ..clear()
              ..addAll(v);
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('How they heard of Gandhibhavan'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          multi: true,
          options: [for (final h in donorHeardVia) ChoiceOption(h, h)],
          selected: {if (_heard.isNotEmpty) _heard},
          // One answer: the newest tap wins, tapping it again clears it.
          onChanged: (v) => setState(() {
            final added = v.difference({_heard});
            _heard = added.isNotEmpty ? added.first : '';
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchRow(
          key: const ValueKey('story-ok'),
          title: 'They’re happy to share why they give',
          subtitle: _storyOk
              ? 'Only staff see this. Turn off to delete their reasons.'
              : 'Ask gently. It helps us thank them the way they’d like.',
          value: _storyOk,
          onChanged: (v) => setState(() => _storyOk = v),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: !_storyOk
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const FieldLabel('Why they give'),
                      const SizedBox(height: AppSpacing.xs),
                      ChoiceWrap<String>(
                        multi: true,
                        options: [
                          for (final r in donorReasons) ChoiceOption(r, r)
                        ],
                        selected: _reasons,
                        onChanged: (v) => setState(() {
                          _reasons
                            ..clear()
                            ..addAll(v);
                        }),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const ValueKey('story-words'),
                        label: 'In their words',
                        hint:
                            'e.g. “My mother spent her last years here. Every year on her memorial I give lunch.”',
                        controller: _words,
                        maxLines: 3,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(1000)
                        ],
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchRow(
          title: 'OK to call or WhatsApp',
          subtitle: 'For thank-yous and reminders of their dates.',
          value: _contact,
          onChanged: (v) => setState(() => _contact = v),
        ),
        const SizedBox(height: AppSpacing.xs),
        SwitchRow(
          title: 'Keep their name private',
          subtitle: 'Not shown on donor boards or public lists.',
          value: _anonymous,
          onChanged: (v) => setState(() => _anonymous = v),
        ),
        if (e == null) ...[
          const SizedBox(height: AppSpacing.sm),
          CheckboxListTile(
            value: _consent,
            onChanged: (v) => setState(() => _consent = v ?? false),
            activeColor: AppColors.forest,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('They agreed we can keep their details',
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Still needed: ${missing.join(', ')}',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        AsyncButton(
          label: e == null ? 'Save profile' : 'Save changes',
          icon: Icons.check_rounded,
          onPressed: missing.isNotEmpty
              ? null
              : () async {
                  final donor = Donor(
                    id: e?.id ?? '',
                    since: e?.since ?? DateTime.now(),
                    kind: _kind,
                    name: _name.text.trim(),
                    organisation: org ? _org.text.trim() : '',
                    phone: _phone.text.trim(),
                    place: _place.text.trim(),
                    email: _email.text.trim(),
                    tags: _tags.toList(),
                    remember: List.of(_remember),
                    notes: _notes.text.trim(),
                    okToContact: _contact,
                    anonymous: _anonymous,
                    storyOk: _storyOk,
                    storyReasons: _storyOk ? _reasons.toList() : const [],
                    storyWords: _storyOk ? _words.text.trim() : '',
                    heardVia: _heard,
                    caresFor: _causes.toList(),
                    storyAt: _storyChanged ? DateTime.now() : e?.storyAt,
                  );
                  final saved =
                      await AppScope.read(context).guests.saveDonor(donor);
                  if (context.mounted) Navigator.pop(context, saved);
                },
        ),
      ],
    );
  }
}


class _StoryHeader extends StatelessWidget {
  const _StoryHeader({required this.text});
  final TextTheme text;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const Icon(Icons.auto_stories_outlined,
              size: 20, color: AppColors.goldDeep),
          const SizedBox(width: 8),
          Text('Their giving', style: text.titleMedium),
        ],
      );
}
