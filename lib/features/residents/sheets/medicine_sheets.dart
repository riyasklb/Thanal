import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/media/attachments.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/care/care_models.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../care/care_sheets.dart';
import '../../../core/widgets/when_picker.dart';

/// Medicines most often given in the home — quick picks while typing.
const _common = [
  'Paracetamol', 'Amlodipine', 'Metformin', 'Atorvastatin', 'Aspirin',
  'Pantoprazole', 'Calcium', 'Vitamin D3', 'Vitamin B12', 'Iron',
  'Thyroxine', 'Telmisartan', 'Losartan', 'Glimepiride', 'Insulin',
  'Donepezil', 'Lactulose', 'Multivitamin', 'Cetirizine', 'Salbutamol',
];

/// Round times nurses already work to.
const _presetTimes = [
  ('Morning', TimeOfDay(hour: 8, minute: 0)),
  ('Afternoon', TimeOfDay(hour: 13, minute: 0)),
  ('Evening', TimeOfDay(hour: 18, minute: 0)),
  ('Night', TimeOfDay(hour: 20, minute: 0)),
  ('Bedtime', TimeOfDay(hour: 22, minute: 0)),
];

const _instructions = [
  'After food', 'Before food', 'With food', 'Empty stomach', 'At bedtime',
];

const _courses = [
  ('Ongoing', null),
  ('3 days', 3),
  ('5 days', 5),
  ('7 days', 7),
  ('10 days', 10),
  ('2 weeks', 14),
  ('1 month', 30),
];

/// Common drug families, so an allergy to the family also warns for its
/// members (e.g. Penicillin → Amoxicillin). Not a full drug database — the
/// doctor's word is final.
const _families = <String, List<String>>{
  'penicillin': [
    'amoxicillin', 'amoxycillin', 'ampicillin', 'augmentin', 'cloxacillin',
    'piperacillin', 'flucloxacillin', 'clavulan', 'mox',
  ],
  'sulfa': [
    'sulfamethoxazole', 'cotrimoxazole', 'co-trimoxazole', 'septran',
    'bactrim', 'sulfasalazine',
  ],
  'aspirin': ['ecosprin', 'disprin', 'acetylsalicylic'],
  'nsaid': [
    'ibuprofen', 'brufen', 'diclofenac', 'voveran', 'naproxen',
    'aceclofenac', 'ketorolac', 'aspirin', 'ecosprin',
  ],
  'ibuprofen': ['brufen', 'combiflam'],
  'cephalosporin': ['cefixime', 'ceftriaxone', 'cefuroxime', 'cephalexin', 'cefpodoxime'],
  'iodine': ['povidone', 'betadine'],
};

bool _matchesAllergy(String med, String allergy) {
  if (allergy.length < 3) return false;
  if (med.contains(allergy) || allergy.contains(med)) return true;
  for (final MapEntry(key: family, value: members) in _families.entries) {
    if (allergy.contains(family) && members.any(med.contains)) return true;
  }
  return false;
}

int _mins(TimeOfDay t) => t.hour * 60 + t.minute;
String _clock(TimeOfDay t) => Formatters.timeOfDay(t.hour, t.minute);
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Which round a time falls in — the same split the round screen uses.
String _roundOf(TimeOfDay t) => t.hour >= 5 && t.hour < 11
    ? 'Morning round'
    : t.hour >= 11 && t.hour < 17
        ? 'Afternoon round'
        : t.hour >= 17
            ? 'Evening round'
            : 'Night (no round)';

// ============================================================ add / change

Future<void> showMedicineSheet(BuildContext context, Resident r,
        {MedicinePlan? existing}) =>
    showAppSheet<void>(
      context,
      title: existing == null ? 'Add a medicine' : existing.label,
      subtitle: existing == null
          ? 'It will show in the rounds at the times you choose.'
          : 'Change the dose, times or course. Changes are noted on the Journey.',
      builder: (_) => _MedicineForm(resident: r, existing: existing),
    );

class _MedicineForm extends StatefulWidget {
  const _MedicineForm({required this.resident, this.existing});
  final Resident resident;
  final MedicinePlan? existing;

  @override
  State<_MedicineForm> createState() => _MedicineFormState();
}

class _MedicineFormState extends State<_MedicineForm> {
  late final MedicinePlan? e = widget.existing;
  late final _name = TextEditingController(text: e?.name ?? '');
  late final _dose = TextEditingController(text: e?.dose ?? '');
  late final _purpose = TextEditingController(text: e?.purpose ?? '');
  late final _doctor = TextEditingController(text: e?.prescribedBy ?? '');
  final _stock = TextEditingController();
  late MedicineForm _form = e?.form ?? MedicineForm.tablet;
  late bool _asNeeded = e?.asNeeded ?? false;
  late List<TimeOfDay> _times = [...?e?.times];
  late String _instruction = e?.instructions ?? '';
  late DateTime _start = e?.startOn ?? _day(DateTime.now());
  late int? _courseDays = e?.endOn == null
      ? null
      : _day(e!.endOn!).difference(_day(e!.startOn)).inDays + 1;
  Attachment? _prescription;
  bool _allergyChecked = false;

  @override
  void dispose() {
    for (final c in [_name, _dose, _purpose, _doctor, _stock]) {
      c.dispose();
    }
    super.dispose();
  }

  Resident get r => widget.resident;

  void _toggleTime(TimeOfDay t) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_times.any((x) => _mins(x) == _mins(t))) {
        _times.removeWhere((x) => _mins(x) == _mins(t));
      } else {
        _times = [..._times, t]..sort((a, b) => _mins(a).compareTo(_mins(b)));
      }
    });
  }

  Future<void> _otherTime() async {
    final t = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 12, minute: 0));
    if (t != null && !_times.any((x) => _mins(x) == _mins(t))) _toggleTime(t);
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final d = await pickDate(
      context,
      initial: _start,
      first: now.subtract(const Duration(days: 365)),
      last: now.add(const Duration(days: 90)),
      title: 'Course starts',
    );
    if (d != null) setState(() => _start = _day(d));
  }

  Future<void> _pickEnd() async {
    final d = await pickDate(
      context,
      initial: _start.add(Duration(days: (_courseDays ?? 7) - 1)),
      first: _start,
      last: _start.add(const Duration(days: 365)),
      title: 'Last day of the course',
    );
    if (d != null) {
      setState(() => _courseDays = _day(d).difference(_start).inDays + 1);
    }
  }

  Future<void> _attach() async {
    final files = await pickAttachments(context,
        category: 'Prescription',
        sources: const {AttachSource.camera, AttachSource.gallery, AttachSource.file},
        title: 'Prescription');
    if (files.isNotEmpty) setState(() => _prescription = files.first);
  }

  /// Allergies that match the medicine — by name either way round, or
  /// because the medicine belongs to the allergy's drug family.
  List<String> get _allergyHits {
    final n = _name.text.trim().toLowerCase();
    if (n.length < 3) return const [];
    return [
      for (final a in r.allergies)
        if (_matchesAllergy(n, a.trim().toLowerCase())) a.trim()
    ];
  }

  /// The same medicine already on the chart (not this one).
  MedicinePlan? get _duplicate {
    final n = _name.text.trim().toLowerCase();
    if (n.isEmpty) return null;
    for (final m in r.currentMedicines) {
      if (m.id != e?.id && m.name.toLowerCase() == n) return m;
    }
    return null;
  }

  List<String> get _missing => [
        if (_name.text.trim().isEmpty) 'medicine name',
        if (!_asNeeded && _times.isEmpty) 'at least one time',
        if (_allergyHits.isNotEmpty && !_allergyChecked) 'allergy check',
      ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final q = _name.text.trim().toLowerCase();

    // Names already used in the home come first, then the common list.
    final used = <String>{
      for (final x in app.residents)
        for (final m in x.medicines) m.name,
    };
    final mine = {
      for (final m in r.currentMedicines)
        if (m.id != e?.id) m.name.toLowerCase()
    };
    final names = [
      ...used,
      for (final c in _common)
        if (!used.any((u) => u.toLowerCase() == c.toLowerCase())) c,
    ]
        .where((n) => !mine.contains(n.toLowerCase()))
        .where((n) => q.isEmpty
            ? true
            : n.toLowerCase().contains(q) && n.toLowerCase() != q)
        .take(8)
        .toList();
    final doctors = <String>{
      for (final x in app.residents)
        for (final m in x.medicines)
          if (m.prescribedBy.isNotEmpty) m.prescribedBy,
    }.take(4).toList();
    final purposes = <String>{
      for (final c in r.activeConditions) c.name,
      'BP', 'Sugar', 'Pain', 'Vitamins',
    }.take(6).toList();
    final hits = _allergyHits;
    final dup = _duplicate;
    final rounds = {for (final t in _times) _roundOf(t)};
    final end = _courseDays == null
        ? null
        : _start.add(Duration(days: _courseDays! - 1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResidentStrip(resident: r),
        if (r.allergies.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          _Banner(
            icon: Icons.warning_amber_rounded,
            color: AppColors.attention,
            background: AppColors.attentionSoft,
            text: 'Allergic to ${r.allergies.join(', ')}',
          ),
        ],
        const SizedBox(height: AppSpacing.md),

        // ---- what
        AppTextField(
          key: const ValueKey('med-name'),
          label: 'Medicine',
          hint: 'Name as on the strip, e.g. Metformin',
          controller: _name,
          required: true,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() => _allergyChecked = false),
        ),
        if (names.isNotEmpty) ...[
          const SizedBox(height: 6),
          QuickPicks(
            options: names,
            onPick: (v) => setState(() {
              _name.text = v;
              _allergyChecked = false;
            }),
          ),
        ],
        if (hits.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
            decoration: BoxDecoration(
              color: AppColors.attentionSoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.attention),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    '${r.firstName} is allergic to ${hits.join(', ')}. '
                    'Do not give this unless the doctor has said it is safe.',
                    style: text.bodyMedium?.copyWith(
                        color: AppColors.attention,
                        fontWeight: FontWeight.w600)),
                CheckboxListTile(
                  key: const ValueKey('allergy-ok'),
                  value: _allergyChecked,
                  onChanged: (v) => setState(() => _allergyChecked = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('The doctor confirmed it is safe'),
                ),
              ],
            ),
          ),
        ],
        if (dup != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _Banner(
            icon: Icons.content_copy_rounded,
            color: AppColors.warning,
            background: AppColors.warningSoft,
            text:
                '${dup.name} is already on the chart (${dup.asNeeded ? 'when needed' : dup.times.map(_clock).join(', ')}). '
                'Change that one instead of adding it twice.',
            action: 'Open it',
            onAction: () {
              Navigator.pop(context);
              showMedicineSheet(context, r, existing: dup);
            },
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                key: const ValueKey('med-dose'),
                label: 'Dose',
                hint: 'e.g. 500 mg, 1 tablet, 5 ml',
                controller: _dose,
                textCapitalization: TextCapitalization.none,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ChoiceWrap<MedicineForm>(
          options: [
            for (final f in MedicineForm.values)
              ChoiceOption(f, f.label, icon: f.icon),
          ],
          selected: {_form},
          onChanged: (s) => setState(() => _form = s.first),
        ),

        // ---- when
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('When is it given?', required: true),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<bool>(
          options: const [
            ChoiceOption(false, 'Every day at set times',
                icon: Icons.schedule_rounded),
            ChoiceOption(true, 'Only when needed (SOS)',
                icon: Icons.front_hand_outlined),
          ],
          selected: {_asNeeded},
          onChanged: (s) => setState(() => _asNeeded = s.first),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_asNeeded)
          Text(
              'Not in the rounds. Staff tap “Give now” on the Health tab each time it is given.',
              style: text.bodySmall)
        else ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (label, t) in _presetTimes)
                FilterChip(
                  key: ValueKey('time-${t.hour}'),
                  label: Text('$label · ${_clock(t)}'),
                  selected: _times.any((x) => _mins(x) == _mins(t)),
                  onSelected: (_) => _toggleTime(t),
                  showCheckmark: true,
                  checkmarkColor: AppColors.ivory,
                  selectedColor: AppColors.forest,
                  labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _times.any((x) => _mins(x) == _mins(t))
                          ? AppColors.ivory
                          : AppColors.charcoal),
                ),
              for (final t in _times)
                if (!_presetTimes.any((p) => _mins(p.$2) == _mins(t)))
                  InputChip(
                    label: Text(_clock(t)),
                    selected: true,
                    showCheckmark: false,
                    selectedColor: AppColors.forest,
                    labelStyle: const TextStyle(
                        fontWeight: FontWeight.w600, color: AppColors.ivory),
                    deleteIconColor: AppColors.ivory,
                    onDeleted: () => _toggleTime(t),
                  ),
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Other time'),
                onPressed: _otherTime,
              ),
            ],
          ),
          if (_times.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
                '${_times.length} a day · shows in the ${rounds.join(' and ').toLowerCase()}',
                style: text.bodySmall?.copyWith(color: AppColors.primary)),
          ],
        ],
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('How to give it'),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final i in _instructions)
              ChoiceChip(
                label: Text(i),
                selected: _instruction == i,
                showCheckmark: false,
                selectedColor: AppColors.forest,
                labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _instruction == i
                        ? AppColors.ivory
                        : AppColors.charcoal),
                onSelected: (on) =>
                    setState(() => _instruction = on ? i : ''),
              ),
          ],
        ),

        // ---- how long
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('For how long?'),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (label, days) in _courses)
              ChoiceChip(
                label: Text(label),
                selected: _courseDays == days,
                showCheckmark: false,
                selectedColor: AppColors.forest,
                labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _courseDays == days
                        ? AppColors.ivory
                        : AppColors.charcoal),
                onSelected: (_) => setState(() => _courseDays = days),
              ),
            ActionChip(
              avatar: const Icon(Icons.event_outlined, size: 18),
              label: Text(end == null
                  ? 'Until a date'
                  : 'Until ${Formatters.dayDate(end)}'),
              onPressed: _pickEnd,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                end == null
                    ? 'Starts ${Formatters.relativeDay(_start).toLowerCase()} · keeps going until it is stopped'
                    : 'Starts ${Formatters.relativeDay(_start).toLowerCase()} · last dose ${Formatters.dayDate(end)}, then it comes off the rounds by itself',
                style: text.bodySmall,
              ),
            ),
            TextButton(
                onPressed: _pickStart, child: const Text('Change start')),
          ],
        ),

        // ---- why, who
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'What is it for?',
                hint: 'e.g. Sugar',
                controller: _purpose,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppTextField(
                label: 'Prescribed by',
                hint: 'e.g. Dr. Anil',
                controller: _doctor,
                textCapitalization: TextCapitalization.words,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: QuickPicks(
                    options: purposes,
                    onPick: (v) => setState(() => _purpose.text = v))),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
                child: QuickPicks(
                    options: doctors,
                    onPick: (v) => setState(() => _doctor.text = v))),
          ],
        ),

        // ---- prescription paper (and stock, when switched on)
        const SizedBox(height: AppSpacing.md),
        if (e?.prescriptionDocId != null && _prescription == null)
          _PrescriptionOnFile(resident: r, docId: e!.prescriptionDocId!,
              onReplace: _attach)
        else
          OutlinedButton.icon(
            onPressed: _attach,
            icon: Icon(_prescription == null
                ? Icons.add_a_photo_outlined
                : Icons.check_circle_rounded),
            label: Text(_prescription == null
                ? 'Photo of the prescription (optional)'
                : 'Prescription added — tap to change'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: _prescription == null
                    ? AppColors.charcoal
                    : AppColors.success),
          ),
        if (medicineStockEnabled && e == null && !_asNeeded) ...[
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            key: const ValueKey('med-stock'),
            label: 'How many ${_form.unit} are in hand? (optional)',
            hint: 'Count the strip — we warn when it runs low',
            controller: _stock,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ],

        const SizedBox(height: AppSpacing.xl),
        if (_missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Still needed: ${_missing.join(', ')}',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        AsyncButton(
          key: const ValueKey('save-medicine'),
          label: e == null ? 'Add to the chart' : 'Save changes',
          icon: Icons.medication_outlined,
          onPressed: _missing.isNotEmpty
              ? null
              : () async {
                  final plan = MedicinePlan(
                    id: e?.id ?? '',
                    name: _name.text.trim(),
                    dose: _dose.text.trim(),
                    form: _form,
                    times: _asNeeded ? const [] : _times,
                    asNeeded: _asNeeded,
                    instructions: _instruction,
                    purpose: _purpose.text.trim(),
                    prescribedBy: _doctor.text.trim(),
                    startOn: _start,
                    endOn: end,
                    prescriptionDocId: e?.prescriptionDocId,
                  );
                  final store = AppScope.read(context).store;
                  final care = AppScope.read(context).care;
                  final saved = await store.saveMedicine(r.id, plan,
                      prescription: _prescription);
                  final count = medicineStockEnabled
                      ? int.tryParse(_stock.text)
                      : null;
                  if (count != null) {
                    await care.setStock(
                        saved, plan.doseAt(DateTime.now()), count,
                        unit: _form.unit);
                  }
                  if (context.mounted) Navigator.pop(context);
                  showToast(
                      _asNeeded
                          ? '${plan.label} · when needed'
                          : '${plan.label} · ${_times.map(_clock).join(', ')}',
                      title: e == null
                          ? 'Added to ${r.firstName}’s chart'
                          : 'Medicine updated');
                },
        ),
        if (e != null) ...[
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            key: const ValueKey('stop-medicine'),
            onPressed: () {
              Navigator.pop(context);
              showStopMedicineSheet(context, r, e!);
            },
            icon: const Icon(Icons.block_rounded),
            label: const Text('Stop this medicine'),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.attention,
                minimumSize: const Size.fromHeight(48)),
          ),
        ],
      ],
    );
  }
}

class _PrescriptionOnFile extends StatelessWidget {
  const _PrescriptionOnFile(
      {required this.resident, required this.docId, required this.onReplace});
  final Resident resident;
  final String docId;
  final VoidCallback onReplace;

  @override
  Widget build(BuildContext context) {
    final doc = resident.attachments.where((a) => a.id == docId).firstOrNull;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: doc == null ? null : () => openAttachment(context, doc),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('See the prescription'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50)),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        TextButton(onPressed: onReplace, child: const Text('Replace')),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final Color color;
  final Color background;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: color, fontWeight: FontWeight.w600)),
            ),
            if (action != null)
              TextButton(onPressed: onAction, child: Text(action!)),
          ],
        ),
      );
}

// ===================================================================== stop

const _stopReasons = [
  'Course finished',
  'Doctor stopped it',
  'Side effects',
  'Changed to another medicine',
  'Refuses to take it',
];

Future<void> showStopMedicineSheet(
        BuildContext context, Resident r, MedicinePlan m) =>
    showAppSheet<void>(
      context,
      title: 'Stop ${m.name}?',
      subtitle:
          'It comes off the rounds from today. The history stays on ${r.firstName}’s chart.',
      builder: (_) => _StopForm(resident: r, medicine: m),
    );

class _StopForm extends StatefulWidget {
  const _StopForm({required this.resident, required this.medicine});
  final Resident resident;
  final MedicinePlan medicine;

  @override
  State<_StopForm> createState() => _StopFormState();
}

class _StopFormState extends State<_StopForm> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.resident;
    final m = widget.medicine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResidentStrip(resident: r),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Why is it stopped?',
          hint: 'e.g. Doctor stopped it at the review',
          controller: _reason,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 6),
        QuickPicks(
            options: _stopReasons,
            onPick: (v) => setState(() => _reason.text = v)),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          key: const ValueKey('confirm-stop'),
          label: 'Stop ${m.name}',
          icon: Icons.block_rounded,
          danger: true,
          onPressed: _reason.text.trim().isEmpty
              ? null
              : () async {
                  await AppScope.read(context)
                      .store
                      .stopMedicine(r.id, m.id, reason: _reason.text);
                  if (context.mounted) Navigator.pop(context);
                  showToast(_reason.text.trim(),
                      title: '${m.name} stopped');
                },
        ),
      ],
    );
  }
}

// ========================================================== past medicine

Future<void> showPastMedicineSheet(
        BuildContext context, Resident r, MedicinePlan m) =>
    showAppSheet<void>(
      context,
      title: m.label,
      subtitle: m.stoppedOn != null
          ? 'Stopped ${Formatters.dayDate(m.stoppedOn!)}'
              '${m.stopReason.isEmpty ? '' : ' · ${m.stopReason}'}'
          : 'Course finished ${Formatters.dayDate(m.endOn ?? m.startOn)}',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ResidentStrip(resident: r),
          const SizedBox(height: AppSpacing.md),
          Text(
            [
              if (m.asNeeded) 'When needed' else m.times.map(_clock).join(', '),
              if (m.instructions.isNotEmpty) m.instructions,
              if (m.purpose.isNotEmpty) m.purpose,
              if (m.prescribedBy.isNotEmpty) 'by ${m.prescribedBy}',
              'from ${Formatters.dayDate(m.startOn)}',
            ].join(' · '),
            style: Theme.of(sheet).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          AsyncButton(
            key: const ValueKey('restart-medicine'),
            label: 'Start it again',
            icon: Icons.replay_rounded,
            onPressed: () async {
              await AppScope.read(sheet).store.restartMedicine(r.id, m.id);
              if (sheet.mounted) Navigator.pop(sheet);
              showToast('Back in the rounds. Check the times and course.',
                  title: '${m.name} restarted');
            },
          ),
        ],
      ),
    );

// ================================================================ give now

/// A when-needed (SOS) medicine: record each time it is given.
Future<void> showGiveNowSheet(
        BuildContext context, Resident r, MedicinePlan m) =>
    showAppSheet<void>(
      context,
      title: 'Give ${m.label}',
      subtitle: [
        'When needed',
        if (m.purpose.isNotEmpty) m.purpose,
        if (m.instructions.isNotEmpty) m.instructions,
      ].join(' · '),
      builder: (_) => _GiveNow(resident: r, medicine: m),
    );

class _GiveNow extends StatefulWidget {
  const _GiveNow({required this.resident, required this.medicine});
  final Resident resident;
  final MedicinePlan medicine;

  @override
  State<_GiveNow> createState() => _GiveNowState();
}

class _GiveNowState extends State<_GiveNow> {
  final _why = TextEditingController();

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = widget.resident;
    final m = widget.medicine;
    final today = givenToday(context, r, m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResidentStrip(resident: r),
        if (r.allergies.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          _Banner(
            icon: Icons.warning_amber_rounded,
            color: AppColors.attention,
            background: AppColors.attentionSoft,
            text: 'Allergic to ${r.allergies.join(', ')}',
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          today.isEmpty
              ? 'Not given yet today.'
              : 'Given today at ${today.map((d) => _clock(d.due)).join(', ')}'
                  '${today.last.byName.isEmpty ? '' : ' (last by ${today.last.byName.split(' ').first})'}',
          style: text.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: today.length >= 3 ? AppColors.warning : AppColors.charcoal),
        ),
        if (today.length >= 3)
          Text('That is ${today.length} times today — check with the doctor before giving more.',
              style: text.bodySmall?.copyWith(color: AppColors.warning)),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Why now?',
          hint: 'e.g. Fever 101°F',
          controller: _why,
        ),
        const SizedBox(height: 6),
        QuickPicks(
            options: const ['Fever', 'Pain', 'Can’t sleep', 'Breathless', 'Anxious'],
            onPick: (v) => setState(() => _why.text = v)),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          key: const ValueKey('give-now'),
          label: 'Given now',
          icon: Icons.check_rounded,
          onPressed: () async {
            final now = DateTime.now();
            await AppScope.read(context).care.markDose(
                r, m.doseAt(now), DoseState.given,
                day: _day(now), note: _why.text.trim());
            if (context.mounted) Navigator.pop(context);
            showToast('${m.label} at ${_clock(TimeOfDay.fromDateTime(now))}',
                title: 'Given to ${r.firstName}');
          },
        ),
      ],
    );
  }
}

/// Today's records for a when-needed medicine, earliest first.
List<DoseRecord> givenToday(BuildContext context, Resident r, MedicinePlan m) {
  final today = _day(DateTime.now());
  return [
    for (final d in AppScope.of(context).care.dosesFor(r.id))
      if (_day(d.day) == today &&
          d.medName == m.name &&
          d.state == DoseState.given)
        d
  ]..sort((a, b) => _mins(a.due).compareTo(_mins(b.due)));
}

// ========================================================= health details

const _allergyPicks = [
  'Penicillin', 'Sulfa drugs', 'Aspirin', 'Ibuprofen', 'Iodine',
  'Peanuts', 'Seafood', 'Eggs', 'Milk',
];
const _diets = ['Regular', 'Soft', 'Liquid', 'Diabetic', 'Low salt', 'Vegetarian'];
const _bloodGroups = ['Unknown', 'A+', 'A−', 'B+', 'B−', 'O+', 'O−', 'AB+', 'AB−'];

Future<void> showHealthDetailsSheet(BuildContext context, Resident r) =>
    showAppSheet<void>(
      context,
      title: 'Health details',
      subtitle: 'Allergies show in red wherever medicines are given.',
      builder: (_) => _HealthDetailsForm(resident: r),
    );

class _HealthDetailsForm extends StatefulWidget {
  const _HealthDetailsForm({required this.resident});
  final Resident resident;

  @override
  State<_HealthDetailsForm> createState() => _HealthDetailsFormState();
}

class _HealthDetailsFormState extends State<_HealthDetailsForm> {
  late List<String> _allergies = [...widget.resident.allergies];
  late String _diet =
      widget.resident.diet.isEmpty ? 'Regular' : widget.resident.diet;
  late Mobility _mobility = widget.resident.mobility;
  late String _blood = widget.resident.bloodGroup.isEmpty
      ? 'Unknown'
      : widget.resident.bloodGroup;
  final _add = TextEditingController();

  @override
  void dispose() {
    _add.dispose();
    super.dispose();
  }

  void _addAllergy(String v) {
    final a = v.trim();
    if (a.isEmpty) return;
    setState(() {
      if (!_allergies.any((x) => x.toLowerCase() == a.toLowerCase())) {
        _allergies = [..._allergies, a];
      }
      _add.clear();
    });
  }

  Widget _chip(String label, bool on, VoidCallback onTap) => ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        selectedColor: AppColors.forest,
        labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            color: on ? AppColors.ivory : AppColors.charcoal),
        onSelected: (_) => onTap(),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = widget.resident;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResidentStrip(resident: r),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Allergies'),
        const SizedBox(height: 4),
        Text('Medicines or foods that cause a reaction. Illnesses like asthma go under Medical conditions.',
            style: text.bodySmall),
        const SizedBox(height: AppSpacing.xs),
        if (_allergies.isEmpty)
          Text('No known allergies',
              style: text.bodyMedium?.copyWith(
                  color: AppColors.success, fontWeight: FontWeight.w600))
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final a in _allergies)
                InputChip(
                  label: Text(a),
                  backgroundColor: AppColors.attentionSoft,
                  labelStyle: const TextStyle(
                      color: AppColors.attention, fontWeight: FontWeight.w700),
                  deleteIconColor: AppColors.attention,
                  side: BorderSide.none,
                  onDeleted: () => setState(
                      () => _allergies = [..._allergies]..remove(a)),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                key: const ValueKey('allergy-input'),
                label: 'Add an allergy',
                hint: 'e.g. Penicillin',
                controller: _add,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(top: 26),
              child: FilledButton(
                onPressed: _add.text.trim().isEmpty
                    ? null
                    : () => _addAllergy(_add.text),
                style: FilledButton.styleFrom(minimumSize: const Size(80, 52)),
                child: const Text('Add'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        QuickPicks(
          options: [
            for (final a in _allergyPicks)
              if (!_allergies.any((x) => x.toLowerCase() == a.toLowerCase())) a
          ],
          onPick: _addAllergy,
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Food'),
        const SizedBox(height: AppSpacing.xs),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final d in _diets)
            _chip(d, _diet == d, () => setState(() => _diet = d)),
        ]),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Mobility'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<Mobility>(
          options: [
            for (final m in Mobility.values) ChoiceOption(m, m.label, icon: m.icon)
          ],
          selected: {_mobility},
          onChanged: (s) => setState(() => _mobility = s.first),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Blood group'),
        const SizedBox(height: AppSpacing.xs),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final g in _bloodGroups)
            _chip(g, _blood == g, () => setState(() => _blood = g)),
        ]),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          key: const ValueKey('save-health-details'),
          label: 'Save',
          icon: Icons.check_rounded,
          onPressed: () async {
            // Anything typed but not yet added still counts.
            if (_add.text.trim().isNotEmpty) _addAllergy(_add.text);
            await AppScope.read(context).store.saveHealthDetails(
                  r.id,
                  allergies: _allergies,
                  diet: _diet,
                  mobility: _mobility,
                  bloodGroup: _blood == 'Unknown' ? '' : _blood,
                );
            if (context.mounted) Navigator.pop(context);
            showToast(
                _allergies.isEmpty
                    ? 'No known allergies'
                    : 'Allergic to ${_allergies.join(', ')}',
                title: 'Health details saved');
          },
        ),
      ],
    );
  }
}
