import 'package:flutter/material.dart';
import '../residents/edit_resident_screen.dart';
import '../residents/export/resident_export_sheet.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../core/widgets/toast.dart';
import '../../data/care/care_models.dart';
import '../../data/models.dart';
import '../rooms/room_chooser.dart';
import '../../state/app_scope.dart';
import '../../core/widgets/when_picker.dart';

// ================================================================ shared

/// Big tappable quick-pick chips that fill a field.
class QuickPicks extends StatelessWidget {
  const QuickPicks({super.key, required this.options, required this.onPick});
  final List<String> options;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in options)
            ActionChip(
              label: Text(o),
              onPressed: () {
                HapticFeedback.selectionClick();
                onPick(o);
              },
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.hairline),
              shape: const StadiumBorder(),
              labelStyle: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600,
                  color: AppColors.charcoal),
            ),
        ],
      );
}

/// Card showing who the sheet is about.
class ResidentStrip extends StatelessWidget {
  const ResidentStrip({super.key, required this.resident, this.trailing});
  final Resident resident;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        children: [
          ResidentAvatar(resident: r, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.displayName, style: text.titleSmall),
                Text('${r.careType.singular} · ${r.room}',
                    style: text.bodySmall),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Find a resident by name, room or register number.
class ResidentPicker extends StatefulWidget {
  const ResidentPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.multi = false,
    this.label = 'Who is it for?',
  });

  final List<Resident> selected;
  final ValueChanged<List<Resident>> onChanged;
  final bool multi;
  final String label;

  @override
  State<ResidentPicker> createState() => _ResidentPickerState();
}

class _ResidentPickerState extends State<ResidentPicker> {
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final all = AppScope.of(context).residents;
    final q = _q.trim().toLowerCase();
    final picked = widget.selected.map((r) => r.id).toSet();
    final matches = q.isEmpty
        ? const <Resident>[]
        : all
            .where((r) =>
                !picked.contains(r.id) &&
                (r.fullName.toLowerCase().contains(q) ||
                    r.room.toLowerCase().contains(q) ||
                    r.id.toLowerCase().contains(q)))
            .take(5)
            .toList();
    final showSearch = widget.multi || widget.selected.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(widget.label, required: !widget.multi),
        const SizedBox(height: AppSpacing.xs),
        for (final r in widget.selected) ...[
          ResidentStrip(
            resident: r,
            trailing: IconButton(
              tooltip: 'Remove',
              onPressed: () => widget.onChanged(
                  [for (final x in widget.selected) if (x.id != r.id) x]),
              icon: const Icon(Icons.close_rounded, color: AppColors.muted),
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (showSearch) ...[
          TextField(
            key: const ValueKey('resident-search'),
            controller: _search,
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(
              hintText: 'Type a name, room or register no.',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          for (final r in matches)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                HapticFeedback.selectionClick();
                widget.onChanged(widget.multi ? [...widget.selected, r] : [r]);
                _search.clear();
                setState(() => _q = '');
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    ResidentAvatar(resident: r, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(r.displayName, style: text.titleSmall),
                    ),
                    Text(r.room, style: text.bodySmall),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

String _me(BuildContext context) =>
    AppScope.read(context).auth.current?.name ?? '';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

// ======================================================== send to hospital

Future<void> showSendToHospitalSheet(BuildContext context, Resident r) =>
    showAppSheet<void>(
      context,
      title: 'Send to hospital',
      subtitle: 'They will show as “In hospital” until they come back.',
      builder: (_) => _SendToHospital(resident: r),
    );

class _SendToHospital extends StatefulWidget {
  const _SendToHospital({required this.resident});
  final Resident resident;

  @override
  State<_SendToHospital> createState() => _SendToHospitalState();
}

class _SendToHospitalState extends State<_SendToHospital> {
  final _hospital = TextEditingController();
  final _reason = TextEditingController();
  final _escort = TextEditingController();
  bool _urgent = false;
  int? _backIn; // days; null = not sure

  @override
  void dispose() {
    for (final c in [_hospital, _reason, _escort]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResidentStrip(resident: widget.resident),
        const SizedBox(height: AppSpacing.md),
        _UrgentToggle(
          value: _urgent,
          onChanged: (v) => setState(() => _urgent = v),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          key: const ValueKey('hospital-name'),
          label: 'Which hospital?',
          required: true,
          hint: 'Hospital and town',
          controller: _hospital,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.xs),
        QuickPicks(
          options: const [
            'Taluk Hospital, Pathanapuram',
            'District Hospital, Kollam',
            'Medical College, Thiruvananthapuram',
          ],
          onPick: (v) => setState(() => _hospital.text = v),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Why?',
          hint: 'e.g. Fever and breathlessness since morning',
          controller: _reason,
          maxLines: 2,
        ),
        const SizedBox(height: AppSpacing.xs),
        QuickPicks(
          options: const ['Fever', 'Fall / injury', 'Breathlessness',
            'Chest pain', 'Low sugar', 'Check-up'],
          onPick: (v) => setState(() => _reason.text =
              _reason.text.isEmpty ? v : '${_reason.text}, $v'),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Who went with them?',
          hint: 'Staff name or relative',
          controller: _escort,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Expected back'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<int>(
          options: const [
            ChoiceOption(0, 'Today'),
            ChoiceOption(1, 'Tomorrow'),
            ChoiceOption(3, 'In 3 days'),
            ChoiceOption(7, 'In a week'),
            ChoiceOption(-1, 'Not sure'),
          ],
          selected: {_backIn ?? -1},
          onChanged: (s) =>
              setState(() => _backIn = s.first < 0 ? null : s.first),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (_hospital.text.trim().isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Still needed: which hospital',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        AsyncButton(
          key: const ValueKey('send-hospital'),
          label: _urgent ? 'Send now — emergency' : 'Send to hospital',
          icon: Icons.local_hospital_outlined,
          danger: _urgent,
          onPressed: _hospital.text.trim().isEmpty
              ? null
              : () async {
                  await AppScope.read(context).care.sendToHospital(
                        resident: widget.resident,
                        hospital: _hospital.text,
                        reason: _reason.text,
                        urgent: _urgent,
                        escort: _escort.text,
                        expectedBack: _backIn == null
                            ? null
                            : _dateOnly(now).add(Duration(days: _backIn!)),
                      );
                  if (context.mounted) Navigator.pop(context);
                  showToast(
                      '${widget.resident.firstName} is marked as in hospital. '
                      'Their medicines are paused in the round.',
                      title: 'Sent to ${_hospital.text.split(',').first}',
                      tone: ToastTone.info);
                },
        ),
      ],
    );
  }
}

class _UrgentToggle extends StatelessWidget {
  const _UrgentToggle({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget option(bool v, String title, String hint, IconData icon, Color c,
            Color bg) =>
        Expanded(
          child: Pressable(
            onTap: () => onChanged(v),
            semanticLabel: title,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: value == v ? bg : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(
                    color: value == v ? c : AppColors.hairline,
                    width: value == v ? 1.6 : 1),
              ),
              child: Row(
                children: [
                  Icon(icon, color: c),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.titleSmall),
                        Text(hint,
                            style: text.bodySmall?.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    return Row(
      children: [
        option(false, 'Planned', 'Check-up or referral',
            Icons.event_available_outlined, AppColors.info, AppColors.infoSoft),
        const SizedBox(width: 10),
        option(true, 'Emergency', 'Going right now',
            Icons.emergency_outlined, AppColors.attention, AppColors.attentionSoft),
      ],
    );
  }
}

// ======================================================= back from hospital

Future<void> showBackFromHospitalSheet(
        BuildContext context, Resident r, HospitalTrip trip) =>
    showAppSheet<void>(
      context,
      title: 'Back from hospital',
      subtitle: 'Welcome ${r.firstName} home and note what happened.',
      builder: (_) => _BackHome(resident: r, trip: trip),
    );

class _BackHome extends StatefulWidget {
  const _BackHome({required this.resident, required this.trip});
  final Resident resident;
  final HospitalTrip trip;

  @override
  State<_BackHome> createState() => _BackHomeState();
}

class _BackHomeState extends State<_BackHome> {
  final _outcome = TextEditingController();
  bool _followUp = false;

  @override
  void dispose() {
    _outcome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = widget.trip;
    final days = t.daysAway(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResidentStrip(
          resident: widget.resident,
          trailing: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(days == 0 ? 'Today' : '$days day${days == 1 ? '' : 's'}',
                  style: AppTypography.stat(20)
                      .copyWith(color: AppColors.attention)),
              Text(days == 0 ? 'went in' : 'away', style: text.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${t.hospital} · since ${Formatters.dayDate(t.leftAt)}'
          '${t.reason.isEmpty ? '' : ' · ${t.reason}'}',
          style: text.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          key: const ValueKey('hospital-outcome'),
          label: 'What did the doctor say?',
          hint: 'Diagnosis, new medicines, advice',
          controller: _outcome,
          maxLines: 3,
        ),
        const SizedBox(height: AppSpacing.xs),
        QuickPicks(
          options: const [
            'Treated and sent home',
            'New medicines started',
            'Needs rest for a week',
            'Review after 2 weeks',
          ],
          onPick: (v) => setState(() => _outcome.text =
              _outcome.text.isEmpty ? v : '${_outcome.text}. $v'),
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchRow(
          title: 'Book a follow-up visit',
          subtitle: 'Opens the appointment form next.',
          value: _followUp,
          onChanged: (v) => setState(() => _followUp = v),
        ),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          key: const ValueKey('back-home'),
          label: 'Back home',
          icon: Icons.home_rounded,
          onPressed: () async {
            final app = AppScope.read(context);
            await app.care
                .backFromHospital(widget.resident, t, _outcome.text);
            if (!context.mounted) return;
            final nav = Navigator.of(context);
            final outer = nav.context;
            nav.pop();
            showToast('Their medicines are back in the round.',
                title: 'Welcome home, ${widget.resident.firstName}');
            if (_followUp && outer.mounted) {
              await showAppointmentSheet(outer,
                  resident: widget.resident,
                  kind: AppointmentKind.hospital,
                  place: t.hospital);
            }
          },
        ),
      ],
    );
  }
}

// =========================================================== appointments

Future<void> showAppointmentSheet(
  BuildContext context, {
  Resident? resident,
  CareAppointment? existing,
  AppointmentKind? kind,
  String place = '',
}) =>
    showAppSheet<void>(
      context,
      title: existing == null ? 'Book an appointment' : 'Change appointment',
      subtitle: 'Doctor visits, hospital OPD, tests and therapy.',
      builder: (_) => _AppointmentForm(
          resident: resident, existing: existing, kind: kind, place: place),
    );

class _AppointmentForm extends StatefulWidget {
  const _AppointmentForm(
      {this.resident, this.existing, this.kind, this.place = ''});
  final Resident? resident;
  final CareAppointment? existing;
  final AppointmentKind? kind;
  final String place;

  @override
  State<_AppointmentForm> createState() => _AppointmentFormState();
}

class _AppointmentFormState extends State<_AppointmentForm> {
  late final e = widget.existing;
  late AppointmentKind _kind =
      e?.kind ?? widget.kind ?? AppointmentKind.doctor;
  late List<Resident> _who = [
    if (widget.resident != null) widget.resident!
    else if (e != null && AppScope.read(context).residentById(e!.residentId) != null)
      AppScope.read(context).residentById(e!.residentId)!,
  ];
  late DateTime _day = e?.at ?? _dateOnly(DateTime.now().add(const Duration(days: 1)));
  late TimeOfDay _time =
      e == null ? const TimeOfDay(hour: 10, minute: 0) : TimeOfDay.fromDateTime(e!.at);
  late final _title = TextEditingController(text: e?.title ?? '');
  late final _place = TextEditingController(text: e?.place ?? widget.place);
  late final _with = TextEditingController(text: e?.withWhom ?? '');
  late final _notes = TextEditingController(text: e?.notes ?? '');

  @override
  void dispose() {
    for (final c in [_title, _place, _with, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await pickDate(
      context,
      initial: _day,
      first: now.subtract(const Duration(days: 30)),
      last: now.add(const Duration(days: 365)),
      title: 'Which day?',
    );
    if (d != null) setState(() => _day = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final today = _dateOnly(DateTime.now());
    final at = DateTime(_day.year, _day.month, _day.day, _time.hour, _time.minute);
    final missing = [if (_who.isEmpty) 'who it is for'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.resident == null && e == null)
          ResidentPicker(
              selected: _who, onChanged: (v) => setState(() => _who = v))
        else if (_who.isNotEmpty)
          ResidentStrip(resident: _who.first),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('What kind?'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<AppointmentKind>(
          options: [
            for (final k in AppointmentKind.values)
              ChoiceOption(k, k.label, icon: k.icon)
          ],
          selected: {_kind},
          onChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('When?', required: true),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (label, d) in [
              ('Today', today),
              ('Tomorrow', today.add(const Duration(days: 1))),
              ('Next week', today.add(const Duration(days: 7))),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _dateOnly(_day) == d,
                onSelected: (_) => setState(() => _day = d),
                showCheckmark: false,
                selectedColor: AppColors.forest,
                labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _dateOnly(_day) == d
                        ? AppColors.ivory
                        : AppColors.charcoal),
              ),
            ActionChip(
              avatar: const Icon(Icons.calendar_month_outlined, size: 18),
              label: Text(Formatters.dayDate(_day)),
              onPressed: _pickDay,
            ),
            ActionChip(
              avatar: const Icon(Icons.schedule_rounded, size: 18),
              label: Text(Formatters.timeOfDay(_time.hour, _time.minute)),
              onPressed: _pickTime,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Doctor / therapist',
                hint: 'e.g. Dr. Anil',
                controller: _with,
                textCapitalization: TextCapitalization.words,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppTextField(
                label: 'Where?',
                hint: 'Here, or hospital name',
                controller: _place,
                textCapitalization: TextCapitalization.words,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'About',
          hint: 'e.g. Diabetes review, bring last sugar readings',
          controller: _title,
        ),
        const SizedBox(height: AppSpacing.xl),
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Still needed: ${missing.join(', ')}',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        AsyncButton(
          key: const ValueKey('save-appointment'),
          label: e == null ? 'Book appointment' : 'Save changes',
          icon: Icons.event_available_outlined,
          onPressed: missing.isNotEmpty
              ? null
              : () async {
                  final r = _who.first;
                  await AppScope.read(context).care.saveAppointment(
                        CareAppointment(
                          id: e?.id ?? '',
                          residentId: r.id,
                          kind: _kind,
                          at: at,
                          title: _title.text,
                          place: _place.text,
                          withWhom: _with.text,
                          notes: _notes.text,
                          status: e?.status ?? AppointmentStatus.planned,
                          outcome: e?.outcome ?? '',
                        ),
                        r.displayName,
                      );
                  if (context.mounted) Navigator.pop(context);
                  showToast(
                      '${r.firstName} · ${Formatters.dayDate(at)}, '
                      '${Formatters.timeOfDay(at.hour, at.minute)}',
                      title: e == null ? 'Appointment booked' : 'Appointment changed');
                },
        ),
      ],
    );
  }
}

Future<void> showFinishAppointmentSheet(
        BuildContext context, CareAppointment a) =>
    showAppSheet<void>(
      context,
      title: a.label,
      subtitle:
          '${Formatters.dayDate(a.at)} · ${Formatters.timeOfDay(a.at.hour, a.at.minute)}'
          '${a.withWhom.isEmpty ? '' : ' · ${a.withWhom}'}',
      builder: (_) => _FinishAppointment(appointment: a),
    );

class _FinishAppointment extends StatefulWidget {
  const _FinishAppointment({required this.appointment});
  final CareAppointment appointment;

  @override
  State<_FinishAppointment> createState() => _FinishAppointmentState();
}

class _FinishAppointmentState extends State<_FinishAppointment> {
  AppointmentStatus _status = AppointmentStatus.done;
  final _outcome = TextEditingController();

  @override
  void dispose() {
    _outcome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final a = widget.appointment;
    final r = app.residentById(a.residentId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r != null) ResidentStrip(resident: r),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('How did it go?'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<AppointmentStatus>(
          options: const [
            ChoiceOption(AppointmentStatus.done, 'Done', icon: Icons.check_circle_outline_rounded),
            ChoiceOption(AppointmentStatus.missed, 'Missed', icon: Icons.event_busy_outlined),
            ChoiceOption(AppointmentStatus.cancelled, 'Cancelled', icon: Icons.close_rounded),
          ],
          selected: {_status},
          onChanged: (s) => setState(() => _status = s.first),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          key: const ValueKey('appointment-outcome'),
          label: _status == AppointmentStatus.done
              ? 'What did the doctor say?'
              : 'Why?',
          hint: _status == AppointmentStatus.done
              ? 'Advice, new medicines, next review'
              : 'e.g. Doctor on leave — rebook next week',
          controller: _outcome,
          maxLines: 3,
        ),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          key: const ValueKey('finish-appointment'),
          label: 'Save',
          icon: Icons.check_rounded,
          onPressed: () async {
            await app.care.setAppointmentStatus(a, _status,
                outcome: _outcome.text, who: r?.displayName ?? '');
            if (context.mounted) Navigator.pop(context);
            showToast(
                _status == AppointmentStatus.done
                    ? 'Added to ${r?.firstName ?? 'their'} record.'
                    : 'Marked as ${_status.label.toLowerCase()}.',
                title: a.label,
                tone: _status == AppointmentStatus.done
                    ? ToastTone.success
                    : ToastTone.info);
          },
        ),
        if (_status != AppointmentStatus.done) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              showAppointmentSheet(context, existing: a);
            },
            icon: const Icon(Icons.event_repeat_outlined),
            label: const Text('Change the date instead'),
          ),
        ],
      ],
    );
  }
}

// =============================================================== handover

Future<void> showHandoverSheet(BuildContext context, {Resident? about}) =>
    showAppSheet<void>(
      context,
      title: 'Shift handover',
      subtitle: 'What the next shift must know.',
      builder: (_) => _HandoverForm(about: about),
    );

class _HandoverForm extends StatefulWidget {
  const _HandoverForm({this.about});
  final Resident? about;

  @override
  State<_HandoverForm> createState() => _HandoverFormState();
}

class _HandoverFormState extends State<_HandoverForm> {
  late Shift _shift = Shift.at(DateTime.now());
  final _body = TextEditingController();
  bool _urgent = false;
  late List<Resident> _about = [?widget.about];

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('My shift'),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<Shift>(
          options: [
            for (final s in Shift.values)
              ChoiceOption(s, '${s.label} · ${s.hours}', icon: s.icon)
          ],
          selected: {_shift},
          onChanged: (s) => setState(() => _shift = s.first),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          key: const ValueKey('handover-body'),
          label: 'Handover',
          required: true,
          hint: 'e.g. Thankamma refused dinner, check sugar at 10 PM. '
              'Room 12 fan not working.',
          controller: _body,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.xs),
        QuickPicks(
          options: const [
            'All calm, no issues.',
            'Refused food — please check.',
            'Fever — recheck temperature.',
            'Family to visit tomorrow.',
          ],
          onPick: (v) => setState(() => _body.text =
              _body.text.isEmpty ? v : '${_body.text} $v'),
        ),
        const SizedBox(height: AppSpacing.md),
        ResidentPicker(
          multi: true,
          label: 'About which residents? (optional)',
          selected: _about,
          onChanged: (v) => setState(() => _about = v),
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchRow(
          title: 'Urgent',
          subtitle: 'Shown first, in red, until someone reads it.',
          value: _urgent,
          onChanged: (v) => setState(() => _urgent = v),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (_body.text.trim().isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Write a few words for the next shift',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        AsyncButton(
          key: const ValueKey('save-handover'),
          label: 'Hand over',
          icon: Icons.sync_alt_rounded,
          onPressed: _body.text.trim().isEmpty
              ? null
              : () async {
                  await AppScope.read(context).care.addHandover(
                        shift: _shift,
                        body: _body.text,
                        urgent: _urgent,
                        residentIds: [for (final r in _about) r.id],
                      );
                  if (context.mounted) Navigator.pop(context);
                  showToast('The next shift will see it first thing.',
                      title: 'Handover saved');
                },
        ),
      ],
    );
  }
}

// ================================================================== stock

Future<void> showStockSheet(BuildContext context, Resident r, Medication m) =>
    showAppSheet<void>(
      context,
      title: '${m.name} · ${m.dose}',
      subtitle: 'How many are left for ${r.firstName}?',
      builder: (_) => _StockForm(resident: r, med: m),
    );

class _StockForm extends StatefulWidget {
  const _StockForm({required this.resident, required this.med});
  final Resident resident;
  final Medication med;

  @override
  State<_StockForm> createState() => _StockFormState();
}

class _StockFormState extends State<_StockForm> {
  late final MedStock? _was =
      AppScope.read(context).care.stockOf(widget.resident.id, widget.med.name);
  late int _count = _was?.count ?? 0;
  late String _unit = _was?.unit ?? widget.med.form.unit;

  int get _perDay =>
      widget.resident.medications.where((x) => x.name == widget.med.name).length;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final days = _perDay == 0 ? 0 : _count ~/ _perDay;
    final (c, bg) = days <= 3
        ? (AppColors.attention, AppColors.attentionSoft)
        : days <= 7
            ? (AppColors.warning, AppColors.warningSoft)
            : (AppColors.success, AppColors.successSoft);
    Widget step(int by) => OutlinedButton(
          onPressed: () => setState(() => _count = (_count + by).clamp(0, 9999)),
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(64, 48), shape: const StadiumBorder()),
          child: Text(by > 0 ? '+$by' : '$by'),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: Column(
            children: [
              Text('$_count',
                  style: AppTypography.stat(56).copyWith(color: c)),
              Text(_unit, style: text.titleSmall?.copyWith(color: c)),
              const SizedBox(height: 6),
              Text(
                _perDay == 0
                    ? ''
                    : 'About $days day${days == 1 ? '' : 's'} left at $_perDay a day',
                style: text.bodyMedium?.copyWith(color: c),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [step(-1), step(1), step(10), step(15), step(30)],
        ),
        const SizedBox(height: AppSpacing.md),
        ChoiceWrap<String>(
          options: const [
            ChoiceOption('tablets', 'Tablets'),
            ChoiceOption('capsules', 'Capsules'),
            ChoiceOption('doses', 'Doses (syrup, drops…)'),
          ],
          selected: {_unit},
          onChanged: (s) => setState(() => _unit = s.first),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('Each dose given in the round takes one off automatically.',
            textAlign: TextAlign.center, style: text.bodySmall),
        const SizedBox(height: AppSpacing.lg),
        AsyncButton(
          key: const ValueKey('save-stock'),
          label: 'Save stock',
          icon: Icons.inventory_2_outlined,
          onPressed: () async {
            await AppScope.read(context).care.setStock(
                widget.resident, widget.med, _count,
                unit: _unit);
            if (context.mounted) Navigator.pop(context);
            showToast('$_count $_unit of ${widget.med.name}',
                title: 'Stock updated');
          },
        ),
      ],
    );
  }
}

// ===================================================== resident actions

/// The care actions for one resident, as a simple list.
Future<void> showResidentCareActions(BuildContext context, Resident r) {
  final app = AppScope.read(context);
  final trip = app.care.openTripFor(r.id);
  final admin = app.auth.role.seesOverview;
  return showAppSheet<void>(
    context,
    title: r.displayName,
    subtitle: 'Care actions',
    builder: (sheet) {
      Widget item(IconData icon, Color c, String title, String hint,
              VoidCallback onTap, {Key? key}) =>
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OptionCard(
              key: key,
              title: title,
              subtitle: hint,
              icon: icon,
              tint: c.withValues(alpha: 0.12),
              accent: c,
              selected: false,
              horizontal: true,
              onTap: () {
                Navigator.pop(sheet);
                onTap();
              },
            ),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          item(Icons.manage_accounts_outlined, AppColors.primary,
              'Edit details', 'Name, age, care type, case details…',
              () => openEditResident(context, r),
              key: const ValueKey('action-edit')),
          item(Icons.picture_as_pdf_outlined, AppColors.forest,
              'Full record (PDF)', 'Everything on file — save, print or share',
              () => showResidentExportSheet(context, r),
              key: const ValueKey('action-export')),
          if (r.hasLeft) ...[
            if (admin)
              item(Icons.home_rounded, AppColors.success, 'Welcome back',
                  'They have returned — put them back on the lists', () async {
                await app.care.welcomeBack(r);
                showToast('${r.firstName} is back on the lists.',
                    title: 'Welcome back');
              }),
          ] else ...[
            if (trip == null)
              item(Icons.local_hospital_outlined, AppColors.attention,
                  'Send to hospital', 'Emergency or planned visit',
                  () => showSendToHospitalSheet(context, r),
                  key: const ValueKey('action-hospital'))
            else
              item(Icons.home_rounded, AppColors.success, 'Back from hospital',
                  'At ${trip.hospital} · ${trip.daysAway(DateTime.now())} days',
                  () => showBackFromHospitalSheet(context, r, trip),
                  key: const ValueKey('action-back')),
            item(Icons.bed_outlined, AppColors.forest,
                r.roomId == null ? 'Give a bed' : 'Move to another room',
                r.roomId == null
                    ? 'Choose a room with a free bed'
                    : 'Now in ${r.room}',
                () => showMoveSheet(context, r),
                key: const ValueKey('action-move')),
            item(Icons.event_available_outlined, AppColors.info,
                'Book an appointment', 'Doctor, test, therapy',
                () => showAppointmentSheet(context, resident: r),
                key: const ValueKey('action-appointment')),
            if (handoverEnabled)
              item(Icons.sync_alt_rounded, AppColors.primary,
                  'Add to shift handover', 'Tell the next shift about them',
                  () => showHandoverSheet(context, about: r)),
            if (admin)
              item(Icons.logout_rounded, AppColors.textSecondary,
                  'Record leaving the home',
                  'Went home, moved, or passed away',
                  () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => LeaveScreen(resident: r))),
                  key: const ValueKey('action-leave')),
          ],
        ],
      );
    },
  );
}

// ================================================================ leaving

/// Recording that someone has left the home — calm, one page, with the
/// paperwork for that kind of leaving.
class LeaveScreen extends StatefulWidget {
  const LeaveScreen({super.key, required this.resident});
  final Resident resident;

  @override
  State<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends State<LeaveScreen> {
  ExitKind? _kind;
  DateTime _at = DateTime.now();
  final _notes = TextEditingController();
  final _done = <String>{};

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await pickDateTime(
      context,
      initial: _at,
      first: widget.resident.admittedOn,
      last: now,
      title: 'When did it happen?',
    );
    if (picked != null && mounted) setState(() => _at = picked);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = widget.resident;
    final k = _kind;
    final list = k?.checklist ?? const <String>[];
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        backgroundColor: AppColors.ivory,
        title: const Text('Leaving the home'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                ResidentStrip(resident: r),
                const SizedBox(height: AppSpacing.lg),
                Text('How did ${r.firstName} leave?', style: AppTypography.serif(22)),
                const SizedBox(height: AppSpacing.sm),
                LayoutBuilder(builder: (context, box) {
                  // Two choices per line on a tablet, one on a phone.
                  final cols = box.maxWidth >= 560 ? 2 : 1;
                  final w = (box.maxWidth - 8 * (cols - 1)) / cols;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final x in ExitKind.values)
                        SizedBox(
                          width: w,
                          child: OptionCard(
                            key: ValueKey('exit-${x.name}'),
                            title: x.label,
                            subtitle: x.hint,
                            icon: x.icon,
                            tint: x.color.withValues(alpha: 0.12),
                            accent: x.color,
                            selected: k == x,
                            horizontal: true,
                            onTap: () => setState(() {
                              _kind = x;
                              _done.clear();
                            }),
                          ),
                        ),
                    ],
                  );
                }),
                if (k != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  const FieldLabel('When?'),
                  const SizedBox(height: AppSpacing.xs),
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                        '${Formatters.fullDate(_at)} · ${Formatters.timeOfDay(_at.hour, _at.minute)}'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        alignment: Alignment.centerLeft),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    key: const ValueKey('exit-notes'),
                    label: switch (k) {
                      ExitKind.family => 'Who took them, and where to?',
                      ExitKind.transferred => 'Where did they go?',
                      ExitKind.recovered => 'Where will they live?',
                      ExitKind.passed => 'Notes',
                      ExitKind.absconded => 'When were they last seen?',
                    },
                    hint: switch (k) {
                      ExitKind.family => 'e.g. Son Ramesh, to Punalur',
                      ExitKind.transferred => 'e.g. Palliative unit, Kollam',
                      ExitKind.recovered => 'Address and phone',
                      ExitKind.passed => 'Cause, place, family informed',
                      ExitKind.absconded => 'Time, clothes, police station',
                    },
                    controller: _notes,
                    maxLines: 3,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                          child: Text('Paperwork', style: text.titleMedium)),
                      Text('${_done.length} of ${list.length}',
                          style: text.labelLarge?.copyWith(
                              color: _done.length == list.length
                                  ? AppColors.success
                                  : AppColors.warning)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Material(
                    // A Material (not a coloured box) so the ticks' ink shows.
                    color: AppColors.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      side: const BorderSide(color: AppColors.hairline),
                    ),
                    child: Column(
                      children: [
                        for (final item in list)
                          CheckboxListTile(
                            value: _done.contains(item),
                            onChanged: (v) => setState(() =>
                                v == true ? _done.add(item) : _done.remove(item)),
                            activeColor: AppColors.forest,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(item, style: text.bodyMedium),
                          ),
                      ],
                    ),
                  ),
                  if (_done.length < list.length)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                          'You can save now and finish the paperwork later — '
                          'what is ticked is kept with the record.',
                          style: text.bodySmall),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: Text(
                      '${r.firstName} will move to “Former residents”. Their '
                      'whole record stays — nothing is deleted. Planned '
                      'appointments are cancelled.',
                      style: text.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AsyncButton(
                    key: const ValueKey('record-leaving'),
                    label: k == ExitKind.passed
                        ? 'Record with respect'
                        : 'Record leaving',
                    icon: k.icon,
                    onPressed: () async {
                      await AppScope.read(context).care.leave(
                            resident: r,
                            kind: k,
                            at: _at,
                            notes: _notes.text,
                            done: [for (final i in list) if (_done.contains(i)) i],
                          );
                      if (!context.mounted) return;
                      Navigator.of(context)
                        ..pop()
                        ..maybePop();
                      showToast(k.label,
                          title: '${r.firstName}’s record is closed',
                          tone: ToastTone.info);
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
