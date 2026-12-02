import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models.dart';
import '../../data/rooms/room.dart';
import '../../state/app_scope.dart';
import '../residents/widgets/profile_parts.dart';
import 'room_chooser.dart' show showMoveSheet;
import 'room_detail.dart';
import 'room_parts.dart' show BedGrid;

/// "Room & bed" on a resident's profile: where they sleep, who shares the
/// room, and — for the care team — Give a bed / Move to another room.
class ResidentRoomSection extends StatelessWidget {
  const ResidentRoomSection({super.key, required this.resident});

  final Resident resident;

  /// Small rooms show their bed map; big dormitories just the bed number.
  static const _mapUpTo = 12;

  void _openRoom(BuildContext context, String roomId) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
              backgroundColor: AppColors.ivory,
              body: RoomDetail(roomId: roomId))));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final canMove = app.auth.role.movesResidents;
    final r = resident;
    final use = app.beds.use(r.roomId);
    final room = use?.room;

    // ----------------------------------------------------------- Left
    if (r.hasLeft) {
      return ProfileSection(
        title: 'Room & bed',
        child: SoftEmpty(
          icon: Icons.bed_outlined,
          text: r.room.trim().isEmpty
              ? 'No longer living here.'
              : 'Last stayed in ${r.room}. The bed was freed when they left.',
        ),
      );
    }

    // ------------------------------------------------------ No bed yet
    if (r.roomId == null || use == null || room == null) {
      return ProfileSection(
        title: 'Room & bed',
        child: InfoCard(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.bed_outlined,
                      color: AppColors.warning),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No bed yet',
                          style: text.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                          canMove
                              ? 'Choose a room with a free bed for ${r.firstName}.'
                              : 'The care team will give ${r.firstName} a bed.',
                          style: text.bodySmall?.copyWith(fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
            if (canMove) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('resident-give-bed'),
                  onPressed: () => showMoveSheet(context, r),
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.forest,
                      minimumSize: const Size.fromHeight(AppSpacing.minTouch)),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Give a bed'),
                ),
              ),
            ],
          ],
        ),
      );
    }

    // ------------------------------------------------------- Has a bed
    final others = [
      for (final p in use.people)
        if (p.id != r.id) p
    ];
    final away = r.status != ResidentStatus.present;
    final where = [
      floorLabel(room.floor),
      if (room.beds > 1 && r.bedNo != null) 'Bed ${r.bedNo} of ${room.beds}',
      if (room.beds == 1) 'Single room',
    ].join(' · ');
    final sharing = others.isEmpty
        ? (room.beds > 1 ? 'No one else in this room right now' : null)
        : others.length <= 3
            ? 'With ${others.map((p) => p.firstName).join(', ')}'
            : 'With ${others.take(2).map((p) => p.firstName).join(', ')} '
                'and ${others.length - 2} others';

    return ProfileSection(
      title: 'Room & bed',
      child: InfoCard(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.sage,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(room.kind.icon, color: AppColors.forest),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(room.label,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Text(where,
                        style: text.bodySmall?.copyWith(fontSize: 12.5)),
                    if (sharing != null)
                      Text(sharing,
                          style: text.bodySmall?.copyWith(
                              fontSize: 12.5, color: AppColors.charcoal)),
                  ],
                ),
              ),
            ],
          ),
          if (away || room.closed) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.infoSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                  [
                    if (away)
                      'Bed kept for ${r.firstName} while away — no one else is put in it.',
                    if (room.closed)
                      'This room is closed${room.closedReason.isEmpty ? '' : ' (${room.closedReason})'} — no one new is moved in.',
                  ].join(' '),
                  style: text.bodySmall
                      ?.copyWith(color: AppColors.info, fontSize: 12.5)),
            ),
          ],
          if (room.beds > 1 && room.beds <= _mapUpTo) ...[
            const SizedBox(height: 12),
            BedGrid(use: use, selected: r.bedNo),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canMove)
                FilledButton.icon(
                  key: const ValueKey('resident-move-room'),
                  onPressed: () => showMoveSheet(context, r),
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.forest,
                      minimumSize: const Size(0, AppSpacing.minTouch)),
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: const Text('Move to another room'),
                ),
              OutlinedButton.icon(
                key: const ValueKey('resident-open-room'),
                onPressed: () => _openRoom(context, room.id),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.forest,
                    minimumSize: const Size(0, AppSpacing.minTouch)),
                icon: const Icon(Icons.meeting_room_outlined),
                label: const Text('See the room'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
