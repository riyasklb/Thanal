import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/rooms/room.dart';
import '../../state/app_scope.dart';
import '../shared/page_header.dart';
import 'room_chooser.dart';
import 'room_detail.dart';
import 'room_form.dart';
import 'room_parts.dart';

enum _Show { all, free, full, closed, spaces }

/// Rooms & beds — how much space the house has, what is free, who sleeps
/// where. Floor by floor, the way staff think about the building.
class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  static Future<void> open(BuildContext context, {bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          settings: fromMenu ? menuRoute : null,
          builder: (_) => const Scaffold(
              backgroundColor: AppColors.ivory, body: RoomsScreen())));

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  _Show _show = _Show.all;
  String? _selected;
  bool _split = false;

  void _openRoom(String id) {
    if (_split) {
      setState(() => _selected = id);
    } else {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
              backgroundColor: AppColors.ivory, body: RoomDetail(roomId: id))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    _split = Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);
    if (!_split) return _listPane(context);

    final board = app.beds;
    if (_selected != null && board.use(_selected) == null) _selected = null;
    _selected ??= board.sleeping.firstOrNull?.room.id ?? board.uses.firstOrNull?.room.id;
    return SplitPane(
      list: _listPane(context),
      nested: true,
      detailKey: ValueKey(_selected ?? 'none'),
      detail: _selected == null
          ? const SplitPlaceholder(
              icon: Icons.bedroom_parent_outlined,
              title: 'Rooms & beds',
              message:
                  'Add the dormitories, rooms and halls floor by floor. Each room then shows its beds and who sleeps in them.',
            )
          : RoomDetail(roomId: _selected!),
    );
  }

  Widget _listPane(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final store = app.rooms;
    final board = app.beds;
    final canManage = app.auth.role.managesRooms;
    final bottom = MediaQuery.paddingOf(context).bottom;

    bool shown(RoomUse u) => switch (_show) {
          _Show.all => true,
          _Show.free => u.room.hasBeds && u.free > 0,
          _Show.full => u.room.hasBeds && !u.room.closed && u.free == 0,
          _Show.closed => u.room.closed,
          _Show.spaces => !u.room.hasBeds,
        };

    // Care area by care area (Senior Living, Children's Home…); in each,
    // sleeping rooms first. Common spaces come last.
    final byFloor = <String, List<RoomUse>>{};
    for (final u in board.uses.where(shown)) {
      (byFloor[_area(u.room)] ??= []).add(u);
    }
    int rank(String a) {
      final i = _areaOrder.indexOf(a);
      return i < 0 ? (a == _otherArea ? 98 : 50) : i;
    }
    final floors = byFloor.keys.toList()
      ..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : a.compareTo(b);
      });
    for (final list in byFloor.values) {
      list.sort((a, b) {
        if (a.room.hasBeds != b.room.hasBeds) return a.room.hasBeds ? -1 : 1;
        final k = a.room.kind.index.compareTo(b.room.kind.index);
        if (k != 0) return k;
        return _natural(a.room.label, b.room.label);
      });
    }

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: () async {
          await Future.wait([store.load(), app.store.refresh()]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: EdgeInsets.only(bottom: bottom + 120),
          children: [
            PageHeader(
              title: 'Rooms & beds',
              subtitle: !store.loaded
                  ? (store.error != null ? 'Couldn’t load the rooms' : 'Loading…')
                  : board.isEmpty
                      ? 'Set up the building'
                      : '${board.sleeping.length} ${board.sleeping.length == 1 ? 'room' : 'rooms'} with beds'
                          '${board.uses.length > board.sleeping.length ? ' · ${board.uses.length - board.sleeping.length} other spaces' : ''}',
              trailing: canManage
                  ? IconButton(
                      key: const ValueKey('add-rooms'),
                      tooltip: 'Add rooms',
                      onPressed: () => _addMenu(context),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cream,
                        minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
                      ),
                      icon: const Icon(Icons.add_home_work_outlined, color: AppColors.forest),
                    )
                  : null,
            ),
            if (store.error != null && !store.loaded)
              EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Couldn’t load the rooms',
                message: store.error!,
                actionLabel: 'Try again',
                onAction: store.load,
              )
            else if (store.loaded && board.isEmpty)
              EmptyState(
                icon: Icons.bedroom_parent_outlined,
                title: 'Set up the building',
                message: canManage
                    ? 'Add each floor’s dormitories, rooms and care room with their number of beds. '
                        'Halls, the doctor’s room and the nursing station can go in too. '
                        'Several dormitories can be added at once.'
                    : 'A manager will add the rooms and beds here.',
                actionLabel: canManage ? 'Add rooms' : null,
                onAction: canManage ? () => _addMenu(context) : null,
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: BedsSummaryCard(board: board),
              ),
              if (board.needsBed.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: _NeedsBedCard(count: board.needsBed.length),
                ),
              SizedBox(
                height: 60,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  children: [
                    for (final (s, label) in [
                      (_Show.all, 'All'),
                      (_Show.free, 'Free beds'),
                      (_Show.full, 'Full'),
                      (_Show.closed, 'Closed'),
                      (_Show.spaces, 'Halls & other'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _show == s,
                          onSelected: (_) => setState(() => _show = s),
                          showCheckmark: false,
                          selectedColor: AppColors.forest,
                          labelStyle: text.labelLarge?.copyWith(
                              color: _show == s ? AppColors.ivory : AppColors.charcoal),
                          backgroundColor: AppColors.surface,
                          side: BorderSide(
                              color: _show == s ? AppColors.forest : AppColors.hairline),
                          shape: const StadiumBorder(),
                        ),
                      ),
                  ],
                ),
              ),
              if (floors.isEmpty)
                const EmptyState(
                  compact: true,
                  icon: Icons.filter_alt_off_outlined,
                  title: 'Nothing here',
                  message: 'No rooms match this filter.',
                ),
              for (final f in floors) ...[
                _FloorHeader(area: f, uses: byFloor[f]!),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: Column(
                    children: [
                      for (final (i, u) in byFloor[f]!.indexed) ...[
                        if (i > 0)
                          const Divider(height: 1, indent: 72, color: AppColors.hairline),
                        SelectedRow(
                          selected: _split && _selected == u.room.id,
                          child: RoomRow(
                            inArea: true,
                            use: u,
                            selected: _split && _selected == u.room.id,
                            onTap: () => _openRoom(u.room.id),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  void _addMenu(BuildContext context) => showAppSheet<void>(
        context,
        title: 'Add rooms',
        subtitle: 'One at a time, or a whole floor’s dormitories at once',
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OptionCard(
              key: const ValueKey('add-several'),
              title: 'Several rooms',
              subtitle: 'e.g. First floor: Dormitory 1–3, 40 beds each',
              icon: Icons.dashboard_customize_outlined,
              tint: AppColors.sage,
              accent: AppColors.forest,
              selected: false,
              horizontal: true,
              onTap: () {
                Navigator.pop(sheet);
                showAddRoomsSheet(context);
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            OptionCard(
              key: const ValueKey('add-one'),
              title: 'One room or space',
              subtitle: 'Care room, a hall, the doctor’s room, nursing station…',
              icon: Icons.add_home_outlined,
              tint: AppColors.sand,
              accent: AppColors.goldDeep,
              selected: false,
              horizontal: true,
              onTap: () {
                Navigator.pop(sheet);
                showRoomForm(context);
              },
            ),
          ],
        ),
      );
}

/// "Dormitory 2" before "Dormitory 10".
int _natural(String a, String b) {
  final re = RegExp(r'(\d+)|(\D+)');
  final x = re.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final y = re.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < x.length && i < y.length; i++) {
    final nx = int.tryParse(x[i]), ny = int.tryParse(y[i]);
    final c = nx != null && ny != null ? nx.compareTo(ny) : x[i].compareTo(y[i]);
    if (c != 0) return c;
  }
  return x.length.compareTo(y.length);
}

const _otherArea = 'Other rooms';

/// The order care areas are listed in; anything else after them.
const _areaOrder = [
  'Senior Living',
  'Palliative Care',
  'Differently-Abled Care',
  'Children’s Home',
  "Children's Home",
  'Recovery Centre',
  'Women’s Shelter',
  "Women's Shelter",
  'Common Spaces',
];

String _area(Room r) => r.block.trim().isEmpty ? _otherArea : r.block.trim();

class _FloorHeader extends StatelessWidget {
  const _FloorHeader({required this.area, required this.uses});
  final String area;
  final List<RoomUse> uses;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final sleeping = uses.where((u) => u.room.hasBeds);
    final beds = sleeping.fold(0, (s, u) => s + u.beds);
    final free = sleeping.fold(0, (s, u) => s + u.free);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
      child: Row(
        children: [
          Icon(_areaIcon(area, uses), size: 18, color: AppColors.goldDeep),
          const SizedBox(width: 8),
          Text(area.toUpperCase(),
              style: text.labelMedium?.copyWith(
                  letterSpacing: 1.2,
                  color: AppColors.goldDeep,
                  fontWeight: FontWeight.w800)),
          const Spacer(),
          if (beds > 0)
            Text('$free free of $beds',
                style: text.labelMedium?.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

/// "3 people need a bed" — residents without a room (new, returned, or
/// from before rooms were set up).
class _NeedsBedCard extends StatelessWidget {
  const _NeedsBedCard({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: const ValueKey('needs-bed'),
      onTap: () => _showNeedsBed(context),
      semanticLabel: '$count ${count == 1 ? 'person needs' : 'people need'} a bed',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.warningSoft,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          children: [
            const Icon(Icons.hotel_outlined, color: AppColors.warning),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                  '$count ${count == 1 ? 'person has' : 'people have'} no bed yet',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            Text('Choose', style: text.labelLarge?.copyWith(color: AppColors.warning)),
            const Icon(Icons.chevron_right_rounded, color: AppColors.warning),
          ],
        ),
      ),
    );
  }
}

void _showNeedsBed(BuildContext context) => showAppSheet<void>(
      context,
      title: 'No bed yet',
      subtitle: 'New, back after leaving, or from before rooms were set up',
      builder: (sheet) {
        final app = AppScope.of(sheet);
        final text = Theme.of(sheet).textTheme;
        final canMove = app.auth.role.movesResidents;
        final list = app.beds.needsBed;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (list.isEmpty) Text('Everyone has a bed now.', style: text.bodyMedium),
            for (final r in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ResidentAvatar(resident: r, size: 42),
                title: Text(r.displayName, style: text.titleSmall),
                subtitle: Text(
                    [r.careType.singular, r.gender, if (r.room.isNotEmpty) 'was ${r.room}']
                        .join(' · '),
                    style: text.bodySmall),
                trailing: canMove
                    ? FilledButton.tonal(
                        onPressed: () => showMoveSheet(context, r),
                        child: const Text('Choose bed'),
                      )
                    : null,
              ),
          ],
        );
      },
    );

/// An icon for a care area: from its name, else from who its rooms are for.
IconData _areaIcon(String area, List<RoomUse> uses) {
  final a = area.toLowerCase();
  if (a.contains('senior') || a.contains('elder')) return Icons.elderly_outlined;
  if (a.contains('child')) return Icons.child_care_outlined;
  if (a.contains('palliative')) return Icons.healing_outlined;
  if (a.contains('abled') || a.contains('special') || a.contains('disab')) return Icons.accessible_outlined;
  if (a.contains('recovery')) return Icons.self_improvement_outlined;
  if (a.contains('women')) return Icons.woman_outlined;
  if (a.contains('common') || a.contains('hall')) return Icons.groups_2_outlined;
  for (final u in uses) {
    if (u.room.careTypes.isNotEmpty) return u.room.careTypes.first.icon;
  }
  return Icons.meeting_room_outlined;
}
