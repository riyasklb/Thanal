import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/pressable.dart';
import '../../data/assets/asset.dart';
import '../../state/app_scope.dart';

/// Admins and managers add and change assets, work on problems and log
/// servicing. Everyone else can look things up and report a problem.
bool canManageAssets(BuildContext context) =>
    AppScope.of(context).auth.role.managesRooms;

/// "₹1,500" from a number of rupees (paise dropped).
String rupees(num? v) => v == null ? '—' : Formatters.inr(v.round());

/// "12 Mar 2026".
String dayLabel(DateTime d) => '${d.day} ${Formatters.month(d)} ${d.year}';

/// "in 5 days", "today", "3 days late".
String serviceWhen(Asset a, [DateTime? now]) {
  final d = a.serviceInDays(now);
  if (d == null) return '';
  if (d == 0) return 'Service due today';
  if (d == 1) return 'Service due tomorrow';
  if (d < 0) return 'Service ${-d} day${d == -1 ? '' : 's'} late';
  if (d < 45) return 'Service in $d days';
  return 'Next service ${Formatters.shortDate(a.nextServiceOn!)} ${a.nextServiceOn!.year}';
}

Future<void> callNumber(String phone) async {
  if (phone.trim().isEmpty) return;
  try {
    await launchUrl(Uri.parse('tel:${phone.replaceAll(' ', '')}'));
  } catch (_) {}
}

/// Camera or gallery. Null when nothing was chosen.
Future<XFile?> pickAssetPhoto(BuildContext context, {bool canRemove = false, VoidCallback? onRemove}) async {
  final pick = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppColors.ivory,
    showDragHandle: true,
    builder: (s) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined, color: AppColors.forest),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(s, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: AppColors.forest),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(s, 'gallery'),
          ),
          if (canRemove)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.attention),
              title: const Text('Remove photo', style: TextStyle(color: AppColors.attention)),
              onTap: () => Navigator.pop(s, 'remove'),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (pick == null) return null;
  if (pick == 'remove') {
    onRemove?.call();
    return null;
  }
  try {
    return await ImagePicker().pickImage(
      source: pick == 'camera' ? ImageSource.camera : ImageSource.gallery,
      preferredCameraDevice: CameraDevice.rear,
      imageQuality: 82,
      maxWidth: 1400,
    );
  } catch (_) {
    return null; // camera or photos not available
  }
}

/// A photo full screen, pinch to zoom.
void viewAssetPhoto(BuildContext context, String url, String title) {
  Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black,
    pageBuilder: (_, _, _) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, style: const TextStyle(color: Colors.white)),
      ),
      body: Center(
        child: InteractiveViewer(maxScale: 5, child: NetImage(url, fit: BoxFit.contain)),
      ),
    ),
  ));
}

/// An icon for the thing itself where the name says what it is (a fan, an
/// AC, a cot…), else its category's icon.
IconData assetIcon(Asset a) {
  final n = a.name.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);
  if (has(['fan'])) return Icons.air_rounded;
  if (has(['air condition', ' ac', 'a/c']) || n == 'ac') return Icons.ac_unit_rounded;
  if (has(['purifier', 'water filter', ' ro'])) return Icons.water_drop_outlined;
  if (has(['washing', 'laundry'])) return Icons.local_laundry_service_outlined;
  if (has(['fridge', 'refrigerator', 'freezer'])) return Icons.kitchen_outlined;
  if (has(['tv', 'television'])) return Icons.tv_rounded;
  if (has(['laptop'])) return Icons.laptop_outlined;
  if (has(['computer', 'desktop', 'monitor'])) return Icons.computer_outlined;
  if (has(['printer', 'photocopier', 'xerox'])) return Icons.print_outlined;
  if (has(['projector'])) return Icons.videocam_outlined;
  if (has(['cctv', 'camera', 'dvr'])) return Icons.videocam_outlined;
  if (has(['extinguisher'])) return Icons.fire_extinguisher_outlined;
  if (has(['wheelchair'])) return Icons.accessible_rounded;
  if (has(['oxygen', 'nebuli', 'bp ', 'bp machine'])) return Icons.monitor_heart_outlined;
  if (has(['cot', 'bed', 'mattress'])) return Icons.bed_outlined;
  if (has(['chair', 'bench', 'sofa'])) return Icons.chair_outlined;
  if (has(['table', 'desk'])) return Icons.table_restaurant_outlined;
  if (has(['wardrobe', 'almirah', 'cupboard', 'shelf', 'rack'])) return Icons.door_sliding_outlined;
  if (has(['geyser', 'heater'])) return Icons.hot_tub_outlined;
  if (has(['inverter', 'ups', 'battery', 'generator'])) return Icons.battery_charging_full_rounded;
  if (has(['light', 'lamp'])) return Icons.lightbulb_outline_rounded;
  if (has(['phone'])) return Icons.phone_outlined;
  if (has(['speaker', 'mic', 'sound'])) return Icons.speaker_outlined;
  if (has(['stove', 'grinder', 'mixer', 'steamer', 'oven'])) return Icons.soup_kitchen_outlined;
  return a.category.icon;
}

/// The thing's photo, or its icon on its category's tint.
class AssetThumb extends StatelessWidget {
  const AssetThumb({super.key, required this.asset, this.size = 52, this.radius});

  final Asset asset;
  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final c = asset.category;
    final r = radius ?? size * 0.28;
    final icon = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(r)),
      child: Icon(assetIcon(asset), color: c.color, size: size * 0.48),
    );
    final url = asset.photoUrl;
    final body = url == null
        ? icon
        : ClipRRect(
            borderRadius: BorderRadius.circular(r),
            child: SizedBox(width: size, height: size, child: NetImage(url, fallback: icon)),
          );
    if (asset.disposed) {
      return Opacity(opacity: 0.5, child: body);
    }
    return body;
  }
}

/// Coloured pill with the condition.
class ConditionPill extends StatelessWidget {
  const ConditionPill(this.condition, {super.key, this.dense = false});

  final AssetCondition condition;
  final bool dense;

  @override
  Widget build(BuildContext context) => SoftPill(
        label: condition.label,
        icon: condition.icon,
        color: condition.color,
        background: condition.soft,
        dense: dense,
      );
}

class SoftPill extends StatelessWidget {
  const SoftPill({
    super.key,
    required this.label,
    required this.color,
    required this.background,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color color;
  final Color background;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color, fontSize: dense ? 11 : 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// One row in a list of assets.
class AssetRow extends StatelessWidget {
  const AssetRow({
    super.key,
    required this.asset,
    required this.onTap,
    this.selected = false,
    this.showWhere = true,
  });

  final Asset asset;
  final VoidCallback onTap;
  final bool selected;
  final bool showWhere;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final a = asset;
    final open = a.openIssues;
    final now = DateTime.now();
    final second = [
      if (showWhere && a.where.isNotEmpty) a.where,
      if (a.makeLine.isNotEmpty) a.makeLine,
      if (!showWhere || a.where.isEmpty) a.tag,
    ].join(' · ');

    return Pressable(
      onTap: onTap,
      pressedScale: 0.985,
      semanticLabel: '${a.name}, ${a.condition.label}${a.where.isEmpty ? '' : ', ${a.where}'}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? AppColors.sand.withValues(alpha: 0.75) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
              color: selected
                  ? AppColors.gold
                  : a.hasUrgent
                      ? AppColors.attention.withValues(alpha: 0.5)
                      : AppColors.hairline,
              width: selected ? 1.5 : 1),
        ),
        child: Row(
          children: [
            AssetThumb(asset: a),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(a.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                                fontSize: 15.5,
                                decoration: a.disposed ? TextDecoration.lineThrough : null)),
                      ),
                      if (a.quantity > 1) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.cream,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('×${a.quantity}',
                              style: AppTypography.figure(12, color: AppColors.textSecondary)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(second,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                  if (open.isNotEmpty || a.serviceDue(now)) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (open.isNotEmpty)
                          SoftPill(
                            dense: true,
                            icon: Icons.build_rounded,
                            label: open.length == 1
                                ? (a.hasUrgent ? 'Urgent problem' : '1 problem')
                                : '${open.length} problems',
                            color: a.hasUrgent ? AppColors.attention : AppColors.warning,
                            background: a.hasUrgent ? AppColors.attentionSoft : AppColors.warningSoft,
                          ),
                        if (a.serviceDue(now))
                          SoftPill(
                            dense: true,
                            icon: Icons.event_repeat_rounded,
                            label: serviceWhen(a, now),
                            color: a.serviceOverdue(now) ? AppColors.attention : AppColors.info,
                            background: a.serviceOverdue(now) ? AppColors.attentionSoft : AppColors.infoSoft,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (open.isEmpty && !a.serviceDue(now))
              _ConditionDot(a.condition)
            else
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class _ConditionDot extends StatelessWidget {
  const _ConditionDot(this.c);

  final AssetCondition c;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: c.label,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
          child: Icon(c.icon, size: 16, color: c.color),
        ),
      );
}

/// A problem, as a card: what, who reported it, how it's going.
class IssueCard extends StatelessWidget {
  const IssueCard({
    super.key,
    required this.issue,
    this.asset,
    this.onTap,
    this.trailing,
  });

  final AssetIssue issue;

  /// Shown when the card is in a list of problems across all assets.
  final Asset? asset;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final i = issue;
    final now = DateTime.now();
    final who = i.reportedName.trim().isEmpty
        ? 'Someone'
        : i.reportedName.trim().split(RegExp(r'\s+')).first;
    final tone = i.isOpen ? (i.urgency == IssueUrgency.urgent ? i.urgency : null) : null;
    final when = i.isOpen
        ? '$who · ${Formatters.ago(i.reportedAt, now: now)}'
        : '${i.status == IssueStatus.fixed ? 'Fixed' : 'Closed'} ${Formatters.ago(i.resolvedAt ?? i.reportedAt, now: now)}'
            '${i.cost != null && i.cost! > 0 ? ' · ${rupees(i.cost)}' : ''}';

    final leading = asset != null
        ? Stack(
            clipBehavior: Clip.none,
            children: [
              AssetThumb(asset: asset!, size: 46),
              Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: i.isOpen ? i.urgency.color : i.status.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surface, width: 2),
                  ),
                  child: Icon(i.status.icon, size: 11, color: Colors.white),
                ),
              ),
            ],
          )
        : Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: i.isOpen ? i.urgency.soft : i.status.soft,
              shape: BoxShape.circle,
            ),
            child: Icon(i.status.icon,
                size: 20, color: i.isOpen ? i.urgency.color : i.status.color),
          );

    final body = Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: tone != null ? tone.color.withValues(alpha: 0.45) : AppColors.hairline,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (asset != null) ...[
                  Text(asset!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(fontSize: 15)),
                  if (asset!.where.isNotEmpty)
                    Text(asset!.where,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(fontSize: 12)),
                  const SizedBox(height: 6),
                ],
                Text(i.problem,
                    maxLines: asset != null ? 2 : 4,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(
                        color: AppColors.charcoal,
                        fontWeight: asset != null ? FontWeight.w500 : FontWeight.w600,
                        height: 1.35)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SoftPill(
                        dense: true,
                        label: i.status.label,
                        color: i.status.color,
                        background: i.status.soft),
                    if (i.isOpen && i.urgency != IssueUrgency.normal)
                      SoftPill(
                          dense: true,
                          label: i.urgency.label,
                          color: i.urgency.color,
                          background: i.urgency.soft),
                    Text(when, style: text.bodySmall?.copyWith(fontSize: 12)),
                  ],
                ),
                if (i.isOpen && i.assignedTo.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.engineering_outlined, size: 15, color: AppColors.forest),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text('With ${i.assignedTo}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                                fontSize: 12, color: AppColors.forest, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ],
                if (!i.isOpen && i.resolvedNote.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(i.resolvedNote,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                ],
              ],
            ),
          ),
          if (i.photoUrl != null) ...[
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => viewAssetPhoto(context, i.photoUrl!, 'Problem photo'),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(width: 52, height: 52, child: NetImage(i.photoUrl!)),
              ),
            ),
          ],
          ?trailing,
        ],
      ),
    );
    if (onTap == null) return body;
    return Pressable(onTap: onTap, pressedScale: 0.985, child: body);
  }
}

/// One figure in the summary bar.
class SummaryItem {
  const SummaryItem({
    required this.value,
    required this.label,
    required this.color,
    this.alert = false,
    this.onTap,
    this.selected = false,
  });

  final String value;
  final String label;
  final Color color;

  /// Show the number in [color] (something needs doing).
  final bool alert;
  final VoidCallback? onTap;
  final bool selected;
}

/// The figures at the top of Assets, side by side in one calm card. Tap
/// one to narrow the list to it.
class AssetSummaryBar extends StatelessWidget {
  const AssetSummaryBar({super.key, required this.items});

  final List<SummaryItem> items;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var k = 0; k < items.length; k++) ...[
              if (k > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: VerticalDivider(width: 1, thickness: 1, color: AppColors.hairline),
                ),
              Expanded(child: _SummaryCell(item: items[k], text: text)),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({required this.item, required this.text});

  final SummaryItem item;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    final it = item;
    final cell = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: it.selected ? it.color.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(it.value,
              style: AppTypography.figure(22,
                  color: it.alert ? it.color : AppColors.charcoal, height: 1.1)),
          const SizedBox(height: 3),
          Text(it.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(
                  fontSize: 12,
                  color: it.selected ? it.color : AppColors.textSecondary,
                  fontWeight: it.selected ? FontWeight.w700 : FontWeight.w500)),
        ],
      ),
    );
    if (it.onTap == null) return cell;
    return Pressable(
      onTap: it.onTap,
      pressedScale: 0.96,
      semanticLabel: '${it.value} ${it.label}',
      child: cell,
    );
  }
}

/// Small grey heading inside a page.
class AssetSectionTitle extends StatelessWidget {
  const AssetSectionTitle(this.title, {super.key, this.count, this.trailing});

  final String title;
  final int? count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 22, AppSpacing.gutter, 10),
      child: Row(
        children: [
          Text(title, style: AppTypography.serif(19)),
          if (count != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                  color: AppColors.cream, borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Text('$count', style: AppTypography.figure(12.5, color: AppColors.textSecondary)),
            ),
          ],
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// Label + value, for the details grid.
class InfoTile extends StatelessWidget {
  const InfoTile({super.key, required this.label, required this.value, this.icon, this.valueColor, this.onTap});

  final String label;
  final String value;
  final IconData? icon;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final child = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: AppColors.muted),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(),
                    style: text.labelSmall?.copyWith(letterSpacing: 0.5, fontSize: 10.5)),
                const SizedBox(height: 2),
                Text(value,
                    style: text.bodyMedium?.copyWith(
                        color: valueColor ?? AppColors.charcoal, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          if (onTap != null) const Icon(Icons.call_rounded, size: 18, color: AppColors.forest),
        ],
      ),
    );
    if (onTap == null) return child;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: child);
  }
}
