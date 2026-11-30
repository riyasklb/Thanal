import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/toast.dart';
import '../../data/events/house_event.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../shared/by_line.dart' show WhoAvatar;

/// Plan a new event (optionally from a template, on a given day) or change
/// one. Returns the event id when saved.
Future<String?> openEventForm(BuildContext context,
        {HouseEvent? event, EventTemplate? template, DateTime? on, String? title}) =>
    Navigator.of(context).push(MaterialPageRoute<String>(
      fullscreenDialog: true,
      builder: (_) => EventFormScreen(
          event: event, template: template, on: on, title: title),
    ));

class EventFormScreen extends StatefulWidget {
  const EventFormScreen(
      {super.key, this.event, this.template, this.on, this.title});

  final HouseEvent? event;
  final EventTemplate? template;
  final DateTime? on;
  final String? title;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  late final bool _new = widget.event == null;
  final _title = TextEditingController();
  final _place = TextEditingController();
  final _guests = TextEditingController();
  final _count = TextEditingController();
  final _sponsor = TextEditingController();
  final _notes = TextEditingController();
  final _task = TextEditingController();

  EventType _kind = EventType.celebration;
  late DateTime _day;
  TimeOfDay _start = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay? _end = const TimeOfDay(hour: 12, minute: 0);
  bool _allDay = false;
  Set<CareType> _for = {};
  String? _inCharge;
  List<String> _tasks = [];
  EventTemplate? _template;
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    final now = DateTime.now();
    final d = widget.on ?? now.add(const Duration(days: 7));
    _day = DateTime(d.year, d.month, d.day);
    if (e != null) {
      _title.text = e.title;
      _kind = e.kind;
      _day = e.day;
      _start = TimeOfDay.fromDateTime(e.startsAt);
      _end = e.endsAt == null ? null : TimeOfDay.fromDateTime(e.endsAt!);
      _allDay = e.allDay;
      _place.text = e.place;
      _for = {...e.forCareTypes};
      _inCharge = e.inCharge;
      _guests.text = e.guests;
      _count.text = e.expectedGuests > 0 ? '${e.expectedGuests}' : '';
      _sponsor.text = e.sponsor;
      _notes.text = e.notes;
    } else {
      if (widget.template != null) _use(widget.template!);
      if (widget.title != null) _title.text = widget.title!;
    }
    for (final c in [_title, _place]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _place, _guests, _count, _sponsor, _notes, _task]) {
      c.dispose();
    }
    super.dispose();
  }

  void _use(EventTemplate t) {
    _template = t;
    _kind = t.kind;
    if (t.title != null) {
      _title.text = t.title!;
      _title.selection = TextSelection.collapsed(offset: _title.text.length);
    }
    _allDay = t.allDay;
    _start = TimeOfDay(hour: t.startHour, minute: 0);
    final endHour = t.startHour + t.hours;
    _end = endHour < 24 ? TimeOfDay(hour: endHour, minute: 0) : null;
    if (t.place.isNotEmpty) _place.text = t.place;
    _tasks = [...t.tasks];
  }

  DateTime _at(TimeOfDay t) =>
      DateTime(_day.year, _day.month, _day.day, t.hour, t.minute);

  String? get _titleError {
    final t = _title.text.trim();
    if (t.length < 2) return 'Give the event a name.';
    if (t.endsWith(' by') || t.endsWith(' to')) {
      return 'Finish the name — who or where?';
    }
    return null;
  }

  String? get _timeError {
    if (_allDay || _end == null) return null;
    return !_at(_end!).isAfter(_at(_start)) ? 'It must end after it starts.' : null;
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      helpText: 'Which day?',
    );
    if (d != null) setState(() => _day = d);
  }

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(
      context: context,
      initialTime: start ? _start : (_end ?? _start.replacing(hour: (_start.hour + 2) % 24)),
      helpText: start ? 'Starts at' : 'Ends at',
    );
    if (t == null) return;
    setState(() {
      if (start) {
        final keep = _end == null
            ? null
            : Duration(minutes: (_end!.hour * 60 + _end!.minute) - (_start.hour * 60 + _start.minute));
        _start = t;
        // Moving the start keeps the length the same.
        if (keep != null && keep.inMinutes > 0) {
          final m = t.hour * 60 + t.minute + keep.inMinutes;
          _end = m < 24 * 60 ? TimeOfDay(hour: m ~/ 60, minute: m % 60) : null;
        }
      } else {
        _end = t;
      }
    });
  }

  Future<void> _pickInCharge() async {
    final team = AppScope.read(context).team;
    final people = team.people.values.where((w) => w.active).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final picked = await showAppSheet<String>(
      context,
      title: 'Who is in charge?',
      subtitle: 'They can change the event and its checklist.',
      builder: (sheet) => Column(
        children: [
          for (final w in people)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: WhoAvatar(who: w, size: 40),
              title: Text(team.isMe(w.userId) ? '${w.name} (you)' : w.name),
              subtitle: Text(w.role.label),
              trailing: w.userId == _inCharge
                  ? const Icon(Icons.check_rounded, color: AppColors.forest)
                  : null,
              onTap: () => Navigator.pop(sheet, w.userId),
            ),
        ],
      ),
    );
    if (picked != null) setState(() => _inCharge = picked);
  }

  void _addTask() {
    final t = _task.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _tasks.add(t);
      _task.clear();
    });
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_titleError != null || _timeError != null) {
      throw 'Check the name and the times above.';
    }
    if (_task.text.trim().isNotEmpty) _addTask();
    final base = widget.event;
    final e = HouseEvent(
      id: base?.id ?? '',
      title: _title.text.trim(),
      kind: _kind,
      startsAt: _allDay ? _day : _at(_start),
      endsAt: _allDay || _end == null ? null : _at(_end!),
      allDay: _allDay,
      place: _place.text.trim(),
      forCareTypes: _for,
      inCharge: _inCharge,
      guests: _guests.text.trim(),
      expectedGuests: int.tryParse(_count.text) ?? 0,
      sponsor: _sponsor.text.trim(),
      notes: _notes.text.trim(),
      status: base?.status ?? EventStatus.planned,
      statusNote: base?.statusNote ?? '',
      tasks: [
        for (final (i, t) in _tasks.indexed) EventTask(id: '', title: t, position: i),
      ],
    );
    final id = await AppScope.read(context).events.save(e);
    if (!mounted) return;
    Navigator.of(context).pop(id);
    showToast(eventLine(e),
        title: _new ? '${e.title} is on the calendar' : 'Event saved');
  }

  static String eventLine(HouseEvent e) =>
      '${Formatters.dayDate(e.startsAt)} · ${e.timeLabel}${e.place.isEmpty ? '' : ' · ${e.place}'}';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final who = app.team.who(_inCharge);
    final residents = app.auth.role.seesResidents
        ? app.store.items
            .where((r) => !r.hasLeft && (_for.isEmpty || _for.contains(r.careType)))
            .length
        : null;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        backgroundColor: AppColors.ivory,
        title: Text(_new ? 'Plan an event' : 'Change event'),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.ivory,
            border: Border(top: BorderSide(color: AppColors.hairline)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: AsyncButton(
                  key: const ValueKey('save-event'),
                  label: _new ? 'Put it on the calendar' : 'Save changes',
                  icon: Icons.event_available_rounded,
                  onPressed: _save,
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
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                if (_new) ...[
                  Text('START FROM', style: text.labelSmall),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final t in eventTemplates)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              avatar: Icon(t.icon,
                                  size: 18,
                                  color: _template == t
                                      ? AppColors.ivory
                                      : t.kind.accent),
                              label: Text(t.name),
                              selected: _template == t,
                              showCheckmark: false,
                              selectedColor: AppColors.forest,
                              backgroundColor: AppColors.surface,
                              labelStyle: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: _template == t
                                      ? AppColors.ivory
                                      : AppColors.charcoal),
                              side: const BorderSide(color: AppColors.hairline),
                              shape: const StadiumBorder(),
                              onSelected: (_) => setState(() => _use(t)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('Fills in the usual time, place and checklist — change anything.',
                      style: text.bodySmall),
                  const SizedBox(height: AppSpacing.lg),
                ],
                _Card(title: 'What', children: [
                  AppTextField(
                    key: const ValueKey('event-title'),
                    label: 'Name of the event',
                    required: true,
                    controller: _title,
                    hint: 'e.g. Onam celebration',
                    textCapitalization: TextCapitalization.sentences,
                    error: _tried ? _titleError : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const FieldLabel('Kind'),
                  const SizedBox(height: AppSpacing.xs),
                  ChoiceWrap<EventType>(
                    options: [
                      for (final k in EventType.values)
                        ChoiceOption(k, k.label, icon: k.icon)
                    ],
                    selected: {_kind},
                    onChanged: (s) => setState(() => _kind = s.first),
                  ),
                ]),
                _Card(title: 'When', children: [
                  _Tap(
                    icon: Icons.event_outlined,
                    label: 'Day',
                    value: '${Formatters.dayDate(_day)} ${_day.year}',
                    onTap: _pickDay,
                  ),
                  const SizedBox(height: 8),
                  SwitchRow(
                    title: 'All day',
                    value: _allDay,
                    onChanged: (v) => setState(() => _allDay = v),
                  ),
                  if (!_allDay) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _Tap(
                            icon: Icons.schedule_rounded,
                            label: 'Starts',
                            value: Formatters.timeOfDay(_start.hour, _start.minute),
                            onTap: () => _pickTime(true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Tap(
                            icon: Icons.schedule_outlined,
                            label: 'Ends',
                            value: _end == null
                                ? 'Not set'
                                : Formatters.timeOfDay(_end!.hour, _end!.minute),
                            onTap: () => _pickTime(false),
                            onClear: _end == null ? null : () => setState(() => _end = null),
                          ),
                        ),
                      ],
                    ),
                    if (_timeError case final e?)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(e,
                            style: text.bodySmall?.copyWith(color: AppColors.attention)),
                      ),
                  ],
                ]),
                _Card(title: 'Where', children: [
                  AppTextField(
                    label: 'Place',
                    controller: _place,
                    hint: 'Hall, room or outside address',
                    textCapitalization: TextCapitalization.words,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in eventPlaces)
                        ActionChip(
                          label: Text(p),
                          backgroundColor: _place.text == p ? AppColors.sage : AppColors.surface,
                          side: const BorderSide(color: AppColors.hairline),
                          shape: const StadiumBorder(),
                          onPressed: () => setState(() => _place.text = p),
                        ),
                    ],
                  ),
                ]),
                _More(
                  // Open when editing something that already uses these.
                  open: !_new &&
                      (_for.isNotEmpty ||
                          _inCharge != null ||
                          _guests.text.isNotEmpty ||
                          _sponsor.text.isNotEmpty),
                  children: [
                    _Card(title: 'Who', children: [
                      const FieldLabel('For which residents'),
                      const SizedBox(height: AppSpacing.xs),
                      ChoiceWrap<CareType?>(
                        multi: true,
                        options: [
                          const ChoiceOption(null, 'Everyone', icon: Icons.groups_outlined),
                          for (final c in CareType.values)
                            ChoiceOption(c, c.label, icon: c.icon),
                        ],
                        selected: _for.isEmpty ? {null} : {..._for},
                        onChanged: (s) => setState(() {
                          // "Everyone" clears the rest; picking a group clears "Everyone".
                          final added = s.difference(_for.isEmpty ? {null} : {..._for});
                          if (added.contains(null) || s.isEmpty) {
                            _for = {};
                          } else {
                            _for = s.whereType<CareType>().toSet();
                          }
                        }),
                      ),
                      if (residents != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('About $residents residents',
                              style: text.bodySmall?.copyWith(fontSize: 13)),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      const FieldLabel('Person in charge'),
                      const SizedBox(height: AppSpacing.xs),
                      _Tap(
                        icon: Icons.person_outline_rounded,
                        label: 'In charge',
                        value: who == null ? 'Choose someone' : who.name,
                        leading: who == null ? null : WhoAvatar(who: who, size: 28),
                        onTap: _pickInCharge,
                        onClear: _inCharge == null ? null : () => setState(() => _inCharge = null),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: AppTextField(
                              label: 'Guests from outside',
                              controller: _guests,
                              hint: 'e.g. St. Mary’s school, NSS unit',
                              textCapitalization: TextCapitalization.words,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppTextField(
                              label: 'How many',
                              controller: _count,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(5),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Sponsored by',
                        controller: _sponsor,
                        hint: 'Optional — shown with thanks',
                        textCapitalization: TextCapitalization.words,
                      ),
                    ]),
                    if (_new)
                      _Card(title: 'Checklist', children: [
                        Text('What needs doing before the day. Give each to someone after saving.',
                            style: text.bodySmall),
                        const SizedBox(height: 8),
                        for (final (i, t) in _tasks.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                const Icon(Icons.check_box_outline_blank_rounded,
                                    size: 20, color: AppColors.textSecondary),
                                const SizedBox(width: 10),
                                Expanded(child: Text(t, style: text.bodyMedium?.copyWith(color: AppColors.charcoal))),
                                IconButton(
                                  tooltip: 'Remove',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setState(() => _tasks.removeAt(i)),
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                ),
                              ],
                            ),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _task,
                                textCapitalization: TextCapitalization.sentences,
                                onSubmitted: (_) => _addTask(),
                                decoration: const InputDecoration(
                                    hintText: 'Add something to do'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              tooltip: 'Add',
                              onPressed: _addTask,
                              icon: const Icon(Icons.add_rounded),
                            ),
                          ],
                        ),
                      ]),
                  ],
                ),
                _Card(title: 'Notes', children: [
                  AppTextField(
                    label: 'Anything else',
                    controller: _notes,
                    maxLines: 4,
                    hint: 'Programme, dress code, what to bring…',
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "More details (optional)" — who it's for, who's in charge, guests and
/// the checklist. Closed by default so a simple event stays simple.
class _More extends StatelessWidget {
  const _More({required this.children, this.open = false});
  final List<Widget> children;
  final bool open;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: open,
            tilePadding: const EdgeInsets.fromLTRB(18, 6, 14, 6),
            childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
            shape: const RoundedRectangleBorder(),
            title: Text('More details', style: AppTypography.serif(20)),
            subtitle: Text('Optional — who it’s for, person in charge, guests, checklist',
                style: Theme.of(context).textTheme.bodySmall),
            children: children,
          ),
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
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

class _Tap extends StatelessWidget {
  const _Tap({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
    this.leading,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.ivory,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              leading ?? Icon(icon, size: 20, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.bodySmall?.copyWith(fontSize: 12)),
                    Text(value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600, color: AppColors.charcoal)),
                  ],
                ),
              ),
              if (onClear != null)
                IconButton(
                  tooltip: 'Clear',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 18),
                )
              else
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
