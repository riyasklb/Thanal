import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../data/guests/donor.dart';
import '../../data/guests/guest_visit.dart';
import '../../data/insights/insights.dart';
import '../shared/insight_card.dart';
import '../../state/app_scope.dart';
import '../shared/by_line.dart';
import '../residents/widgets/profile_parts.dart';
import '../visitors/guest_sheets.dart';
import 'donation_sheet.dart';
import 'donor_form.dart';
import 'donor_parts.dart';

/// One donor's full track record: totals, dates to remember, bookings and
/// every visit and gift, grouped by year.
class DonorProfileScreen extends StatelessWidget {
  const DonorProfileScreen({super.key, required this.donorId});

  final String donorId;

  static Future<void> open(BuildContext context, String id) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => DonorProfileScreen(donorId: id)));

  Future<void> _launch(BuildContext context, Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          context.mounted) {
        showToast('Couldn’t open that app.', tone: ToastTone.error);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final guests = AppScope.of(context).guests;
    final d = guests.donorById(donorId);
    if (d == null) {
      return const Scaffold(body: Center(child: Text('Profile not found')));
    }
    final now = DateTime.now();
    final s = guests.statsFor(d.id);
    final record = guests.recordFor(d.id);
    final upcoming =
        record.where((g) => g.status == GuestStatus.expected).toList()
          ..sort((a, b) => a.expectedAt!.compareTo(b.expectedAt!));
    final past = record
        .where((g) =>
            g.status == GuestStatus.done || g.status == GuestStatus.inHouse)
        .toList();
    final byYear = <int, List<GuestVisit>>{};
    for (final g in past) {
      (byYear[g.checkIn!.year] ??= []).add(g);
    }
    final canContact = d.okToContact && d.phone.length == 10;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(gradient: AppColors.greenGradient),
              padding: EdgeInsets.fromLTRB(
                  16, MediaQuery.paddingOf(context).top + 8, 16, 22),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (ModalRoute.of(context)?.canPop ?? true)
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded,
                              color: AppColors.ivory, size: 20),
                        )
                      else
                        const SizedBox(height: 48),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Edit profile',
                        onPressed: () => showDonorForm(context, existing: d),
                        icon: const Icon(Icons.edit_outlined,
                            color: AppColors.ivory),
                      ),
                    ],
                  ),
                  DonorAvatar(donor: d, size: 76),
                  const SizedBox(height: 12),
                  Text(d.who,
                      textAlign: TextAlign.center,
                      style: AppTypography.serif(26, color: AppColors.ivory, height: 1.15)),
                  const SizedBox(height: 4),
                  Text(
                      [
                        if (d.organisation.isNotEmpty) d.name,
                        d.kind.label,
                        if (d.place.isNotEmpty) d.place,
                        'since ${d.since.year}',
                      ].join(' · '),
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                          color: AppColors.ivory.withValues(alpha: 0.8))),
                  if (d.tags.isNotEmpty || d.anonymous) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (d.anonymous)
                          const TagChip('Name kept private', dark: true),
                        for (final t in d.tags) TagChip(t, dark: true),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _HeaderAction(
                        icon: Icons.call_outlined,
                        label: 'Call',
                        onTap: canContact
                            ? () => _launch(context, Uri.parse('tel:${d.phone}'))
                            : null,
                      ),
                      _HeaderAction(
                        icon: Icons.chat_outlined,
                        label: 'WhatsApp',
                        onTap: canContact
                            ? () => _launch(
                                context, Uri.parse('https://wa.me/91${d.phone}'))
                            : null,
                      ),
                      _HeaderAction(
                        icon: Icons.volunteer_activism_outlined,
                        label: 'Donation',
                        onTap: () => showDonationSheet(context, donor: d),
                      ),
                      _HeaderAction(
                        icon: Icons.event_available_outlined,
                        label: 'Book visit',
                        onTap: () =>
                            showGuestSheet(context, booking: true, donor: d),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
                0, 20, 0, MediaQuery.paddingOf(context).bottom + 32),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    const SizedBox(width: 20),
                    _Stat(inRupees(s.totalGiven), 'Total given'),
                    const SizedBox(width: 10),
                    _Stat('${s.visits}', 'Visits'),
                    const SizedBox(width: 10),
                    _Stat('${s.meals}', 'Meals'),
                    const SizedBox(width: 20),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: InsightCard(
                      insight: DonorInsight.of(d, record, now)),
                ),
                if (!d.okToContact) ...[
                  const SizedBox(height: 12),
                  const _Note(
                    icon: Icons.do_not_disturb_on_outlined,
                    text: 'Asked not to be contacted — no calls or WhatsApp.',
                  ),
                ],
                ProfileSection(
                  title: 'Why they give',
                  subtitle: d.hasStory ? 'Shared with their OK' : null,
                  actionLabel: d.hasStory ? 'Edit' : null,
                  actionIcon: Icons.edit_outlined,
                  onAction: d.hasStory
                      ? () => showDonorForm(context, existing: d)
                      : null,
                  child: _StoryCard(donor: d),
                ),
                if (d.remember.isNotEmpty)
                  ProfileSection(
                    title: 'Dates to remember',
                    subtitle: 'Every year',
                    child: InfoCard(children: [
                      for (final (i, r) in d.remember.indexed)
                        _RememberRow(
                          date: r,
                          now: now,
                          last: i == d.remember.length - 1,
                          onBook: () => showGuestSheet(context,
                              booking: true, donor: d, date: r.nextFrom(now)),
                        ),
                    ]),
                  ),
                if (upcoming.isNotEmpty)
                  ProfileSection(
                    title: 'Booked',
                    child: InfoCard(children: [
                      for (final (i, g) in upcoming.indexed)
                        _RecordRow(visit: g, last: i == upcoming.length - 1),
                    ]),
                  ),
                if (d.notes.isNotEmpty)
                  ProfileSection(
                    title: 'Notes',
                    child: InfoCard(children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(d.notes,
                            style: text.bodyMedium
                                ?.copyWith(color: AppColors.charcoal)),
                      ),
                    ]),
                  ),
                ProfileSection(
                  title: 'Track record',
                  subtitle: past.isEmpty
                      ? null
                      : '${_count(past)} · since ${Formatters.fullDate(past.last.checkIn!)}',
                  child: past.isEmpty
                      ? const SoftEmpty(
                          icon: Icons.history_rounded,
                          text: 'No visits yet. Their visits will appear here.')
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final e in byYear.entries) ...[
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(4, 4, 4, 8),
                                child: Text(
                                    [
                                      '${e.key}',
                                      _count(e.value),
                                      if (_given(e.value) > 0)
                                        inRupees(_given(e.value)),
                                    ].join(' · '),
                                    style: text.labelSmall),
                              ),
                              InfoCard(children: [
                                for (final (i, g) in e.value.indexed)
                                  _RecordRow(
                                      visit: g, last: i == e.value.length - 1),
                              ]),
                              const SizedBox(height: 14),
                            ],
                          ],
                        ),
                ),
                if (d.phone.isNotEmpty || d.email.isNotEmpty)
                  ProfileSection(
                    title: 'Contact',
                    child: InfoCard(children: [
                      if (d.phone.isNotEmpty)
                        FactRow(
                            icon: Icons.call_outlined,
                            label: 'Phone',
                            value: d.phone,
                            last: d.email.isEmpty),
                      if (d.email.isNotEmpty)
                        FactRow(
                            icon: Icons.mail_outline_rounded,
                            label: 'Email',
                            value: d.email,
                            last: true),
                    ]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "3 visits · 2 sent"
String _count(List<GuestVisit> list) {
  final v = list.where((g) => g.inPerson).length;
  final s = list.length - v;
  return [
    if (v > 0) '$v visit${v == 1 ? '' : 's'}',
    if (s > 0) '$s sent',
  ].join(' · ');
}

/// Money actually received (recorded at check-out).
int _given(List<GuestVisit> visits) => visits
    .where((g) => g.status == GuestStatus.done)
    .fold(0, (s, g) => s + g.amount);

class _HeaderAction extends StatelessWidget {
  const _HeaderAction(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  // The whole column (circle and label) is one tap target.
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.ivory.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.sun),
                ),
                const SizedBox(height: 6),
                Text(label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.ivory, fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
            Text(label, style: text.bodySmall?.copyWith(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.warningSoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.warning),
            const SizedBox(width: 8),
            Expanded(
                child: Text(text,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.charcoal, fontSize: 13))),
          ],
        ),
      );
}

class _RememberRow extends StatelessWidget {
  const _RememberRow(
      {required this.date,
      required this.now,
      required this.last,
      required this.onBook});
  final RememberDate date;
  final DateTime now;
  final bool last;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final days = date.daysFrom(now);
    final soon = days <= 30;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              const Icon(Icons.event_repeat_outlined,
                  color: AppColors.goldDeep, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(date.label,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                        '${date.day} ${Formatters.monthsShort[date.month - 1]} · ${days == 0 ? 'today' : days == 1 ? 'tomorrow' : 'in $days days'}',
                        style: text.bodySmall?.copyWith(
                            color: soon ? AppColors.goldDeep : null,
                            fontWeight: soon ? FontWeight.w700 : null)),
                  ],
                ),
              ),
              TextButton(
                onPressed: onBook,
                style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                child: const Text('Book'),
              ),
            ],
          ),
        ),
        if (!last) const Divider(indent: 48, endIndent: 14, height: 1),
      ],
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.visit, required this.last});
  final GuestVisit visit;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final g = visit;
    final when = g.checkIn ?? g.expectedAt!;
    final meta = [
      if (g.status == GuestStatus.expected)
        'Booked for ${Formatters.time(when)}',
      if (g.status == GuestStatus.inHouse) 'Here now · pass ${g.passNo}',
      if (!g.inPerson) g.reference.isEmpty ? 'Sent' : 'Sent · ${g.reference}',
      if (g.groupSize > 1) '${g.groupSize} people',
      if (g.amount > 0)
        '${Formatters.inr(g.amount)}${g.payMode == null ? '' : ' · ${g.payMode!.label}'}',
      if (g.receiptNo.isNotEmpty) g.receiptNo,
    ].join(' · ');
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 46,
                child: Column(
                  children: [
                    Text('${when.day}',
                        style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800, height: 1.1)),
                    Text(Formatters.monthsShort[when.month - 1].toUpperCase(),
                        style: text.labelSmall?.copyWith(fontSize: 10)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(g.purpose.icon, size: 15, color: g.purpose.accent),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(g.purpose.label,
                              style: text.labelLarge?.copyWith(fontSize: 13.5)),
                        ),
                      ],
                    ),
                    if (g.summary != g.purpose.label)
                      Text(g.summary,
                          style: text.bodySmall?.copyWith(
                              fontSize: 12.5, color: AppColors.charcoal)),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(meta,
                          style: text.bodySmall?.copyWith(fontSize: 11.5)),
                    ],
                    if (g.receivedBy != null)
                      ByLine(g.receivedBy, verb: 'Received by')
                    else if (g.status == GuestStatus.expected)
                      ByLine(g.by, verb: 'Booked by')
                    else
                      ByLine(g.checkedInBy ?? g.by, verb: 'Let in by'),
                  ],
                ),
              ),
              if (g.thanked)
                const Tooltip(
                  message: 'Thanked',
                  child: Icon(Icons.favorite_rounded,
                      size: 16, color: AppColors.gold),
                ),
            ],
          ),
        ),
        if (!last) const Divider(indent: 70, endIndent: 14, height: 1),
      ],
    );
  }
}


/// Their reasons for giving — only kept with their OK.
class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.donor});
  final Donor donor;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final d = donor;
    if (!d.hasStory) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          children: [
            const Icon(Icons.auto_stories_outlined,
                color: AppColors.goldDeep),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                  'Knowing why someone gives helps us thank them the right way. '
                  'Ask gently — only note it if they’re happy to share.',
                  style: text.bodySmall?.copyWith(height: 1.4)),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              key: const ValueKey('add-story'),
              onPressed: () => showDonorForm(context, existing: d),
              child: const Text('Add'),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (d.storyReasons.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final r in d.storyReasons) TagChip(r)],
            ),
          if (d.storyWords.isNotEmpty) ...[
            if (d.storyReasons.isNotEmpty) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 3,
                  height: 44,
                  margin: const EdgeInsets.only(right: 12, top: 2),
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: Text('“${d.storyWords}”',
                      style: AppTypography.serif(17,
                          weight: FontWeight.w500,
                          style: FontStyle.italic,
                          height: 1.4,
                          letterSpacing: 0)),
                ),
              ],
            ),
          ],
          if (d.storyAt != null) ...[
            const SizedBox(height: 10),
            Text('Recorded ${Formatters.fullDate(d.storyAt!)}',
                style: text.bodySmall
                    ?.copyWith(color: AppColors.textSecondary, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
