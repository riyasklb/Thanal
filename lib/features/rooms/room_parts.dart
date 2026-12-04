import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/icon_badge.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models.dart';
import '../../data/rooms/room.dart';

/// Colours for a bed: someone here, held while they are away, free.
abstract final class BedColors {
  static const used = AppColors.forest;
  static const usedSoft = AppColors.sage;
  static const away = AppColors.info;
  static const awaySoft = AppColors.infoSoft;
  static const free = AppColors.success;
  static const freeSoft = AppColors.successSoft;
  static const closed = AppColors.muted;
}

/// "3 free" / "Full" / "Closed" / "Doctor’s room".
class RoomStatusPill extends StatelessWidget {
  const RoomStatusPill(this.use, {super.key, this.big = false});

  final RoomUse use;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final r = use.room;
    final (String label, Color fg, Color bg) = !r.hasBeds
        ? (
            r.kind.seated && r.seats != null ? '${r.seats} seats' : r.kind.label,
            AppColors.textSecondary,
            AppColors.cream
          )
        : r.closed
            ? ('Closed', AppColors.warning, AppColors.warningSoft)
            : use.free == 0
                ? ('Full', AppColors.textSecondary, AppColors.neutralSoft)
                : (
                    use.free == 1 ? '1 bed free' : '${use.free} beds free',
                    BedColors.free,
                    BedColors.freeSoft
                  );
    return Container(
      padding: EdgeInsets.symmetric(horizontal: big ? 12 : 9, vertical: big ? 6 : 4),
      decoration: BoxDecoration(
          color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: big ? 13.5 : 12)),
    );
  }
}

/// Thin bar: in use (green), held for someone away (blue), empty.
class FillBar extends StatelessWidget {
  const FillBar(this.use, {super.key, this.height = 6});

  final RoomUse use;
  final double height;

  @override
  Widget build(BuildContext context) {
    final beds = use.beds;
    if (beds == 0) return const SizedBox.shrink();
    final here = use.inUse - use.away;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            if (here > 0)
              Expanded(flex: here, child: const ColoredBox(color: BedColors.used, child: SizedBox.expand())),
            if (use.away > 0)
              Expanded(
                  flex: use.away, child: const ColoredBox(color: BedColors.away, child: SizedBox.expand())),
            if (use.empty > 0)
              Expanded(
                flex: use.empty,
                child: ColoredBox(
                    color: use.room.closed
                        ? AppColors.neutralSoft
                        : AppColors.hairline,
                    child: const SizedBox.expand()),
              ),
          ],
        ),
      ),
    );
  }
}

/// Where a room is and who it is for: "First floor · Men · Elders".
String roomSubtitle(Room r) => [
      floorLabel(r.floor),
      if (r.hasBeds) ...[
        if (r.forWho != RoomFor.any) r.forWho.label,
        if (r.careTypes.isNotEmpty) r.careLabel,
        '${r.beds} ${r.beds == 1 ? 'bed' : 'beds'}',
      ] else
        r.kind.label,
    ].join(' · ');

/// One room in a list.
class RoomRow extends StatelessWidget {
  const RoomRow({
    super.key,
    required this.use,
    required this.onTap,
    this.selected = false,
    this.inArea = false,
  });

  final RoomUse use;
  final VoidCallback onTap;
  final bool selected;

  /// Listed under its care area's heading: show just the room's own name.
  final bool inArea;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = use.room;
    return Pressable(
      key: ValueKey('room-${r.id}'),
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel:
          '${r.label}. ${roomSubtitle(r)}. ${r.hasBeds ? '${use.inUse} of ${r.beds} beds in use' : ''}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
        child: Row(
          children: [
            IconBadge(
              icon: r.kind.icon,
              size: 44,
              iconSize: 21,
              background: selected
                  ? AppColors.forest
                  : r.hasBeds
                      ? AppColors.sage
                      : AppColors.cream,
              foreground: selected
                  ? AppColors.sun
                  : r.hasBeds
                      ? AppColors.forest
                      : AppColors.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(inArea && r.name.trim().isNotEmpty ? r.name : r.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(roomSubtitle(r),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                  if (r.hasBeds) ...[
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Expanded(child: FillBar(use)),
                        const SizedBox(width: 8),
                        Text('${use.inUse}/${r.beds}',
                            style: text.labelSmall?.copyWith(
                                color: AppColors.textSecondary,
                                fontFeatures: const [FontFeature.tabularFigures()])),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            RoomStatusPill(use),
          ],
        ),
      ),
    );
  }
}

/// The big numbers: beds free now, in use, held for people who are away.
class BedsSummaryCard extends StatelessWidget {
  const BedsSummaryCard({super.key, required this.board});

  final BedBoard board;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final b = board;
    final here = b.inUse - b.away;
    final total = b.beds + b.closedBeds;
    Widget stat(String n, String label, Color dot) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(n,
                  style: AppTypography.serif(24, color: AppColors.ivory, height: 1.1)),
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                            color: AppColors.ivory.withValues(alpha: 0.82),
                            fontSize: 12.5)),
                  ),
                ],
              ),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: AppColors.greenGradient,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        boxShadow: const [
          BoxShadow(color: Color(0x261E3D34), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${b.free}',
                  key: const ValueKey('beds-free'),
                  style: AppTypography.figure(52, color: AppColors.sun, height: 1)),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.free == 1 ? 'bed free now' : 'beds free now',
                          style: text.titleMedium?.copyWith(
                              color: AppColors.ivory, fontWeight: FontWeight.w700)),
                      Text(
                          total == 0
                              ? 'No rooms added yet'
                              : '$total beds in ${b.sleeping.length} ${b.sleeping.length == 1 ? 'room' : 'rooms'}'
                                  '${b.closedBeds > 0 ? ' · ${b.closedBeds} closed' : ''}',
                          style: text.bodySmall?.copyWith(
                              color: AppColors.ivory.withValues(alpha: 0.75))),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    if (here > 0)
                      Expanded(flex: here, child: const ColoredBox(color: AppColors.goldLight, child: SizedBox.expand())),
                    if (b.away > 0)
                      Expanded(flex: b.away, child: const ColoredBox(color: Color(0xFF8FB8D8), child: SizedBox.expand())),
                    if (b.free > 0)
                      Expanded(flex: b.free, child: const ColoredBox(color: Color(0xFF7FC79A), child: SizedBox.expand())),
                    if (total - b.inUse - b.free > 0)
                      Expanded(
                          flex: total - b.inUse - b.free,
                          child: ColoredBox(
                              color: AppColors.ivory.withValues(alpha: 0.18),
                              child: const SizedBox.expand())),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                stat('$here', 'Sleeping here', AppColors.goldLight),
                stat('${b.away}', 'Bed kept · away', const Color(0xFF8FB8D8)),
                stat('${b.free}', 'Free', const Color(0xFF7FC79A)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Every bed in a room as a numbered tile — who is in it, or free.
class BedGrid extends StatelessWidget {
  const BedGrid({super.key, required this.use, this.onBed, this.selected});

  final RoomUse use;

  /// Tapped a bed: the person in it, or null for a free bed.
  final void Function(int bed, Resident? who)? onBed;

  /// Highlight one bed (choosing a bed).
  final int? selected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(builder: (context, c) {
      // About 96 px a tile: 3 on a narrow phone, 6–8 on a tablet.
      final cols = (c.maxWidth / 104).floor().clamp(3, 10);
      const gap = 8.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var b = 1; b <= use.beds; b++)
            _BedTile(
              width: w,
              bed: b,
              who: use.at(b),
              closed: use.room.closed,
              selected: selected == b,
              text: text,
              onTap: onBed == null ? null : () => onBed!(b, use.at(b)),
            ),
        ],
      );
    });
  }
}

class _BedTile extends StatelessWidget {
  const _BedTile({
    required this.width,
    required this.bed,
    required this.who,
    required this.closed,
    required this.selected,
    required this.text,
    this.onTap,
  });

  final double width;
  final int bed;
  final Resident? who;
  final bool closed;
  final bool selected;
  final TextTheme text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = who;
    final away = r != null && r.status != ResidentStatus.present;
    final Color bg = selected
        ? AppColors.forest
        : r == null
            ? (closed ? AppColors.neutralSoft : AppColors.surface)
            : away
                ? BedColors.awaySoft
                : BedColors.usedSoft;
    final Color fg = selected
        ? AppColors.ivory
        : r == null
            ? (closed ? BedColors.closed : BedColors.free)
            : away
                ? BedColors.away
                : BedColors.used;
    final line = r == null
        ? (closed ? 'Closed' : 'Free')
        : r.firstName;
    return Pressable(
      key: ValueKey('bed-$bed'),
      onTap: onTap,
      pressedScale: 0.95,
      semanticLabel: 'Bed $bed, ${r == null ? line : '${r.displayName}${away ? ', ${r.status.label}' : ''}'}',
      child: Container(
        width: width,
        height: 68,
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected
                ? AppColors.forest
                : r == null && !closed
                    ? BedColors.free.withValues(alpha: 0.45)
                    : Colors.transparent,
            width: r == null && !closed && !selected ? 1.2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('$bed',
                    style: text.titleSmall?.copyWith(
                        color: fg, fontWeight: FontWeight.w800, height: 1)),
                const Spacer(),
                Icon(
                    r == null
                        ? (closed ? Icons.block_rounded : Icons.add_rounded)
                        : away
                            ? (r.status == ResidentStatus.hospital
                                ? Icons.local_hospital_outlined
                                : Icons.luggage_outlined)
                            : Icons.bed_rounded,
                    size: 16,
                    color: fg.withValues(alpha: 0.8)),
              ],
            ),
            const Spacer(),
            Text(line,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                    color: fg,
                    fontWeight: r == null ? FontWeight.w600 : FontWeight.w700,
                    fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}
