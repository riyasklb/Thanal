import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/toast.dart';
import '../../data/dob.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../care/care_sheets.dart' show ResidentStrip;
import '../rooms/room_chooser.dart' show showMoveSheet;
import '../shared/dob_input.dart';
import 'sheets/medicine_sheets.dart' show showHealthDetailsSheet;

const _genders = ['Female', 'Male', 'Other'];
const _languages = [
  'Malayalam',
  'Tamil',
  'Hindi',
  'Bengali',
  'English',
  'Can’t speak',
  'Other',
];

/// Correct a resident's details: name, age, care type, where they're from,
/// case worker and court / CWC case. Every save is written on their
/// journey with who made it.
Future<void> openEditResident(BuildContext context, Resident r) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => EditResidentScreen(resident: r),
    ));

class EditResidentScreen extends StatefulWidget {
  const EditResidentScreen({super.key, required this.resident});
  final Resident resident;

  @override
  State<EditResidentScreen> createState() => _EditResidentScreenState();
}

class _EditResidentScreenState extends State<EditResidentScreen> {
  late final Resident _start = widget.resident;

  late final _name = TextEditingController(text: _start.fullName);
  late final _native = TextEditingController(text: _start.nativePlace);
  late final _caseWorker = TextEditingController(text: _start.caseWorker);
  late final _otherLanguage = TextEditingController(
      text: _languages.contains(_start.language) ? '' : _start.language);

  late String _gender = _start.gender;
  late DobValue _dob =
      DobValue.saved(_start.dateOfBirth, _start.dobApproximate);
  late CareType _care = _start.careType;
  late String _language =
      _languages.contains(_start.language) ? _start.language : 'Other';
  late DateTime _admitted = _start.admittedOn;

  // Court / CWC case.
  late bool _hasCase = _start.legal != null;
  late final _authority =
      TextEditingController(text: _start.legal?.authority ?? '');
  late final _caseNo =
      TextEditingController(text: _start.legal?.caseNumber ?? '');
  late final _caseStatus =
      TextEditingController(text: _start.legal?.status ?? '');
  late final _guardian =
      TextEditingController(text: _start.legal?.guardian ?? '');
  late DateTime? _hearing = _start.legal?.nextHearing;

  @override
  void initState() {
    super.initState();
    for (final c in [
      _name,
      _native,
      _caseWorker,
      _otherLanguage,
      _authority,
      _caseNo,
      _caseStatus,
      _guardian,
    ]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in [
      _name,
      _native,
      _caseWorker,
      _otherLanguage,
      _authority,
      _caseNo,
      _caseStatus,
      _guardian,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ------------------------------------------------------------- Values

  String get _languageValue =>
      _language == 'Other' && _otherLanguage.text.trim().isNotEmpty
          ? _otherLanguage.text.trim()
          : _language;

  int get _age => _dob.ageYears ?? 0;

  /// Changed from what is saved? A guessed age that still works out the
  /// same isn't a change (its date would only shift with today's date).
  bool get _dobChanged {
    if (_dob.approximate != _start.dobApproximate) return true;
    if (!_dob.approximate) {
      return _dob.date == null || !_sameDay(_dob.date!, _start.dateOfBirth);
    }
    final now = DateTime.now();
    return switch (_dob.known) {
      DobKnown.year => _dob.toDate()?.year != _start.dateOfBirth.year,
      _ => _dob.ageYears != DobValue.ageOn(_start.dateOfBirth, now),
    };
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  LegalInfo? get _legal => !_hasCase
      ? null
      : LegalInfo(
          authority: _authority.text.trim(),
          caseNumber: _caseNo.text.trim(),
          status: _caseStatus.text.trim(),
          nextHearing: _hearing ?? DateTime.now(),
          guardian:
              _guardian.text.trim().isEmpty ? null : _guardian.text.trim(),
        );

  bool get _legalChanged {
    final a = _start.legal;
    final b = _legal;
    if (a == null || b == null) return (a == null) != (b == null);
    return a.authority != b.authority ||
        a.caseNumber != b.caseNumber ||
        a.status != b.status ||
        !_sameDay(a.nextHearing, b.nextHearing) ||
        (a.guardian ?? '') != (b.guardian ?? '');
  }

  /// What is different from the saved record, in words.
  List<String> get _changes => [
        if (_name.text.trim() != _start.fullName) 'Name',
        if (_gender != _start.gender) 'Gender',
        if (_dobChanged) 'Date of birth',
        if (_care != _start.careType) 'Care type',
        if (_languageValue != _start.language) 'Language',
        if (_native.text.trim() != _start.nativePlace) 'Native place',
        if (_caseWorker.text.trim() != _start.caseWorker) 'Case worker',
        if (!_sameDay(_admitted, _start.admittedOn)) 'Admitted on',
        if (_legalChanged) 'Case details',
      ];

  /// What stops a save, shown where it applies.
  String? get _nameError =>
      _name.text.trim().isEmpty ? 'Enter the name — or “Unidentified man”.' : null;

  String? get _ageError {
    if (_dob.problem case final p?) return p;
    if (_care == CareType.children && _age >= 18) {
      return 'Children’s care is for under 18. Check the date of birth or the care type.';
    }
    if (_care != CareType.children && _age < 18) {
      return 'Under 18 must be in children’s care, through the CWC.';
    }
    return null;
  }

  String? get _caseError => _hasCase && _hearing == null
      ? 'Choose the next hearing date (a guess is fine).'
      : null;

  // ------------------------------------------------------------- Actions

  Future<void> _pickAdmitted() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _admitted,
      firstDate: DateTime(1980),
      lastDate: now,
      helpText: 'Admitted on',
    );
    if (d == null) return;
    // Keep the time of day it was recorded.
    setState(() => _admitted = DateTime(d.year, d.month, d.day,
        _start.admittedOn.hour, _start.admittedOn.minute));
  }

  Future<void> _pickHearing() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _hearing ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
      helpText: 'Next hearing',
    );
    if (d != null) setState(() => _hearing = d);
  }

  Future<void> _save() async {
    final r = widget.resident;
    final changed = _changes;
    await AppScope.read(context).store.updateDetails(
          r.id,
          fullName: _name.text,
          dateOfBirth: _dobChanged ? _dob.toDate()! : _start.dateOfBirth,
          dobApproximate: _dob.approximate,
          gender: _gender,
          careType: _care,
          nativePlace: _native.text,
          language: _languageValue,
          caseWorker: _caseWorker.text,
          admittedOn: _sameDay(_admitted, _start.admittedOn) ? null : _admitted,
          legalChanged: _legalChanged,
          legalValue: _legal,
        );
    if (!mounted) return;
    Navigator.of(context).pop();
    showToast(
        '${changed.join(', ')} · shown on their journey with your name.',
        title: 'Details saved');
  }

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Leave without saving?'),
        content: Text('Your changes to ${_changes.join(', ').toLowerCase()} will be lost.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep editing')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.attention),
              child: const Text('Discard')),
        ],
      ),
    );
    return ok == true;
  }

  // ------------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final r = app.store.byId(widget.resident.id) ?? widget.resident;
    final manager = app.auth.role.seesOverview;
    final changes = _changes;
    final blocked =
        _nameError != null || _ageError != null || _caseError != null;

    return PopScope(
      canPop: changes.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          backgroundColor: AppColors.ivory,
          title: const Text('Edit details'),
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.ivory,
              border: Border(top: BorderSide(color: AppColors.hairline)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            // A bottom bar may be given the whole screen height: a Column
            // sized to its content keeps the bar (and the button) short.
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        changes.isEmpty
                            ? 'Nothing changed yet'
                            : 'Changed: ${changes.join(', ')}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 220,
                      child: AsyncButton(
                        key: const ValueKey('save-resident-details'),
                        label: changes.length > 1
                            ? 'Save ${changes.length} changes'
                            : 'Save changes',
                        icon: Icons.check_rounded,
                        onPressed: changes.isEmpty || blocked ? null : _save,
                      ),
                    ),
                  ],
                ),
              ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  ResidentStrip(resident: r),
                  const SizedBox(height: AppSpacing.lg),

                  // ---------------------------------------- Who they are
                  _Section(
                    title: 'Who they are',
                    children: [
                      AppTextField(
                        key: const ValueKey('edit-name'),
                        label: 'Full name',
                        required: true,
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        error: _nameError,
                        helper: r.isMinor
                            ? 'Lists show children by first name and initial only.'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const FieldLabel('Gender', required: true),
                      const SizedBox(height: AppSpacing.xs),
                      ChoiceWrap<String>(
                        options: [
                          for (final g in {..._genders, _start.gender})
                            ChoiceOption(g, g)
                        ],
                        selected: {_gender},
                        onChanged: (s) => setState(() => _gender = s.first),
                      ),
                      if (_gender != _start.gender && r.roomId != null)
                        _Note(
                            'If ${r.firstName}’s room is only for '
                            '${_start.gender == 'Female' ? 'women' : 'men'}, '
                            'move them to another room first.',
                            warn: true),
                      const SizedBox(height: AppSpacing.md),
                      const FieldLabel('Date of birth', required: true),
                      const SizedBox(height: AppSpacing.xs),
                      DobInput(
                        value: _dob,
                        error: _dob.problem == null ? null : _ageError,
                        onChanged: (v) => setState(() => _dob = v),
                      ),
                      if (_dob.problem == null && _ageError != null)
                        _Note(_ageError!, warn: true),
                    ],
                  ),

                  // ---------------------------------------------- Care
                  _Section(
                    title: 'Care',
                    children: [
                      const FieldLabel('Care type', required: true),
                      const SizedBox(height: AppSpacing.xs),
                      ChoiceWrap<CareType>(
                        options: [
                          for (final c in CareType.values)
                            ChoiceOption(c, c.singular, icon: c.icon)
                        ],
                        selected: {_care},
                        onChanged: (s) => setState(() => _care = s.first),
                      ),
                      if (_care != _start.careType &&
                          (_care == CareType.children ||
                              _start.careType == CareType.children))
                        const _Note(
                            'The papers checklist doesn’t change by itself — '
                            'add or remove papers like the CWC order in Documents & media.'),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Case worker',
                        hint: 'Who follows up on them',
                        controller: _caseWorker,
                        textCapitalization: TextCapitalization.words,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const FieldLabel('Admitted on'),
                      const SizedBox(height: AppSpacing.xs),
                      _TapField(
                        icon: Icons.event_outlined,
                        value: Formatters.fullDate(_admitted),
                        onTap: manager ? _pickAdmitted : null,
                        locked: !manager,
                      ),
                      if (!manager)
                        const _Note('Only a manager can change the admission date.'),
                    ],
                  ),

                  // --------------------------------------- Where from
                  _Section(
                    title: 'Where they are from',
                    children: [
                      const FieldLabel('Language they speak'),
                      const SizedBox(height: AppSpacing.xs),
                      ChoiceWrap<String>(
                        options: [
                          for (final l in _languages) ChoiceOption(l, l)
                        ],
                        selected: {_language},
                        onChanged: (s) => setState(() => _language = s.first),
                      ),
                      if (_language == 'Other') ...[
                        const SizedBox(height: AppSpacing.sm),
                        AppTextField(
                          label: 'Which language?',
                          controller: _otherLanguage,
                          textCapitalization: TextCapitalization.words,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Native place',
                        hint: 'Village, district or state — if known',
                        controller: _native,
                        textCapitalization: TextCapitalization.words,
                      ),
                    ],
                  ),

                  // ------------------------------------- Court / CWC
                  _Section(
                    title: 'Court or CWC case',
                    children: [
                      SwitchRow(
                        title: 'There is a case',
                        subtitle: 'CWC, court, or Protection Officer order',
                        value: _hasCase,
                        onChanged: (v) => setState(() => _hasCase = v),
                      ),
                      if (_hasCase) ...[
                        const SizedBox(height: AppSpacing.sm),
                        AppTextField(
                          label: 'Authority',
                          hint: 'e.g. CWC Kollam, Family Court Punalur',
                          controller: _authority,
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: AppTextField(
                                label: 'Case no.',
                                controller: _caseNo,
                                textCapitalization: TextCapitalization.characters,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                label: 'Status',
                                hint: 'e.g. Interim custody',
                                controller: _caseStatus,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const FieldLabel('Next hearing', required: true),
                        const SizedBox(height: AppSpacing.xs),
                        _TapField(
                          icon: Icons.gavel_rounded,
                          value: _hearing == null
                              ? 'Choose a date'
                              : Formatters.fullDate(_hearing!),
                          onTap: _pickHearing,
                        ),
                        if (_caseError case final e?) _Note(e, warn: true),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'Guardian (if one is appointed)',
                          controller: _guardian,
                          textCapitalization: TextCapitalization.words,
                        ),
                      ],
                    ],
                  ),

                  // ----------------------------------------- Elsewhere
                  _Section(
                    title: 'Changed in other places',
                    children: [
                      const _Elsewhere(
                        icon: Icons.photo_camera_outlined,
                        title: 'Photo',
                        hint: 'Tap their photo on the profile, then ✏️',
                      ),
                      if (!r.hasLeft)
                        _Elsewhere(
                          icon: Icons.bed_outlined,
                          title: 'Room and bed',
                          hint: r.roomId == null ? 'No bed yet' : r.room,
                          action: r.roomId == null ? 'Give a bed' : 'Move',
                          onTap: () => showMoveSheet(context, r),
                        ),
                      _Elsewhere(
                        icon: Icons.monitor_heart_outlined,
                        title: 'Allergies, food, mobility, blood group',
                        hint: [
                          r.allergies.isEmpty
                              ? 'No known allergies'
                              : 'Allergic to ${r.allergies.join(', ')}',
                          r.mobility.label,
                        ].join(' · '),
                        action: 'Edit',
                        onTap: () => showHealthDetailsSheet(context, r),
                      ),
                      const _Elsewhere(
                        icon: Icons.folder_copy_outlined,
                        title: 'Papers and photos',
                        hint: 'Documents & media, on the Overview tab',
                        last: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTypography.serif(20)),
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }
}

/// A form-field-looking box you tap (for dates).
class _TapField extends StatelessWidget {
  const _TapField({
    required this.icon,
    required this.value,
    required this.onTap,
    this.locked = false,
  });
  final IconData icon;
  final String value;
  final VoidCallback? onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: locked ? AppColors.cream : AppColors.ivory,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                child: Text(value,
                    style: text.bodyLarge?.copyWith(
                        color: locked
                            ? AppColors.textSecondary
                            : AppColors.charcoal)),
              ),
              Icon(
                  locked
                      ? Icons.lock_outline_rounded
                      : Icons.edit_calendar_outlined,
                  size: 18,
                  color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.warn = false});
  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(warn ? Icons.error_outline_rounded : Icons.info_outline_rounded,
                size: 16,
                color: warn ? AppColors.attention : AppColors.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(text,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      color:
                          warn ? AppColors.attention : AppColors.textSecondary)),
            ),
          ],
        ),
      );
}

class _Elsewhere extends StatelessWidget {
  const _Elsewhere({
    required this.icon,
    required this.title,
    required this.hint,
    this.action,
    this.onTap,
    this.last = false,
  });
  final IconData icon;
  final String title;
  final String hint;
  final String? action;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.forest),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: text.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal)),
                Text(hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(fontSize: 12.5)),
              ],
            ),
          ),
          if (action != null && onTap != null)
            TextButton(onPressed: onTap, child: Text(action!)),
        ],
      ),
    );
  }
}
