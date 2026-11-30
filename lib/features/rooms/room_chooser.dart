import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../core/widgets/toast.dart';
import '../../data/models.dart';
import '../../data/rooms/room.dart';
import '../../state/app_scope.dart';
import 'room_parts.dart';

/// Rooms with free beds for someone — best match first — and, for the
/// chosen room, its beds to pick from. Used at admission and when moving.
class RoomChooser extends StatefulWidget {
  const RoomChooser({
    super.key,
    required this.board,
    required this.gender,
    required this.careType,
    required this.roomId,
    required this.bed,
    required this.onPick,
    this.exceptRoomId,
  });

  final BedBoard board;
  final String? gender;
  final CareType? careType;
  final String? roomId;
  final int? bed;
  final void Function(RoomUse use, int bed) onPick;

  /// Their current room (moving): only offered if it has another free bed.
  final String? exceptRoomId;

  @override
  State<RoomChooser> createState() => _RoomChooserState();
}

class _RoomChooserState extends State<RoomChooser> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final choices =
        widget.board.choicesFor(gender: widget.gender, careType: widget.careType);
    final best = [
      for (final u in choices)
        if (BedBoard.goodMatch(u.room, gender: widget.gender, careType: widget.careType)) u
    ];
    final others = [for (final u in choices) if (!best.contains(u)) u];
    final shownBest = _all ? best : best.take(5).toList();
    final hidden = best.length - shownBest.length + (_all ? 0 : others.length);

    if (choices.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.warningSoft,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          children: [
            const Icon(Icons.bed_outlined, color: AppColors.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.board.sleeping.isEmpty
                    ? 'No rooms are set up yet. A manager can add the dormitories in Rooms & beds.'
                    : 'No free bed${widget.gender == null ? '' : ' for ${widget.gender == 'Female' ? 'women' : widget.gender == 'Male' ? 'men' : 'them'}'} right now. Every open room is full.',
                style: text.bodyMedium?.copyWith(color: AppColors.charcoal),
              ),
            ),
          ],
        ),
      );
    }

    Widget item(RoomUse u, {bool match = true}) {
      final on = u.room.id == widget.roomId;
      final bedNow = on ? widget.bed : null;
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: on ? AppColors.card : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
                color: on ? AppColors.forest : AppColors.hairline, width: on ? 1.6 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Pressable(
                key: ValueKey('choose-room-${u.room.id}'),
                onTap: () {
                  final b = u.firstFreeBed;
                  if (b != null) widget.onPick(u, b);
                },
                pressedScale: 0.985,
                semanticLabel:
                    '${u.room.label}, ${u.free} beds free${match ? '' : ', not the usual room for them'}',
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(
                    children: [
                      Icon(on ? Icons.check_circle_rounded : u.room.kind.icon,
                          color: on ? AppColors.forest : AppColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(u.room.label,
                                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                            Text(
                              [
                                floorLabel(u.room.floor),
                                if (u.room.forWho != RoomFor.any) u.room.forWho.label,
                                if (u.room.careTypes.isNotEmpty) u.room.careLabel,
                                ...u.room.features.take(2),
                              ].join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      RoomStatusPill(u),
                    ],
                  ),
                ),
              ),
              if (on) ...[
                const Divider(height: 1, color: AppColors.hairline),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bed ${bedNow ?? '—'} · tap a free bed to change',
                          style: text.labelMedium?.copyWith(color: AppColors.textSecondary)),
                      const SizedBox(height: 8),
                      BedGrid(
                        use: u,
                        selected: bedNow,
                        onBed: (b, who) {
                          if (who == null) widget.onPick(u, b);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // The chosen room stays visible even if it would be folded away.
    final chosen = choices.where((u) => u.room.id == widget.roomId).firstOrNull;
    final showChosenExtra = chosen != null &&
        !shownBest.contains(chosen) &&
        !(_all && others.contains(chosen));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showChosenExtra) item(chosen, match: best.contains(chosen)),
        for (final u in shownBest) item(u),
        if (_all && others.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text('Other rooms with space', style: text.labelLarge),
          const SizedBox(height: 2),
          Text('Not marked for this care type — fine if the team agrees.',
              style: text.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          for (final u in others) item(u, match: false),
        ],
        if (hidden > 0)
          TextButton.icon(
            onPressed: () => setState(() => _all = true),
            icon: const Icon(Icons.expand_more_rounded),
            label: Text('Show $hidden more ${hidden == 1 ? 'room' : 'rooms'}'),
          ),
      ],
    );
  }
}

// ==================================================================== move

const _reasons = [
  'Needs ground floor',
  'Closer to the nurses',
  'Asked to move',
  'Room being repaired',
  'Getting along better',
];

/// Give [resident] a bed, or move them to another room / bed.
Future<void> showMoveSheet(BuildContext context, Resident resident) =>
    showAppSheet<void>(
      context,
      title: resident.roomId == null
          ? 'A bed for ${resident.firstName}'
          : 'Move ${resident.firstName}',
      subtitle: resident.roomId == null
          ? 'Rooms with free beds, best match first'
          : 'Now in ${resident.room}',
      builder: (_) => _MoveForm(resident: resident),
    );

class _MoveForm extends StatefulWidget {
  const _MoveForm({required this.resident});
  final Resident resident;

  @override
  State<_MoveForm> createState() => _MoveFormState();
}

class _MoveFormState extends State<_MoveForm> {
  RoomUse? _use;
  int? _bed;
  String? _reason;
  final _other = TextEditingController();

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final u = _use;
    if (u == null || _bed == null) throw 'Choose a room first.';
    final r = widget.resident;
    final why = [?_reason, if (_other.text.trim().isNotEmpty) _other.text.trim()].join(' · ');
    final label = await AppScope.read(context).rooms.move(r, u.room, bed: _bed, reason: why);
    if (mounted) Navigator.pop(context);
    showToast(label,
        title: r.roomId == null ? '${r.firstName} has a bed' : '${r.firstName} moved');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final r = widget.resident;
    final moving = r.roomId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoomChooser(
          board: app.beds,
          gender: r.gender,
          careType: r.careType,
          roomId: _use?.room.id,
          bed: _bed,
          exceptRoomId: r.roomId,
          onPick: (u, b) => setState(() {
            _use = u;
            _bed = b;
          }),
        ),
        if (moving) ...[
          const SizedBox(height: AppSpacing.lg),
          const FieldLabel('Why the move'),
          const SizedBox(height: AppSpacing.xs),
          ChoiceWrap<String>(
            options: [for (final x in _reasons) ChoiceOption(x, x)],
            selected: {?_reason},
            onChanged: (s) => setState(() => _reason = s.first),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(label: 'Note (optional)', controller: _other),
        ],
        const SizedBox(height: AppSpacing.xl),
        AsyncButton(
          label: _use == null
              ? 'Choose a room'
              : '${moving ? 'Move to' : 'Give'} ${_use!.room.bedLabel(_bed)}',
          icon: Icons.bed_rounded,
          onPressed: _use == null ? null : _go,
        ),
      ],
    );
  }
}

// ======================================================= put someone here

/// A free bed was tapped: who goes in it? People without a bed first.
Future<void> showFillBedSheet(BuildContext context, RoomUse use, int bed) =>
    showAppSheet<void>(
      context,
      title: 'Who sleeps in bed $bed?',
      subtitle: use.room.label,
      builder: (_) => _FillBed(use: use, bed: bed),
    );

class _FillBed extends StatefulWidget {
  const _FillBed({required this.use, required this.bed});
  final RoomUse use;
  final int bed;

  @override
  State<_FillBed> createState() => _FillBedState();
}

class _FillBedState extends State<_FillBed> {
  String _q = '';

  Future<void> _put(Resident r) async {
    final rooms = AppScope.read(context).rooms;
    try {
      final label = await rooms.move(r, widget.use.room, bed: widget.bed);
      if (mounted) Navigator.pop(context);
      showToast(label, title: r.roomId == null ? '${r.firstName} has a bed' : '${r.firstName} moved');
    } catch (e) {
      showToast('$e', title: 'Couldn’t do that', tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final room = widget.use.room;
    bool fits(Resident r) => room.forWho.takes(r.gender);
    final q = _q.trim().toLowerCase();
    bool hit(Resident r) =>
        q.isEmpty || r.displayName.toLowerCase().contains(q) || r.id.toLowerCase().contains(q);
    final waiting = [for (final r in app.beds.needsBed) if (fits(r) && hit(r)) r];
    final others = q.isEmpty
        ? const <Resident>[]
        : [
            for (final r in app.residents)
              if (r.roomId != null && r.roomId != room.id && fits(r) && hit(r)) r
          ];

    Widget row(Resident r) => ListTile(
          key: ValueKey('fill-${r.id}'),
          contentPadding: EdgeInsets.zero,
          leading: ResidentAvatar(resident: r, size: 42),
          title: Text(r.displayName, style: text.titleSmall),
          subtitle: Text(
              r.roomId == null
                  ? '${r.careType.singular} · no bed yet'
                  : 'Now in ${r.room}',
              style: text.bodySmall),
          trailing: FilledButton.tonal(
            onPressed: () => _put(r),
            child: Text(r.roomId == null ? 'Give bed' : 'Move here'),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'Find someone',
          hint: 'Name or register number',
          prefixIcon: Icons.search_rounded,
          onChanged: (v) => setState(() => _q = v),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(waiting.isEmpty ? 'Everyone has a bed' : 'Waiting for a bed',
            style: text.labelLarge),
        if (waiting.isEmpty && q.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Search above to move someone from another room.',
                style: text.bodySmall),
          ),
        for (final r in waiting) row(r),
        if (others.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Move from another room', style: text.labelLarge),
          for (final r in others.take(12)) row(r),
        ],
      ],
    );
  }
}
