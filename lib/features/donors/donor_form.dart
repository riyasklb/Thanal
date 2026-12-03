import 'package:flutter/material.dart';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/guests/donor.dart';
import '../../state/app_scope.dart';
import 'donor_parts.dart';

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
/// [draft] fills a new profile from what is already known (a gate visit).
Future<Donor?> showDonorForm(BuildContext context, {Donor? existing, Donor? draft}) =>
    showAppSheet<Donor>(
      context,
      title: existing == null ? 'New visitor profile' : 'Edit profile',
      subtitle: existing == null
          ? 'Only with their permission'
          : existing.who,
      builder: (_) => _DonorForm(existing: existing, draft: draft),
    );

class _DonorForm extends StatefulWidget {
  const _DonorForm({this.existing, this.draft});
  final Donor? existing;
  final Donor? draft;

  @override
  State<_DonorForm> createState() => _DonorFormState();
}

class _DonorFormState extends State<_DonorForm> {
  late final Donor? e = widget.existing;

  /// Where the fields start from: the profile, or a draft for a new one.
  late final Donor? _seed = widget.existing ?? widget.draft;
  late DonorKind _kind = _seed?.kind ?? DonorKind.person;
  late final _name = TextEditingController(text: _seed?.name ?? '');
  late final _org = TextEditingController(text: _seed?.organisation ?? '');
  late final _phone = TextEditingController(text: _seed?.phone ?? '');
  late final _place = TextEditingController(text: _seed?.place ?? '');
  late final _email = TextEditingController(text: _seed?.email ?? '');
  late final _notes = TextEditingController(text: _seed?.notes ?? '');
  late final _tags = <String>{...?_seed?.tags};
  late final _remember = <RememberDate>[...?_seed?.remember];
  late bool _contact = _seed?.okToContact ?? true;
  late bool _anonymous = _seed?.anonymous ?? false;
  bool _consent = false;

  // About them
  XFile? _photo;
  bool _removePhoto = false;
  late VisitorGender _gender = _seed?.gender ?? VisitorGender.none;
  late YearlyDay? _birthday = _seed?.birthday;
  late YearlyDay? _anniversary = _seed?.anniversary;
  late final _whatsapp = TextEditingController(text: _seed?.whatsapp ?? '');
  late final _altPhone = TextEditingController(text: _seed?.altPhone ?? '');
  late final _address = TextEditingController(text: _seed?.address ?? '');
  late final _occupation = TextEditingController(text: _seed?.occupation ?? '');
  late final _languages = <String>{...?_seed?.languages};
  late ContactWay _prefer = _seed?.preferredContact ?? ContactWay.none;
  late final _skills = <String>{...?_seed?.skills};
  late final _family = <FamilyMember>[...?_seed?.family];

  // Their story — reasons and words only with their OK.
  late bool _storyOk = _seed?.storyOk ?? false;
  late final _reasons = <String>{...?_seed?.storyReasons};
  late final _words = TextEditingController(text: _seed?.storyWords ?? '');
  late String _heard = _seed?.heardVia ?? '';
  late final _causes = <String>{...?_seed?.caresFor};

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
    for (final c in [
      _name, _org, _phone, _place, _email, _notes, _words,
      _whatsapp, _altPhone, _address, _occupation,
    ]) {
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
        if (_whatsapp.text.isNotEmpty && _whatsapp.text.length != 10)
          'a 10-digit WhatsApp number',
        if (_altPhone.text.isNotEmpty && _altPhone.text.length != 10)
          'a 10-digit other phone',
        if (e == null && !_consent) 'their permission',
      ];

  Future<void> _addDate() async {
    final label = TextEditingController();
    YearlyDay? date;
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
                  final d = await pickYearlyDay(c, title: 'Which day, every year?', initial: date, askYear: false);
                  if (d != null) set(() => date = d);
                },
                icon: const Icon(Icons.event_outlined),
                label: Text(date == null ? 'Choose the day' : '${date!.label(withYear: false)} · every year'),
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

  Future<void> _choosePhoto() async {
    final hasPhoto = !_removePhoto && (_photo != null || e?.photoPath != null);
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.ivory,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: AppColors.forest),
              title: const Text('Take a photo'),
              subtitle: const Text('Ask first — only with their OK'),
              onTap: () => Navigator.pop(s, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.forest),
              title: const Text('Choose from photos'),
              onTap: () => Navigator.pop(s, 'gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.attention),
                title: const Text('Remove photo', style: TextStyle(color: AppColors.attention)),
                onTap: () => Navigator.pop(s, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (pick == null || !mounted) return;
    if (pick == 'remove') {
      setState(() {
        _photo = null;
        _removePhoto = true;
      });
      return;
    }
    try {
      final f = await ImagePicker().pickImage(
        source: pick == 'camera' ? ImageSource.camera : ImageSource.gallery,
        preferredCameraDevice: CameraDevice.rear,
        imageQuality: 85,
        maxWidth: 900,
      );
      if (f != null && mounted) {
        setState(() {
          _photo = f;
          _removePhoto = false;
        });
      }
    } catch (_) {
      // Camera or photos not available: nothing changes.
    }
  }

  Future<void> _editFamily([FamilyMember? old]) async {
    final name = TextEditingController(text: old?.name ?? '');
    var relation = old?.relation ?? '';
    YearlyDay? birthday = old?.birthday;
    final saved = await showDialog<FamilyMember>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: AppColors.ivory,
          title: Text(old == null ? 'Add family member' : 'Family member'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  label: 'Name',
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => set(() {}),
                ),
                const SizedBox(height: 12),
                const FieldLabel('Relation'),
                const SizedBox(height: 6),
                ChoiceWrap<String>(
                  options: [for (final r in familyRelations) ChoiceOption(r, r)],
                  selected: {if (relation.isNotEmpty) relation},
                  onChanged: (v) => set(() => relation = v.isEmpty ? '' : v.first),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await pickYearlyDay(c, title: 'Their birthday', initial: birthday);
                    if (d != null) set(() => birthday = d);
                  },
                  icon: const Icon(Icons.cake_outlined),
                  label: Text(birthday == null ? 'Add birthday (optional)' : 'Birthday · ${birthday!.label()}'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            FilledButton(
              onPressed: name.text.trim().length < 2
                  ? null
                  : () => Navigator.pop(
                      c, FamilyMember(name: name.text.trim(), relation: relation, birthday: birthday)),
              style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (saved == null) return;
    setState(() {
      final i = old == null ? -1 : _family.indexOf(old);
      if (i >= 0) {
        _family[i] = saved;
      } else {
        _family.add(saved);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final org = _kind == DonorKind.organisation;
    final missing = _missing;
    final existingUrl = _removePhoto ? null : e?.photoUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ------------------------------------------------------- Photo
        Center(
          child: GestureDetector(
            key: const ValueKey('visitor-photo'),
            onTap: _choosePhoto,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.cream,
                    border: Border.all(color: AppColors.gold, width: 2),
                    image: _photo != null
                        ? DecorationImage(image: FileImage(File(_photo!.path)), fit: BoxFit.cover)
                        : existingUrl != null
                            ? DecorationImage(image: NetworkImage(existingUrl), fit: BoxFit.cover)
                            : null,
                  ),
                  child: _photo == null && existingUrl == null
                      ? const Icon(Icons.person_rounded, size: 52, color: AppColors.muted)
                      : null,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.forest,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.ivory, width: 3),
                    ),
                    child: const Icon(Icons.photo_camera_rounded, size: 18, color: AppColors.ivory),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
              _photo == null && existingUrl == null ? 'Add a photo — helps the gate recognise them' : 'Tap to change',
              style: text.bodySmall),
        ),
        const SizedBox(height: AppSpacing.md),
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'WhatsApp',
                hint: 'If different',
                controller: _whatsapp,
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
                label: 'Other phone',
                hint: 'Home / office',
                controller: _altPhone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Address',
          hint: 'House, street, town, PIN — for receipts and letters',
          controller: _address,
          maxLines: 2,
          inputFormatters: [LengthLimitingTextInputFormatter(300)],
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Best way to reach them'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<ContactWay>(
          options: [
            for (final c in ContactWay.values.skip(1)) ChoiceOption(c, c.label, icon: c.icon),
          ],
          selected: {if (_prefer != ContactWay.none) _prefer},
          onChanged: (v) => setState(() => _prefer = v.isEmpty ? ContactWay.none : v.first),
        ),

        // ------------------------------------------------------- About
        const _Section(icon: Icons.person_outline_rounded, title: 'About them'),
        if (!org) ...[
          const FieldLabel('Gender'),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<VisitorGender>(
            options: [
              for (final g in VisitorGender.values.skip(1)) ChoiceOption(g, g.label),
            ],
            selected: {if (_gender != VisitorGender.none) _gender},
            onChanged: (v) => setState(() => _gender = v.isEmpty ? VisitorGender.none : v.first),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          children: [
            Expanded(
              child: _DateButton(
                key: const ValueKey('visitor-birthday'),
                icon: Icons.cake_outlined,
                label: org ? 'Founding day' : 'Birthday',
                value: _birthday,
                onPick: () async {
                  final d = await pickYearlyDay(context,
                      title: org ? 'Founding day' : 'Their birthday', initial: _birthday);
                  if (d != null) setState(() => _birthday = d);
                },
                onClear: () => setState(() => _birthday = null),
              ),
            ),
            if (!org) ...[
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _DateButton(
                  icon: Icons.favorite_border_rounded,
                  label: 'Wedding day',
                  value: _anniversary,
                  onPick: () async {
                    final d = await pickYearlyDay(context, title: 'Wedding anniversary', initial: _anniversary);
                    if (d != null) setState(() => _anniversary = d);
                  },
                  onClear: () => setState(() => _anniversary = null),
                ),
              ),
            ],
          ],
        ),
        if (!org) ...[
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Occupation',
            hint: 'e.g. Retired teacher, doctor, business',
            controller: _occupation,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(80)],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Languages they speak'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          multi: true,
          options: [for (final l in visitorLanguages) ChoiceOption(l, l)],
          selected: _languages,
          onChanged: (v) => setState(() {
            _languages
              ..clear()
              ..addAll(v);
          }),
        ),

        // ------------------------------------------------------ Family
        if (!org) ...[
          _Section(
            icon: Icons.family_restroom_outlined,
            title: 'Family',
            action: TextButton.icon(
              onPressed: _editFamily,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
            ),
          ),
          if (_family.isEmpty)
            Text('Spouse, children, parents — and their birthdays, so we can wish them too.',
                style: text.bodySmall)
          else
            for (final f in _family)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: CircleAvatar(
                  backgroundColor: AppColors.blush,
                  child: Text(f.name.characters.first.toUpperCase(),
                      style: const TextStyle(color: AppColors.attention, fontWeight: FontWeight.w700)),
                ),
                title: Text(f.relation.isEmpty ? f.name : '${f.name} · ${f.relation}'),
                subtitle: f.birthday == null ? null : Text('Birthday ${f.birthday!.label()}'),
                trailing: IconButton(
                  tooltip: 'Remove',
                  onPressed: () => setState(() => _family.remove(f)),
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                ),
                onTap: () => _editFamily(f),
              ),
        ],

        // ------------------------------------------------- Volunteering
        const _Section(icon: Icons.diversity_3_outlined, title: 'Can help with'),
        Text('For volunteers — what they’re happy to do with residents.', style: text.bodySmall),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<String>(
          multi: true,
          options: [for (final k in visitorSkills) ChoiceOption(k, k)],
          selected: _skills,
          onChanged: (v) => setState(() {
            _skills
              ..clear()
              ..addAll(v);
          }),
        ),

        const _Section(icon: Icons.sell_outlined, title: 'Tags & dates'),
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
                    photoPath: e?.photoPath,
                    photoUrl: e?.photoUrl,
                    gender: org ? VisitorGender.none : _gender,
                    birthday: _birthday,
                    anniversary: org ? null : _anniversary,
                    whatsapp: _whatsapp.text.trim(),
                    altPhone: _altPhone.text.trim(),
                    address: _address.text.trim(),
                    occupation: org ? '' : _occupation.text.trim(),
                    languages: _languages.toList(),
                    preferredContact: _prefer,
                    skills: _skills.toList(),
                    family: org ? const [] : List.of(_family),
                  );
                  final saved = await AppScope.read(context).guests.saveDonor(
                      donor,
                      photo: _photo,
                      removePhoto: _removePhoto);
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

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, this.action});
  final IconData icon;
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.goldDeep),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            ?action,
          ],
        ),
      );
}

/// A birthday / wedding-day field: tap to choose, × to clear.
class _DateButton extends StatelessWidget {
  const _DateButton({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onPick,
    required this.onClear,
  });
  final IconData icon;
  final String label;
  final YearlyDay? value;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = value;
    final age = v?.turning(DateTime.now());
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onPick,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.goldDeep),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.bodySmall),
                    Text(v == null ? 'Add' : v.label(),
                        style: text.titleSmall?.copyWith(
                            color: v == null ? AppColors.primary : AppColors.charcoal)),
                    if (v != null)
                      Text('${whenLabel(v.daysFrom(DateTime.now()))}${age != null && age > 0 ? ' · $age' : ''}',
                          style: text.bodySmall?.copyWith(fontSize: 11.5)),
                  ],
                ),
              ),
              if (v != null)
                IconButton(
                  tooltip: 'Clear',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Day and month (and the year, if known) — for birthdays and other
/// yearly dates. Typing the year is optional: many people don't share it.
Future<YearlyDay?> pickYearlyDay(BuildContext context,
    {required String title, YearlyDay? initial, bool askYear = true}) {
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December',
  ];
  var day = initial?.day ?? 1;
  var month = initial?.month ?? DateTime.now().month;
  final year = TextEditingController(text: initial?.year?.toString() ?? '');
  int daysIn(int m) => const [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1];

  return showDialog<YearlyDay>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final y = int.tryParse(year.text);
      final now = DateTime.now().year;
      final yearBad = year.text.isNotEmpty && (y == null || y < 1900 || y > now);
      if (day > daysIn(month)) day = daysIn(month);
      return AlertDialog(
        backgroundColor: AppColors.ivory,
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 86,
                  child: DropdownButtonFormField<int>(
                    initialValue: day,
                    decoration: const InputDecoration(labelText: 'Day'),
                    items: [
                      for (var d = 1; d <= daysIn(month); d++)
                        DropdownMenuItem(value: d, child: Text('$d')),
                    ],
                    onChanged: (v) => set(() => day = v ?? day),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: month,
                    decoration: const InputDecoration(labelText: 'Month'),
                    items: [
                      for (var m = 1; m <= 12; m++)
                        DropdownMenuItem(value: m, child: Text(months[m - 1])),
                    ],
                    onChanged: (v) => set(() => month = v ?? month),
                  ),
                ),
              ],
            ),
            if (askYear) ...[
              const SizedBox(height: 12),
              TextField(
                controller: year,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                onChanged: (_) => set(() {}),
                decoration: InputDecoration(
                  labelText: 'Year (if they’re happy to say)',
                  hintText: 'e.g. 1962',
                  errorText: yearBad ? 'Between 1900 and $now' : null,
                  helperText: y != null && !yearBad
                      ? (title.toLowerCase().contains('wedding')
                          ? '${now - y} years married'
                          : 'Age ${now - y} this year')
                      : null,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: yearBad
                ? null
                : () => Navigator.pop(c, YearlyDay(day: day, month: month, year: askYear ? y : null)),
            style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
            child: const Text('Done'),
          ),
        ],
      );
    }),
  ).whenComplete(year.dispose);
}
