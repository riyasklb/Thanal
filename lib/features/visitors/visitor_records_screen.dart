import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../data/insights/insights.dart';
import '../../state/app_scope.dart';
import '../donors/donor_profile_screen.dart';
import '../residents/resident_profile_screen.dart';
import '../residents/widgets/profile_parts.dart';
import '../shared/insight_card.dart';
import '../shared/page_header.dart';

enum _Filter { all, family, guests, donors, regulars, here }

/// Every person or group who has come to the house — all time — with a
/// written summary and their full visit history. Family visiting a
/// resident and guests at the gate, in one place.
class VisitorRecordsScreen extends StatefulWidget {
  const VisitorRecordsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const VisitorRecordsScreen()));

  @override
  State<VisitorRecordsScreen> createState() => _VisitorRecordsScreenState();
}

class _VisitorRecordsScreenState extends State<VisitorRecordsScreen> {
  String _query = '';
  _Filter _filter = _Filter.all;
  String? _selected;

  bool _keep(VisitorRecord v, DateTime now) {
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final digits = q.replaceAll(RegExp(r'\D'), '');
      final hit = v.name.toLowerCase().contains(q) ||
          v.subtitle.toLowerCase().contains(q) ||
          (v.resident?.fullName.toLowerCase().contains(q) ?? false) ||
          (digits.length >= 3 && v.phone.contains(digits));
      if (!hit) return false;
    }
    return switch (_filter) {
      _Filter.all => true,
      _Filter.family => v.family,
      _Filter.guests => !v.family && v.donorId == null,
      _Filter.donors => v.donorId != null,
      _Filter.regulars => v.entries
              .where((e) => now.difference(e.at).inDays <= 120)
              .length >=
          3,
      _Filter.here => v.hereNow,
    };
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final now = DateTime.now();
    final all = VisitorRecord.group(
      guests: app.guests.all,
      residents: app.store.items,
      donors: app.guests.donors,
    );
    final list = all.where((v) => _keep(v, now)).toList();
    final visits = all.fold(0, (s, v) => s + v.entries.length);

    final width = MediaQuery.sizeOf(context).width;
    final split =
        Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);
    if (split &&
        (_selected == null || !list.any((v) => v.key == _selected))) {
      _selected = list.isEmpty ? null : list.first.key;
    }

    final listView = _listView(context, list, all.length, visits, now, split);
    if (!split) {
      return Scaffold(backgroundColor: AppColors.ivory, body: listView);
    }
    final chosen = list.where((v) => v.key == _selected).firstOrNull;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SplitPane(
        nested: true,
        detailKey: ValueKey(_selected ?? 'none'),
        list: listView,
        detail: chosen == null
            ? const SplitPlaceholder(
                icon: Icons.how_to_reg_outlined,
                title: 'Visitor records',
                message:
                    'Choose someone to see a summary of their visits and their full history.',
              )
            : VisitorRecordView(record: chosen, inPanel: true),
      ),
    );
  }

  Widget _listView(BuildContext context, List<VisitorRecord> list, int people,
      int visits, DateTime now, bool split) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding:
            EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 40),
        children: [
          PageHeader(
            title: 'Visitor records',
            subtitle:
                '${Formatters.number(people)} people & groups · ${Formatters.number(visits)} visits in all',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: AppTextField(
              key: const ValueKey('visitor-records-search'),
              label: 'Find a visitor',
              hint: 'Name, phone, group or resident',
              prefixIcon: Icons.search_rounded,
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          SizedBox(
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              children: [
                for (final (f, label) in const [
                  (_Filter.all, 'All'),
                  (_Filter.family, 'Family'),
                  (_Filter.guests, 'Guests & groups'),
                  (_Filter.donors, 'Donors'),
                  (_Filter.regulars, 'Regulars'),
                  (_Filter.here, 'Here now'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _filter == f,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = f),
                      selectedColor: AppColors.forest,
                      backgroundColor: AppColors.surface,
                      labelStyle: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _filter == f
                              ? AppColors.ivory
                              : AppColors.charcoal),
                      side: BorderSide(
                          color: _filter == f
                              ? AppColors.forest
                              : AppColors.hairline),
                      shape: const StadiumBorder(),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
            child: Text(
                _query.isEmpty && _filter == _Filter.all
                    ? 'MOST RECENT FIRST'
                    : '${list.length} FOUND',
                style: text.labelSmall),
          ),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: SoftEmpty(
                  icon: Icons.person_search_outlined,
                  text: 'No one matches. Try a phone number or a resident’s name.'),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: InfoCard(children: [
                for (final (i, v) in list.indexed)
                  _RecordRow(
                    record: v,
                    now: now,
                    selected: split && v.key == _selected,
                    last: i == list.length - 1,
                    onTap: () => split
                        ? setState(() => _selected = v.key)
                        : Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => Scaffold(
                                  backgroundColor: AppColors.ivory,
                                  body: VisitorRecordView(record: v),
                                ))),
                  ),
              ]),
            ),
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.record,
    required this.now,
    required this.selected,
    required this.last,
    required this.onTap,
  });

  final VisitorRecord record;
  final DateTime now;
  final bool selected;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = record;
    final n = v.entries.length;
    return Material(
      color: selected ? AppColors.sand.withValues(alpha: 0.7) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            border: last
                ? null
                : const Border(bottom: BorderSide(color: AppColors.hairline)),
          ),
          child: Row(
            children: [
              MonogramAvatar(
                name: v.name,
                size: 42,
                background: v.family ? AppColors.sage : AppColors.sand,
                foreground: v.family ? AppColors.forest : AppColors.goldDeep,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelLarge?.copyWith(fontSize: 14.5)),
                    Text(
                      [
                        if (v.subtitle.isNotEmpty) v.subtitle else v.mainPurpose,
                      ].join(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$n visit${n == 1 ? '' : 's'} · last ${_when(v.last, now)}',
                      style: text.bodySmall?.copyWith(
                          fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (v.hereNow)
                const _Dot(label: 'Here', color: AppColors.success)
              else if (v.donorId != null)
                const Icon(Icons.volunteer_activism_outlined,
                    size: 18, color: AppColors.goldDeep),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.successSoft,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
      );
}

/// One visitor: summary and every visit, newest first, grouped by year.
class VisitorRecordView extends StatelessWidget {
  const VisitorRecordView({
    super.key,
    required this.record,
    this.inPanel = false,
  });

  final VisitorRecord record;
  final bool inPanel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = record;
    final now = DateTime.now();
    final byYear = <int, List<VisitorEntry>>{};
    for (final e in v.entries) {
      (byYear[e.at.year] ??= []).add(e);
    }

    return SafeArea(
      bottom: false,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding:
            EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 40),
        children: [
          if (!inPanel)
            PageHeader(title: v.name, subtitle: v.subtitle)
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              child: Row(
                children: [
                  MonogramAvatar(
                    name: v.name,
                    size: 56,
                    background: v.family ? AppColors.sage : AppColors.sand,
                    foreground:
                        v.family ? AppColors.forest : AppColors.goldDeep,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.name,
                            style: AppTypography.serif(26, height: 1.15)),
                        if (v.subtitle.isNotEmpty)
                          Text(v.subtitle, style: text.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (v.phone.length == 10)
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(Uri.parse('tel:${v.phone}')),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: Text(v.phone),
                  ),
                if (v.donorId != null)
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        DonorProfileScreen.open(context, v.donorId!),
                    icon: const Icon(Icons.volunteer_activism_outlined,
                        size: 18),
                    label: const Text('Donor profile'),
                  ),
                if (v.resident != null)
                  FilledButton.tonalIcon(
                    onPressed: () => ResidentProfileScreen.open(
                        context, v.resident!.id,
                        tab: 2),
                    icon: const Icon(Icons.person_outline_rounded, size: 18),
                    label: Text('Open ${v.resident!.firstName}'),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: InsightCard(insight: VisitorInsight.of(v, now)),
          ),
          ProfileSection(
            title: 'Every visit',
            subtitle:
                '${v.entries.length} since ${Formatters.fullDate(v.first)}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final y in byYear.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                    child: Text(
                        '${y.key} · ${y.value.length} visit${y.value.length == 1 ? '' : 's'}',
                        style: text.labelSmall),
                  ),
                  InfoCard(children: [
                    for (final (i, e) in y.value.indexed)
                      _EntryRow(entry: e, last: i == y.value.length - 1),
                  ]),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.last});
  final VisitorEntry entry;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final e = entry;
    final facts = [
      Formatters.time(e.at),
      if (e.active)
        'here now'
      else if (e.stay != null && e.stay!.inMinutes > 0)
        Formatters.duration(e.stay!),
      if (e.groupSize > 1) '${e.groupSize} people',
      if (e.amount > 0) Formatters.inr(e.amount),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Text('${e.at.day}',
                    style: text.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800, height: 1.1)),
                Text(Formatters.monthsShort[e.at.month - 1],
                    style: text.labelSmall?.copyWith(fontSize: 10.5)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(e.icon, size: 18, color: AppColors.goldDeep),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.purpose, style: text.labelLarge?.copyWith(fontSize: 14)),
                if (e.detail.trim().isNotEmpty)
                  Text(e.detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                Text(facts.join(' · '),
                    style: text.bodySmall?.copyWith(
                        fontSize: 11.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


/// "today", "yesterday", "24 Nov".
String _when(DateTime t, DateTime now) {
  final d = Formatters.relativeDay(t, now: now);
  return d == 'Today' || d == 'Yesterday' ? d.toLowerCase() : d;
}
