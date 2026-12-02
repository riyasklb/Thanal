import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/monogram_avatar.dart';
import '../../../core/widgets/throttled_network_image.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/auth/account.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../residents/resident_profile_screen.dart';
import '../../staff/staff_parts.dart' show contactStaff;
import 'activity_kinds.dart';

String clock(DateTime t) => Formatters.timeOfDay(t.hour, t.minute);

const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
  'Sunday'
];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December'
];

/// "Wednesday 2 December 2026"
String longDay(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';

/// Who did it: their own photo when they have a login, else initials on
/// their role's colour.
class ActorAvatar extends StatelessWidget {
  const ActorAvatar({super.key, required this.entry, this.size = 24});
  final ActivityEntry entry;
  final double size;

  @override
  Widget build(BuildContext context) {
    final m = AppScope.of(context).team.byId(entry.actorId);
    final role = entry.actorRole;
    return MonogramAvatar(
      name: entry.actorName,
      size: size,
      background: role?.tint ?? AppColors.cream,
      foreground: role?.accent ?? AppColors.charcoal,
      image: m?.photoUrl == null ? null : ThrottledNetworkImage(m!.photoUrl!),
    );
  }
}

/// Coloured icon for an area.
class AreaIcon extends StatelessWidget {
  const AreaIcon(this.area, {super.key, this.size = 36});
  final ActivityArea area;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: area.tint, shape: BoxShape.circle),
        child: Icon(area.icon, size: size * 0.5, color: area.accent),
      );
}

class SensitiveTag extends StatelessWidget {
  const SensitiveTag(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.attentionSoft,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label.toUpperCase(),
            style: const TextStyle(
                fontSize: 9.5,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w800,
                color: AppColors.attention)),
      );
}

/// One entry on the timeline: time · rail with the area's dot · what.
class ActivityRow extends StatelessWidget {
  const ActivityRow({
    super.key,
    required this.entry,
    required this.onTap,
    this.first = false,
    this.last = false,
  });

  final ActivityEntry entry;
  final VoidCallback onTap;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final e = entry;
    final area = ActivityArea.of(e);
    final tag = sensitiveTag(e);
    return InkWell(
      key: ValueKey('activity-${e.id ?? e.at.microsecondsSinceEpoch}'),
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ------------------------------------------------- time
            SizedBox(
              width: 76,
              child: Padding(
                padding: const EdgeInsets.only(top: 16, left: 14),
                child: Text(clock(e.at),
                    style: text.labelMedium?.copyWith(
                        color: AppColors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()])),
              ),
            ),
            // ------------------------------------------------- rail
            SizedBox(
              width: 40,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  if (!(first && last))
                  Positioned(
                    top: first ? 22 : 0,
                    bottom: last ? null : 0,
                    height: last ? 22 : null,
                    child: Container(width: 2, color: AppColors.hairline),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.surface, width: 3),
                      ),
                      child: AreaIcon(area, size: 30),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // ------------------------------------------------- what
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(e.action,
                            style: text.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        if (tag != null) SensitiveTag(tag),
                      ],
                    ),
                    if (e.detail.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(e.detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(
                              color: AppColors.charcoal, fontSize: 14)),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        ActorAvatar(entry: e, size: 22),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                              [
                                e.actorName,
                                if (e.actorRole != null) e.actorRole!.label,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(fontSize: 12.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Everything about one entry, and where to go from it.
Future<void> showActivityDetail(
  BuildContext context,
  ActivityEntry e, {
  required void Function(String actorKey) onPerson,
  required void Function(ActivityArea area) onArea,
}) {
  final area = ActivityArea.of(e);
  return showAppSheet<void>(
    context,
    title: e.action,
    subtitle: area.label,
    builder: (sheet) {
      final text = Theme.of(sheet).textTheme;
      final app = AppScope.read(sheet);
      final member = app.team.byId(e.actorId);
      final isMe = e.actorId != null && e.actorId == app.team.myId;
      final related = _relatedResidents(app.residents, e.detail);
      final tag = sensitiveTag(e);
      final now = DateTime.now();

      Widget row(IconData icon, String label, Widget value) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: AppColors.goldDeep),
                const SizedBox(width: 12),
                SizedBox(
                  width: 70,
                  child: Text(label,
                      style: text.bodySmall?.copyWith(fontSize: 13)),
                ),
                Expanded(child: value),
              ],
            ),
          );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tag != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.attentionSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.flag_outlined,
                      size: 18, color: AppColors.attention),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        tag == 'Access'
                            ? 'Changes who can get into Thanal — worth a look.'
                            : tag == 'Removed'
                                ? 'Something was taken away — worth a look.'
                                : 'Worth a look.',
                        style: text.labelLarge
                            ?.copyWith(color: AppColors.attention)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (e.detail.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.hairline),
              ),
              child: SelectableText(e.detail,
                  style: text.bodyLarge?.copyWith(
                      color: AppColors.charcoal, height: 1.4)),
            ),
          const SizedBox(height: 6),
          row(
              Icons.schedule_rounded,
              'When',
              Text(
                  '${longDay(e.at)}\n${clock(e.at)} · ${Formatters.ago(e.at, now: now)}',
                  style: text.labelLarge?.copyWith(height: 1.4))),
          const Divider(height: 1),
          row(
            Icons.person_outline_rounded,
            'Who',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ActorAvatar(entry: e, size: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isMe ? '${e.actorName} (you)' : e.actorName,
                              style: text.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                          if (e.actorRole != null)
                            Text(e.actorRole!.label,
                                style: text.bodySmall
                                    ?.copyWith(fontSize: 12.5)),
                        ],
                      ),
                    ),
                    if (member != null && !isMe)
                      IconButton(
                        tooltip: 'Call ${member.callName}',
                        onPressed: () => contactStaff(sheet, member.phone),
                        style: IconButton.styleFrom(
                            backgroundColor: AppColors.cream),
                        icon: const Icon(Icons.call_outlined,
                            color: AppColors.forest),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  key: const ValueKey('activity-by-person'),
                  onPressed: () {
                    Navigator.pop(sheet);
                    onPerson(e.actorId ?? e.actorName);
                  },
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.forest,
                      padding: EdgeInsets.zero),
                  icon: const Icon(Icons.filter_list_rounded, size: 18),
                  label: Text('Everything ${e.actorName.split(' ').first} did'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          row(
            area.icon,
            'Area',
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('activity-by-area'),
                onPressed: () {
                  Navigator.pop(sheet);
                  onArea(area);
                },
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.forest,
                    padding: EdgeInsets.zero),
                icon: const Icon(Icons.filter_list_rounded, size: 18),
                label: Text('All ${area.label.toLowerCase()}'),
              ),
            ),
          ),
          if (related.isNotEmpty) ...[
            const Divider(height: 1),
            row(
              Icons.link_rounded,
              'About',
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in related)
                    ActionChip(
                      key: ValueKey('activity-open-${r.id}'),
                      avatar: const Icon(Icons.open_in_new_rounded,
                          size: 16, color: AppColors.forest),
                      label: Text(r.displayName),
                      backgroundColor: AppColors.sage,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      onPressed: () {
                        Navigator.pop(sheet);
                        ResidentProfileScreen.open(context, r.id);
                      },
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(
                        text:
                            '${longDay(e.at)} ${clock(e.at)} — ${e.actorName}'
                            '${e.actorRole == null ? '' : ' (${e.actorRole!.label})'}'
                            ' — ${e.action}${e.detail.isEmpty ? '' : ': ${e.detail}'}'));
                    showToast('Copied — paste it anywhere.');
                  },
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.charcoal,
                      minimumSize: const Size.fromHeight(48)),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copy'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
              'Entries in the activity log can’t be changed or deleted — not even by the Super Admin.',
              style: text.bodySmall?.copyWith(fontSize: 12)),
        ],
      );
    },
  );
}

/// Residents named in an entry's detail ("Thankamma → Ward 1 · Bed 4").
List<Resident> _relatedResidents(List<Resident> all, String detail) {
  final d = detail.toLowerCase();
  if (d.isEmpty) return const [];
  final out = <Resident>[];
  for (final r in all) {
    final full = r.fullName.trim().toLowerCase();
    final shown = r.displayName.trim().toLowerCase();
    if ((full.length >= 3 && d.contains(full)) ||
        (shown.length >= 3 && d.contains(shown))) {
      out.add(r);
    }
    if (out.length == 3) break;
  }
  return out;
}

// =================================================================== glance

/// A white card with a serif title, for the "at a glance" panel.
class GlanceCard extends StatelessWidget {
  const GlanceCard(
      {super.key, required this.title, this.subtitle, required this.child});
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: const BorderSide(color: AppColors.hairline),
      ),
      child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.serif(19)),
          if (subtitle != null)
            Text(subtitle!, style: text.bodySmall?.copyWith(fontSize: 12.5)),
          const SizedBox(height: 12),
          child,
        ],
      ),
      ),
    );
  }
}

/// Actions per hour of the day, 6 AM to midnight (earlier hours fold into
/// the first bar so nothing is lost).
class HourBars extends StatelessWidget {
  const HourBars({super.key, required this.entries});
  final List<ActivityEntry> entries;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final counts = List<int>.filled(18, 0); // 6..23
    for (final e in entries) {
      final h = e.at.hour;
      counts[(h < 6 ? 6 : h) - 6]++;
    }
    final top = counts.fold(0, (m, c) => c > m ? c : m);
    final peak = top == 0 ? null : counts.indexOf(top) + 6;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 84,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < counts.length; i++)
                Expanded(
                  child: Tooltip(
                    message:
                        '${Formatters.timeOfDay(i + 6, 0)} · ${counts[i]} action${counts[i] == 1 ? '' : 's'}',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        height: top == 0
                            ? 3
                            : 3 + 78 * counts[i] / top,
                        decoration: BoxDecoration(
                          color: i + 6 == peak
                              ? AppColors.gold
                              : counts[i] == 0
                                  ? AppColors.hairline
                                  : AppColors.forest.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final l in ['6 AM', '12 PM', '6 PM', '11 PM'])
              Text(l, style: text.bodySmall?.copyWith(fontSize: 11)),
          ],
        ),
        if (peak != null) ...[
          const SizedBox(height: 8),
          Text(
              'Busiest around ${Formatters.timeOfDay(peak, 0)} · $top action${top == 1 ? '' : 's'}',
              style: text.labelMedium?.copyWith(color: AppColors.goldDeep)),
        ],
      ],
    );
  }
}

/// Label · bar · count, tappable.
class CountBar extends StatelessWidget {
  const CountBar({
    super.key,
    required this.leading,
    required this.label,
    required this.count,
    required this.max,
    required this.color,
    this.subtitle,
    this.selected = false,
    this.onTap,
  });

  final Widget leading;
  final String label;
  final String? subtitle;
  final int count;
  final int max;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: selected ? AppColors.sand : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelLarge?.copyWith(fontSize: 13.5)),
                        ),
                        Text('$count',
                            style: text.labelLarge?.copyWith(
                                fontWeight: FontWeight.w800, color: color)),
                      ],
                    ),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: text.bodySmall?.copyWith(fontSize: 11.5)),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: max == 0 ? 0 : count / max,
                        minHeight: 5,
                        backgroundColor: AppColors.cream,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
