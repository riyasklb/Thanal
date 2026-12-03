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
import '../../core/widgets/toast.dart';
import '../../data/insights/insights.dart';
import '../../state/app_scope.dart';
import '../donors/donor_form.dart';
import '../donors/donor_link.dart' show donorFromVisit;
import '../donors/donor_parts.dart';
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
            : _hasProfile(context, chosen)
                ? DonorProfileScreen(donorId: chosen.donorId!)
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
                        : _hasProfile(context, v)
                            ? DonorProfileScreen.open(context, v.donorId!)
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
    final donor = AppScope.of(context).guests.donorById(v.donorId);
    final today = DateTime(now.year, now.month, now.day);
    final occasion = donor
        ?.occasions(now)
        .where((o) => o.date.difference(today).inDays == 0 && o.kind != 'remember')
        .firstOrNull;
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
              if (donor != null)
                DonorAvatar(donor: donor, size: 42)
              else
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(v.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelLarge?.copyWith(fontSize: 14.5)),
                        ),
                        if (occasion != null) ...[
                          const SizedBox(width: 6),
                          Text(occasion.kind == 'anniversary' ? '💐' : '🎂',
                              style: const TextStyle(fontSize: 14)),
                        ],
                      ],
                    ),
                    Text(
                      [
                        if (donor != null)
                          [
                            if (donor.occupation.isNotEmpty) donor.occupation,
                            if (donor.place.isNotEmpty) donor.place,
                          ].join(' · ').ifEmpty(v.mainPurpose)
                        else if (v.subtitle.isNotEmpty)
                          v.subtitle
                        else
                          v.mainPurpose,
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

    return MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding:
            EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 40),
        children: [
          _RecordHeader(record: v, inPanel: inPanel),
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
                if (v.donorId == null &&
                    !v.family &&
                    AppScope.of(context).auth.role.seesDonations)
                  FilledButton.icon(
                    key: const ValueKey('record-make-profile'),
                    onPressed: () => _makeProfile(context, v),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Make a profile'),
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

/// They have a saved visitor profile this person may see.
bool _hasProfile(BuildContext context, VisitorRecord v) =>
    v.donorId != null && AppScope.of(context).guests.donorById(v.donorId) != null;

/// A profile for a guest who has only come through the gate so far: starts
/// from what was typed at their last visit, and takes their visits with it.
Future<void> _makeProfile(BuildContext context, VisitorRecord v) async {
  final guests = AppScope.read(context).guests;
  final visits = [
    for (final e in v.entries)
      if (e.guest != null) e.guest!
  ];
  if (visits.isEmpty) return;
  final saved = await showDonorForm(context, draft: donorFromVisit(visits.first));
  if (saved == null) return;
  for (final g in visits) {
    if (g.donorId == null) {
      try {
        await guests.linkDonor(g.id, saved.id);
      } catch (_) {
        // The profile is saved; a visit that didn't link still groups by phone.
      }
    }
  }
  if (context.mounted) {
    showToast('Profile saved — ${visits.length} visit${visits.length == 1 ? '' : 's'} added to it.');
    DonorProfileScreen.open(context, saved.id);
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Green header like a visitor profile, for people without one yet.
class _RecordHeader extends StatelessWidget {
  const _RecordHeader({required this.record, required this.inPanel});
  final VisitorRecord record;
  final bool inPanel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = record;
    final top = inPanel ? 0.0 : MediaQuery.paddingOf(context).top;
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.greenGradient),
      padding: EdgeInsets.fromLTRB(16, top + 8, 16, 22),
      child: Column(
        children: [
          Row(
            children: [
              if (!inPanel && (ModalRoute.of(context)?.canPop ?? false))
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: AppColors.ivory, size: 20),
                )
              else
                const SizedBox(height: 40),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.sun, width: 2),
            ),
            child: MonogramAvatar(
              name: v.name,
              size: 92,
              background: v.family ? AppColors.sage : AppColors.sand,
              foreground: v.family ? AppColors.forest : AppColors.goldDeep,
            ),
          ),
          const SizedBox(height: 12),
          Text(v.name,
              textAlign: TextAlign.center,
              style: AppTypography.serif(26, color: AppColors.ivory, height: 1.15)),
          const SizedBox(height: 4),
          Text(
            [
              if (v.subtitle.isNotEmpty) v.subtitle else v.mainPurpose,
              'first came ${Formatters.fullDate(v.first)}',
            ].join(' · '),
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: AppColors.ivory.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.ivory.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              v.family
                  ? 'Family visitor'
                  : v.hereNow
                      ? 'Here now'
                      : 'No profile yet',
              style: const TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.ivory),
            ),
          ),
        ],
      ),
    );
  }
}
