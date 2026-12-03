import 'package:flutter/material.dart';

import '../../../core/widgets/toast.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../../core/widgets/when_picker.dart';

// ------------------------------------------------------------- Vitals

Future<void> showRecordVitalsSheet(BuildContext context, Resident r) =>
    showAppSheet<void>(
      context,
      title: 'Record vitals',
      subtitle: '${r.displayName} · ${Formatters.time(DateTime.now())}',
      builder: (_) => _VitalsForm(resident: r),
    );

class _VitalsForm extends StatefulWidget {
  const _VitalsForm({required this.resident});

  final Resident resident;

  @override
  State<_VitalsForm> createState() => _VitalsFormState();
}

class _VitalsFormState extends State<_VitalsForm> {
  final _sys = TextEditingController();
  final _dia = TextEditingController();
  final _sugar = TextEditingController();
  final _pulse = TextEditingController();
  final _spo2 = TextEditingController();
  final _weight = TextEditingController();

  @override
  void dispose() {
    for (final c in [_sys, _dia, _sugar, _pulse, _spo2, _weight]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  bool get _hasAny => [_sys, _sugar, _pulse, _spo2, _weight]
      .any((c) => c.text.trim().isNotEmpty);

  String? _hint(int? v, int low, int high, String unit) {
    if (v == null) return null;
    if (v < low) return 'Low for an adult ($low–$high $unit)';
    if (v > high) return 'High — inform the duty nurse';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.resident.vitals;
    final digits = [FilteringTextInputFormatter.digitsOnly];
    Widget field(String label, TextEditingController c, String hint,
            {String? warning, bool decimal = false}) =>
        AppTextField(
          label: label,
          controller: c,
          hint: hint,
          keyboardType: decimal
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.number,
          inputFormatters: decimal
              ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
              : digits,
          helper: warning,
          warn: warning != null,
          onChanged: (_) => setState(() {}),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (last != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              'Last: BP ${last.bloodPressure}'
              '${last.sugar == null ? '' : ' · Sugar ${last.sugar}'}'
              '${last.spo2 == null ? '' : ' · SpO₂ ${last.spo2}%'}'
              ' — ${Formatters.relativeDay(last.takenAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: field('BP systolic', _sys, '120',
                    warning: _hint(_int(_sys), 90, 150, 'mmHg'))),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: field('Diastolic', _dia, '80')),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: field('Sugar (mg/dL)', _sugar, '110',
                    warning: _hint(_int(_sugar), 70, 180, 'mg/dL'))),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
                child: field('Pulse (bpm)', _pulse, '76',
                    warning: _hint(_int(_pulse), 50, 110, 'bpm'))),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: field('SpO₂ (%)', _spo2, '97',
                    warning: _int(_spo2) != null && _int(_spo2)! < 94
                        ? 'Below 94% — recheck now'
                        : null)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
                child: field('Weight (kg)', _weight,
                    last?.weight?.toString() ?? '60',
                    decimal: true)),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: 'Save vitals',
          icon: Icons.check_rounded,
          onPressed: !_hasAny
              ? null
              : () async {
                  final sys = _int(_sys);
                  final dia = _int(_dia);
                  if ((sys == null) != (dia == null)) {
                    throw Exception('Enter both systolic and diastolic.');
                  }
                  await AppScope.read(context).store.recordVitals(
                        widget.resident.id,
                        Vitals(
                          takenAt: DateTime.now(),
                          systolic: sys,
                          diastolic: dia,
                          sugar: _int(_sugar),
                          pulse: _int(_pulse),
                          spo2: _int(_spo2),
                          weight: double.tryParse(_weight.text.trim()),
                          takenBy: 'Admin',
                        ),
                      );
                  if (context.mounted) {
                    Navigator.pop(context);
                    _toast(context, 'Vitals saved · alerts updated');
                  }
                },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------- Conditions

Future<void> showConditionSheet(BuildContext context, Resident r,
        [MedicalCondition? existing]) =>
    showAppSheet<void>(
      context,
      title: existing == null ? 'Add condition' : 'Edit condition',
      subtitle: r.displayName,
      builder: (_) => _ConditionForm(resident: r, existing: existing),
    );

class _ConditionForm extends StatefulWidget {
  const _ConditionForm({required this.resident, this.existing});

  final Resident resident;
  final MedicalCondition? existing;

  @override
  State<_ConditionForm> createState() => _ConditionFormState();
}

class _ConditionFormState extends State<_ConditionForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late ConditionSeverity _severity =
      widget.existing?.severity ?? ConditionSeverity.mild;
  late DateTime _since = widget.existing?.since ?? DateTime.now();
  late bool _active = widget.existing?.active ?? true;

  static const _suggestions = [
    'Hypertension',
    'Type 2 diabetes',
    'Arthritis',
    'Dementia',
    'Asthma',
    'Heart disease',
    'Epilepsy',
    'Depression',
  ];

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'Condition',
          required: true,
          controller: _name,
          hint: 'e.g. Hypertension',
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        if (widget.existing == null) ...[
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in _suggestions)
                ActionChip(
                  label: Text(s),
                  labelStyle: text.labelMedium,
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.hairline),
                  shape: const StadiumBorder(),
                  onPressed: () => setState(() => _name.text = s),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Severity'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<ConditionSeverity>(
          options: [
            for (final s in ConditionSeverity.values)
              ChoiceOption(s, s.label),
          ],
          selected: {_severity},
          onChanged: (v) => setState(() => _severity = v.first),
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Since'),
        const SizedBox(height: AppSpacing.xs),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await pickDate(
              context,
              initial: _since,
              first: DateTime(1950),
              last: DateTime.now(),
              title: 'Since when?',
            );
            if (picked != null) setState(() => _since = picked);
          },
          icon: const Icon(Icons.event_outlined, size: 18),
          label: Text(Formatters.fullDate(_since)),
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            minimumSize: const Size.fromHeight(50),
            foregroundColor: AppColors.charcoal,
            side: const BorderSide(color: AppColors.hairline),
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md)),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Care notes',
          controller: _notes,
          hint: 'What staff should know',
          maxLines: 3,
        ),
        if (widget.existing != null) ...[
          const SizedBox(height: AppSpacing.md),
          SwitchRow(
            title: 'Still active',
            subtitle: 'Turn off when the condition has resolved.',
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: widget.existing == null ? 'Add condition' : 'Save changes',
          icon: Icons.check_rounded,
          onPressed: _name.text.trim().isEmpty
              ? null
              : () async {
                  final store = AppScope.read(context).store;
                  final c = (widget.existing ??
                          MedicalCondition(
                            id: store.newConditionId(widget.resident.id),
                            name: '',
                            severity: _severity,
                            since: _since,
                          ))
                      .copyWith(
                    name: _name.text.trim(),
                    severity: _severity,
                    since: _since,
                    notes: _notes.text.trim(),
                    active: _active,
                  );
                  await store.saveCondition(widget.resident.id, c);
                  if (context.mounted) {
                    Navigator.pop(context);
                    _toast(context,
                        widget.existing == null ? 'Condition added' : 'Condition updated');
                  }
                },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Notes

Future<void> showAddNoteSheet(BuildContext context, Resident r) =>
    showAppSheet<void>(
      context,
      title: 'Care note',
      subtitle: r.displayName,
      builder: (_) => _NoteForm(resident: r),
    );

class _NoteForm extends StatefulWidget {
  const _NoteForm({required this.resident});

  final Resident resident;

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'What happened?',
          controller: _text,
          hint: 'Mood, meals, activities, concerns…',
          maxLines: 5,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: 'Save note',
          icon: Icons.check_rounded,
          onPressed: _text.text.trim().length < 3
              ? null
              : () async {
                  await AppScope.read(context)
                      .store
                      .addNote(widget.resident.id, _text.text);
                  if (context.mounted) {
                    Navigator.pop(context);
                    _toast(context, 'Note added to timeline');
                  }
                },
        ),
      ],
    );
  }
}

void _toast(BuildContext context, String msg) => showToast(msg);
