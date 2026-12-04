import 'package:flutter/material.dart';

import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../core/widgets/toast.dart';
import '../../data/models.dart';
import '../../data/rooms/room.dart';
import '../../state/app_scope.dart';
import '../assets/room_assets.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/widgets/profile_parts.dart';
import '../shared/page_header.dart';
import 'room_chooser.dart';
import 'room_form.dart';
import 'room_parts.dart';

/// One room: its beds as a map (who is in each, which are free), the
/// people in it, and — for managers — change, close or open it.
class RoomDetail extends StatelessWidget {
  const RoomDetail({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final role = app.auth.role;
    final use = app.beds.use(roomId);
    if (use == null) {
      return const SplitPlaceholder(
        icon: Icons.meeting_room_outlined,
        title: 'Room not found',
        message: 'It may have been removed. Choose another room on the left.',
      );
    }
    final r = use.room;
    final bottom = MediaQuery.paddingOf(context).bottom;

    Future<void> setClosed(bool closed) async {
      try {
        await app.rooms.setClosed(r, closed, closed ? r.closedReason : '');
        showToast(closed ? 'No new people will be put here.' : 'It can take new people again.',
            title: closed ? '${r.name} closed' : '${r.name} open',
            tone: closed ? ToastTone.info : ToastTone.success);
      } catch (e) {
        showToast('$e', title: 'Couldn’t change it', tone: ToastTone.error);
      }
    }

    void onBed(int bed, Resident? who) {
      if (who != null) {
        ResidentProfileScreen.open(context, who.id);
      } else if (r.closed) {
        showToast('Open the room first to put someone here.',
            title: '${r.name} is closed', tone: ToastTone.info);
      } else if (role.movesResidents) {
        showFillBedSheet(context, use, bed);
      }
    }

    // Its own Material: list rows show their ripple inside the tablet panel.
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.only(bottom: bottom + 40),
        children: [
          PageHeader(
            title: r.label,
            subtitle: roomSummary(r),
            trailing: role.managesRooms
                ? IconButton(
                    key: const ValueKey('edit-room'),
                    tooltip: 'Change room',
                    onPressed: () => showRoomForm(context, existing: r),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.cream,
                      minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
                    ),
                    icon: const Icon(Icons.edit_outlined, color: AppColors.forest),
                  )
                : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Tag(label: r.kind.label, icon: r.kind.icon, color: AppColors.forest,
                    background: AppColors.sage),
                if (r.hasBeds && r.forWho != RoomFor.any)
                  Tag(label: r.forWho.label, icon: r.forWho.icon),
                if (r.hasBeds)
                  for (final t in r.careTypes)
                    Tag(label: t.label, icon: t.icon, color: t.accent, background: t.tint),
                for (final f in r.features) Tag(label: f),
              ],
            ),
          ),
          if (r.closed)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.block_rounded, color: AppColors.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                          'Closed${r.closedReason.isNotEmpty ? ' · ${r.closedReason}' : ''}. '
                          'No new people; those here stay.',
                          style: text.bodyMedium?.copyWith(color: AppColors.charcoal)),
                    ),
                    if (role.managesRooms)
                      TextButton(
                          onPressed: () => setClosed(false), child: const Text('Open')),
                  ],
                ),
              ),
            ),
          if (r.hasBeds) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  _Stat(n: use.inUse - use.away, label: 'Sleeping here', color: BedColors.used),
                  const SizedBox(width: 8),
                  _Stat(n: use.away, label: 'Kept · away', color: BedColors.away),
                  const SizedBox(width: 8),
                  _Stat(
                      n: use.empty,
                      label: r.closed ? 'Empty (closed)' : 'Free',
                      color: r.closed ? BedColors.closed : BedColors.free),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Row(
                children: [
                  Text('Beds', style: AppTypography.serif(20)),
                  const Spacer(),
                  if (!r.closed && role.movesResidents && use.free > 0)
                    Text('Tap a free bed to fill it',
                        style: text.bodySmall?.copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: BedGrid(use: use, onBed: onBed),
            ),
            if (use.people.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 6),
                child: Text('Who sleeps here', style: AppTypography.serif(20)),
              ),
              for (final p in use.people)
                ListTile(
                  key: ValueKey('occupant-${p.id}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  onTap: () => ResidentProfileScreen.open(context, p.id),
                  leading: ResidentAvatar(resident: p, size: 44),
                  title: Text(p.displayName,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      [
                        if (p.bedNo != null && r.beds > 1) 'Bed ${p.bedNo}',
                        '${p.age} yrs',
                        p.careType.singular,
                      ].join(' · '),
                      style: text.bodySmall),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (p.status != ResidentStatus.present)
                        Tag(label: p.status.label, color: p.status.color,
                            background: p.status.background),
                      if (role.movesResidents)
                        IconButton(
                          tooltip: 'Move ${p.firstName}',
                          onPressed: () => showMoveSheet(context, p),
                          icon: const Icon(Icons.swap_horiz_rounded, color: AppColors.forest),
                        ),
                    ],
                  ),
                ),
            ],
          ] else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Row(
                children: [
                  IconBadge(
                      icon: r.kind.icon,
                      background: AppColors.cream,
                      foreground: AppColors.forest),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                        r.kind.seated && r.seats != null
                            ? 'Seats ${r.seats} people. Not counted in the beds.'
                            : 'No beds here — part of the building, not counted in the beds.',
                        style: text.bodyMedium),
                  ),
                ],
              ),
            ),
          if (r.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Text(r.notes, style: text.bodyMedium),
            ),
          RoomAssets(roomId: r.id),
          if (role.managesRooms && r.hasBeds && !r.closed)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: OutlinedButton.icon(
                onPressed: () => _askClose(context, r),
                icon: const Icon(Icons.block_rounded),
                label: const Text('Close for now (no new people)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: AppColors.hairline),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }

  Future<void> _askClose(BuildContext context, Room r) async {
    final rooms = AppScope.read(context).rooms;
    final why = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Close ${r.name}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('No one new will be put here. People already here stay.'),
            const SizedBox(height: 12),
            TextField(
              controller: why,
              decoration: const InputDecoration(
                  labelText: 'Why (optional)', hintText: 'Painting, leak…'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Close room')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await rooms.setClosed(r, true, why.text.trim());
      showToast('No new people will be put here.', title: '${r.name} closed', tone: ToastTone.info);
    } catch (e) {
      showToast('$e', title: 'Couldn’t close it', tone: ToastTone.error);
    }
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.n, required this.label, required this.color});
  final int n;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$n', style: AppTypography.serif(26, color: color, height: 1.1)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}
