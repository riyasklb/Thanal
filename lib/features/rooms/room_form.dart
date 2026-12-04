import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/toast.dart';
import '../../data/models.dart';
import '../../data/rooms/room.dart';
import '../../state/app_scope.dart';

const _sleeping = [RoomKind.dormitory, RoomKind.room, RoomKind.careRoom];
const _other = [
  RoomKind.consultation,
  RoomKind.nursingStation,
  RoomKind.activityHall,
  RoomKind.programHall,
  RoomKind.other,
];
const _floors = [0, 1, 2, 3, 4, -1];

String _short(int f) => switch (f) {
      -1 => 'Basement',
      0 => 'Ground',
      1 => 'First',
      2 => 'Second',
      3 => 'Third',
      _ => 'Floor $f',
    };

/// Add one room / dormitory / hall, or change one.
Future<void> showRoomForm(BuildContext context, {Room? existing, int? floor}) =>
    showAppSheet<void>(
      context,
      title: existing == null ? 'Add a room' : 'Change ${existing.name}',
      subtitle: existing == null
          ? 'A dormitory, room or care room with beds — or a hall, the doctor’s room, the nursing station'
          : roomSummary(existing),
      builder: (_) => _RoomForm(existing: existing, floor: floor),
    );

/// Several rooms in one go, numbered: "Dormitory 1 … Dormitory 3, 40 beds each".
Future<void> showAddRoomsSheet(BuildContext context, {int? floor}) =>
    showAppSheet<void>(
      context,
      title: 'Add several rooms',
      subtitle: 'Same kind, same floor, numbered one after another',
      builder: (_) => _BulkForm(floor: floor),
    );

String roomSummary(Room r) => [
      floorLabel(r.floor),
      r.kind.label,
      if (r.hasBeds) '${r.beds} ${r.beds == 1 ? 'bed' : 'beds'}',
      if (r.kind.seated && r.seats != null) '${r.seats} seats',
    ].join(' · ');

// ================================================================= one room

class _RoomForm extends StatefulWidget {
  const _RoomForm({this.existing, this.floor});
  final Room? existing;
  final int? floor;

  @override
  State<_RoomForm> createState() => _RoomFormState();
}

class _RoomFormState extends State<_RoomForm> {
  late final Room? e = widget.existing;
  late RoomKind _kind = e?.kind ?? RoomKind.dormitory;
  late int? _floor = e?.floor ?? widget.floor ?? 0;
  late final _block = TextEditingController(text: e?.block);
  late final _name = TextEditingController(text: e?.name);
  late int _beds = e == null || e!.beds == 0 ? 10 : e!.beds;
  late final _seats = TextEditingController(text: e?.seats?.toString());
  late RoomFor _for = e?.forWho ?? RoomFor.any;
  late Set<CareType> _care = {...?e?.careTypes};
  late Set<String> _features = {...?e?.features};
  late final _notes = TextEditingController(text: e?.notes);
  late bool _closed = e?.closed ?? false;
  late final _closedWhy = TextEditingController(text: e?.closedReason);
  bool _tried = false;

  @override
  void dispose() {
    for (final c in [_block, _name, _seats, _notes, _closedWhy]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _hintName => switch (_kind) {
        RoomKind.dormitory => 'Men’s Hall A',
        RoomKind.room => 'Twin Room 1',
        RoomKind.careRoom => 'Women’s Care Room',
        RoomKind.consultation => 'Doctor’s room',
        RoomKind.nursingStation => 'Nursing station',
        RoomKind.activityHall => 'Activity hall',
        RoomKind.programHall => 'Program hall',
        RoomKind.other => 'Store room',
      };

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_name.text.trim().isEmpty) throw 'Give the room a name, e.g. $_hintName.';
    final seats = int.tryParse(_seats.text.trim());
    final room = Room(
      id: e?.id ?? '',
      block: _block.text,
      name: _name.text,
      floor: _floor,
      kind: _kind,
      beds: _kind.hasBeds ? _beds : 0,
      seats: _kind.seated ? seats : null,
      forWho: _for,
      careTypes: _care,
      features: [for (final f in roomFeatures) if (_features.contains(f)) f],
      closed: _closed,
      closedReason: _closedWhy.text,
      notes: _notes.text,
    );
    final saved = await AppScope.read(context).rooms.save(room);
    if (mounted) Navigator.pop(context);
    showToast(
        e == null
            ? '${saved.label}${saved.hasBeds ? ' · ${saved.beds} beds' : ''}'
            : saved.label,
        title: e == null ? 'Room added' : 'Room saved');
  }

  Future<void> _remove() async {
    final rooms = AppScope.read(context).rooms;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Remove ${e!.name}?'),
        content: const Text(
            'Only rooms with nobody in them can be removed. To stop new admissions for a while, close the room instead.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep')),
          TextButton(
              onPressed: () => Navigator.pop(d, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.attention),
              child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await rooms.delete(e!);
      if (mounted) Navigator.pop(context);
      showToast(e!.label, title: 'Room removed', tone: ToastTone.info);
    } catch (err) {
      showToast('$err', title: 'Couldn’t remove it', tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final blocks = AppScope.of(context).rooms.blocks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('What kind of space?', required: true),
        const SizedBox(height: AppSpacing.xs),
        Text('With beds', style: text.labelMedium),
        const SizedBox(height: 6),
        ChoiceWrap<RoomKind>(
          options: [for (final k in _sleeping) ChoiceOption(k, k.label, icon: k.icon)],
          selected: {_kind},
          onChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('Without beds', style: text.labelMedium),
        const SizedBox(height: 6),
        ChoiceWrap<RoomKind>(
          options: [for (final k in _other) ChoiceOption(k, k.label, icon: k.icon)],
          selected: {_kind},
          onChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: AppSpacing.lg),
        FloorPicker(value: _floor, onChanged: (f) => setState(() => _floor = f)),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: 'Name',
          required: true,
          hint: _hintName,
          controller: _name,
          textCapitalization: TextCapitalization.words,
          error: _tried && _name.text.trim().isEmpty ? 'Enter a name' : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.md),
        BlockField(controller: _block, blocks: blocks),
        if (_kind.hasBeds) ...[
          const SizedBox(height: AppSpacing.lg),
          BedsStepper(value: _beds, onChanged: (v) => setState(() => _beds = v)),
          const SizedBox(height: AppSpacing.lg),
          ForPicker(value: _for, onChanged: (v) => setState(() => _for = v)),
          const SizedBox(height: AppSpacing.lg),
          CareTypePicker(value: _care, onChanged: (v) => setState(() => _care = v)),
          const SizedBox(height: AppSpacing.lg),
          const FieldLabel('Good to know'),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<String>(
            multi: true,
            options: [for (final f in roomFeatures) ChoiceOption(f, f)],
            selected: _features,
            onChanged: (s) => setState(() => _features = s),
          ),
        ],
        if (_kind.seated) ...[
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: 'Seats',
            hint: '500',
            controller: _seats,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: 'Notes',
          hint: 'Anything staff should know',
          controller: _notes,
          maxLines: 2,
        ),
        if (e != null && _kind.hasBeds) ...[
          const SizedBox(height: AppSpacing.md),
          SwitchRow(
            title: 'Closed for now',
            subtitle: 'No new people (repairs, kept free…). People there stay.',
            value: _closed,
            onChanged: (v) => setState(() => _closed = v),
          ),
          if (_closed) ...[
            const SizedBox(height: AppSpacing.xs),
            AppTextField(label: 'Why', hint: 'Painting', controller: _closedWhy),
          ],
        ],
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: e == null ? 'Add room' : 'Save',
          icon: Icons.check_rounded,
          onPressed: _save,
        ),
        if (e != null) ...[
          const SizedBox(height: AppSpacing.xs),
          TextButton.icon(
            onPressed: _remove,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Remove this room'),
            style: TextButton.styleFrom(foregroundColor: AppColors.attention),
          ),
        ],
      ],
    );
  }
}

// ============================================================ several rooms

class _BulkForm extends StatefulWidget {
  const _BulkForm({this.floor});
  final int? floor;

  @override
  State<_BulkForm> createState() => _BulkFormState();
}

class _BulkFormState extends State<_BulkForm> {
  RoomKind _kind = RoomKind.dormitory;
  late int? _floor = widget.floor ?? 1;
  final _block = TextEditingController();
  final _prefix = TextEditingController(text: 'Dormitory');
  int _from = 1;
  int _count = 3;
  int _beds = 40;
  RoomFor _for = RoomFor.any;
  Set<CareType> _care = {};

  @override
  void dispose() {
    _block.dispose();
    _prefix.dispose();
    super.dispose();
  }

  List<String> get _names => [
        for (var i = 0; i < _count; i++) '${_prefix.text.trim()} ${_from + i}'
      ];

  Future<void> _save() async {
    if (_prefix.text.trim().isEmpty) throw 'Enter what to call them, e.g. Dormitory.';
    final list = [
      for (final n in _names)
        Room(
          block: _block.text,
          name: n,
          floor: _floor,
          kind: _kind,
          beds: _beds,
          forWho: _for,
          careTypes: _care,
        )
    ];
    await AppScope.read(context).rooms.addMany(list);
    if (mounted) Navigator.pop(context);
    showToast('${list.length} rooms · ${list.length * _beds} beds on the ${floorLabel(_floor).toLowerCase()}',
        title: 'Rooms added');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final blocks = AppScope.of(context).rooms.blocks;
    final names = _names;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Kind', required: true),
        const SizedBox(height: AppSpacing.xs),
        ChoiceWrap<RoomKind>(
          options: [for (final k in _sleeping) ChoiceOption(k, k.label, icon: k.icon)],
          selected: {_kind},
          onChanged: (s) => setState(() {
            final was = _kind;
            _kind = s.first;
            if (_prefix.text.trim() == was.label) _prefix.text = _kind.label;
            if (_kind == RoomKind.room && _beds == 40) _beds = 4;
          }),
        ),
        const SizedBox(height: AppSpacing.lg),
        FloorPicker(value: _floor, onChanged: (f) => setState(() => _floor = f)),
        const SizedBox(height: AppSpacing.lg),
        BlockField(controller: _block, blocks: blocks),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: AppTextField(
                label: 'Call them',
                required: true,
                controller: _prefix,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 2,
              child: NumberStepper(
                  label: 'Starting at',
                  value: _from,
                  min: 1,
                  max: 999,
                  onChanged: (v) => setState(() => _from = v)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        NumberStepper(
            label: 'How many rooms',
            value: _count,
            min: 1,
            max: 30,
            onChanged: (v) => setState(() => _count = v)),
        const SizedBox(height: AppSpacing.lg),
        BedsStepper(
            value: _beds,
            label: 'Beds in each',
            onChanged: (v) => setState(() => _beds = v)),
        const SizedBox(height: AppSpacing.lg),
        ForPicker(value: _for, onChanged: (v) => setState(() => _for = v)),
        const SizedBox(height: AppSpacing.lg),
        CareTypePicker(value: _care, onChanged: (v) => setState(() => _care = v)),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.sage,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Row(
            children: [
              const Icon(Icons.checklist_rounded, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${names.length == 1 ? names.first : '${names.first} to ${names.last}'}'
                  ' · ${floorLabel(_floor)}\n${names.length * _beds} beds in all',
                  style: text.bodyMedium?.copyWith(
                      color: AppColors.forest, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: 'Add ${names.length} ${names.length == 1 ? 'room' : 'rooms'}',
          icon: Icons.add_rounded,
          onPressed: _save,
        ),
      ],
    );
  }
}

// ================================================================== fields

class FloorPicker extends StatelessWidget {
  const FloorPicker({super.key, required this.value, required this.onChanged});
  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Floor', required: true),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<int>(
            options: [for (final f in _floors) ChoiceOption(f, _short(f))],
            selected: {?value},
            onChanged: (s) => onChanged(s.first),
          ),
        ],
      );
}

/// Optional building / wing, with the ones already used one tap away.
class BlockField extends StatefulWidget {
  const BlockField({super.key, required this.controller, required this.blocks});
  final TextEditingController controller;
  final List<String> blocks;

  @override
  State<BlockField> createState() => _BlockFieldState();
}

class _BlockFieldState extends State<BlockField> {
  /// Care areas named so anyone understands them at a glance.
  static const _standard = [
    'Senior Living',
    'Children’s Home',
    'Palliative Care',
    'Differently-Abled Care',
    'Recovery Centre',
    'Women’s Shelter',
    'Common Spaces',
  ];

  List<String> get _options =>
      {...widget.blocks, ..._standard}.toList();

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Care area',
            hint: 'e.g. Senior Living, Children’s Home',
            controller: widget.controller,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          ...[
            const SizedBox(height: AppSpacing.xs),
            ChoiceWrap<String>(
              options: [for (final b in _options) ChoiceOption(b, b)],
              selected: {
                if (_options.contains(widget.controller.text.trim()))
                  widget.controller.text.trim()
              },
              onChanged: (s) => setState(() => widget.controller.text = s.first),
            ),
          ],
        ],
      );
}

class ForPicker extends StatelessWidget {
  const ForPicker({super.key, required this.value, required this.onChanged});
  final RoomFor value;
  final ValueChanged<RoomFor> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Who sleeps here', required: true),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<RoomFor>(
            options: [for (final f in RoomFor.values) ChoiceOption(f, f.label, icon: f.icon)],
            selected: {value},
            onChanged: (s) => onChanged(s.first),
          ),
        ],
      );
}

class CareTypePicker extends StatelessWidget {
  const CareTypePicker({super.key, required this.value, required this.onChanged});
  final Set<CareType> value;
  final ValueChanged<Set<CareType>> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('For which residents'),
          const SizedBox(height: 2),
          Text(value.isEmpty ? 'None chosen = any care type' : 'Offered first for these',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<CareType>(
            multi: true,
            options: [for (final t in CareType.values) ChoiceOption(t, t.label, icon: t.icon)],
            selected: value,
            onChanged: onChanged,
          ),
        ],
      );
}

/// − 40 + with quick picks; big enough for gloved / hurried fingers.
class BedsStepper extends StatelessWidget {
  const BedsStepper(
      {super.key, required this.value, required this.onChanged, this.label = 'Beds'});
  final int value;
  final ValueChanged<int> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NumberStepper(
              label: label, value: value, min: 1, max: 200, onChanged: onChanged),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<int>(
            options: [for (final n in const [1, 2, 4, 6, 10, 20, 40]) ChoiceOption(n, '$n')],
            selected: {value},
            onChanged: (s) => onChanged(s.first),
          ),
        ],
      );
}

class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 999,
  });
  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  Future<void> _type(BuildContext context) async {
    final c = TextEditingController(text: '$value');
    final v = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(label),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onSubmitted: (s) => Navigator.pop(d, int.tryParse(s)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(d, int.tryParse(c.text)),
              child: const Text('OK')),
        ],
      ),
    );
    if (v != null) onChanged(v.clamp(min, max));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget btn(IconData i, int to, String tip) => IconButton(
          tooltip: tip,
          onPressed: to < min || to > max ? null : () => onChanged(to),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.cream,
            minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
          ),
          icon: Icon(i, color: AppColors.forest),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            btn(Icons.remove_rounded, value - 1, 'Fewer'),
            Expanded(
              child: InkWell(
                onTap: () => _type(context),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('$value',
                      textAlign: TextAlign.center,
                      style: text.headlineSmall?.copyWith(
                          color: AppColors.forest, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
            btn(Icons.add_rounded, value + 1, 'More'),
          ],
        ),
      ],
    );
  }
}
