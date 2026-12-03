import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pressable.dart';
import '../../data/guests/donor.dart';
import '../../state/app_scope.dart';
import '../../state/guests_store.dart';
import '../residents/widgets/profile_parts.dart';
import '../shared/page_header.dart';
import '../../data/guests/guest_visit.dart';
import 'donation_sheet.dart';
import 'donor_form.dart';
import 'donor_parts.dart';
import 'donor_profile_screen.dart';
import 'give_screen.dart';

enum _Filter { all, meals, regular, organisations, comingUp, missed }

/// Donors & well-wishers directory — search anyone and open their record.
class DonorsScreen extends StatefulWidget {
  const DonorsScreen({super.key});

  /// [fromMenu]: opened from the tablet side menu (no back arrow).
  static Future<void> open(BuildContext context, {bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          settings: fromMenu ? menuRoute : null,
          builder: (_) => const DonorsScreen()));

  @override
  State<DonorsScreen> createState() => _DonorsScreenState();
}

/// Opens a donor: in the right panel on tablets, as a page on phones.
void _openDonor(BuildContext context, String id) {
  final screen = context.findAncestorStateOfType<_DonorsScreenState>();
  if (screen != null && screen._split) {
    screen._select(id);
  } else {
    DonorProfileScreen.open(context, id);
  }
}

class _DonorsScreenState extends State<DonorsScreen> {
  String _query = '';
  _Filter _filter = _Filter.all;

  // Tablet two-pane: the donor open on the right.
  bool _split = false;
  String? _selectedId;

  void _select(String id) => setState(() => _selectedId = id);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final guests = AppScope.of(context).guests;
    final now = DateTime.now();

    bool keep(Donor d) {
      final s = guests.statsFor(d.id);
      return switch (_filter) {
        _Filter.all => true,
        _Filter.meals => s.meals > 0 || d.tags.contains('Meal sponsor'),
        _Filter.regular => s.visits >= 3,
        _Filter.organisations => d.kind == DonorKind.organisation,
        _Filter.comingUp => d.occasions(now).any((o) =>
            o.date.difference(DateTime(now.year, now.month, now.day)).inDays <= 30),
        _Filter.missed => s.lastVisit != null &&
            now.difference(s.lastVisit!).inDays > 180,
      };
    }

    final list = guests.searchDonors(_query).where(keep).toList();
    // Birthdays, anniversaries, family birthdays and dates they mark with
    // us in the next two weeks — a reason to call.
    final comingUp = guests.occasionsWithin(14, now);

    final width = MediaQuery.sizeOf(context).width;
    final split = _split =
        Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);
    if (split) {
      final ids = list.map((d) => d.id).toSet();
      if (_selectedId == null || !ids.contains(_selectedId)) {
        _selectedId = list.isEmpty ? null : list.first.id;
      }
    }

    final listView = _listView(context, text, guests, now, list, comingUp);
    final fab = FloatingActionButton.extended(
      heroTag: 'record-donation',
      onPressed: () => showDonationSheet(context),
      backgroundColor: AppColors.forest,
      foregroundColor: AppColors.ivory,
      icon: const Icon(Icons.volunteer_activism_outlined),
      label: const Text('Record donation'),
    );

    if (split) {
      return Scaffold(
        backgroundColor: AppColors.ivory,
        body: SplitPane(
          nested: true,
          detailKey: ValueKey(_selectedId ?? 'none'),
          list: Stack(
            children: [
              Positioned.fill(child: listView),
              Positioned(
                right: 16,
                bottom: MediaQuery.paddingOf(context).bottom + 18,
                child: fab,
              ),
            ],
          ),
          detail: _selectedId == null
              ? const SplitPlaceholder(
                  icon: Icons.volunteer_activism_rounded,
                  title: 'Donor profiles',
                  message:
                      'Choose a donor to see everything they have given, their visits and dates to remember.',
                )
              : DonorProfileScreen(donorId: _selectedId!),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.ivory,
      floatingActionButton: fab,
      body: listView,
    );
  }

  Widget _listView(
    BuildContext context,
    TextTheme text,
    GuestsStore guests,
    DateTime now,
    List<Donor> list,
    List<(Donor, Occasion)> comingUp,
  ) {
    return SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 100),
          children: [
            PageHeader(
              title: 'Donations',
              subtitle:
                  '${guests.donors.length} donor ${guests.donors.length == 1 ? 'profile' : 'profiles'} · well-wishers',
              trailing: IconButton(
                tooltip: 'New profile',
                onPressed: () async {
                  final d = await showDonorForm(context);
                  if (d != null && context.mounted) {
                    _openDonor(context, d.id);
                  }
                },
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.cream,
                  minimumSize:
                      const Size(AppSpacing.minTouch, AppSpacing.minTouch),
                ),
                icon: const Icon(Icons.person_add_alt_outlined,
                    color: AppColors.forest),
              ),
            ),
            if (_query.isEmpty && _filter == _Filter.all) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: _ScanCard(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: _MonthCard(
                  total: guests.receivedThisMonth(now),
                  count: guests.gifts
                      .where((g) =>
                          g.checkIn!.year == now.year &&
                          g.checkIn!.month == now.month)
                      .length,
                  month: now.month,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                child: Text('LATEST DONATIONS', style: text.labelSmall),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: InfoCard(children: [
                  for (final (i, g) in guests.gifts.take(5).indexed)
                    _GiftRow(gift: g, last: i == 4 || i == guests.gifts.length - 1),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
                child: Text('DONORS', style: text.labelSmall),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: AppTextField(
                label: 'Find a donor',
                hint: 'Name, phone, group or place',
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
                    (_Filter.meals, 'Meal sponsors'),
                    (_Filter.regular, 'Regulars'),
                    (_Filter.organisations, 'Organisations'),
                    (_Filter.comingUp, 'Birthdays & dates'),
                    (_Filter.missed, 'Not seen 6 months'),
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
            if (comingUp.isNotEmpty && _query.isEmpty && _filter == _Filter.all) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                child: Text('BIRTHDAYS & DATES · NEXT 2 WEEKS · ${comingUp.length}', style: text.labelSmall),
              ),
              SizedBox(
                height: 132,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: comingUp.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, i) {
                    final (d, o) = comingUp[i];
                    return _OccasionCard(
                      donor: d,
                      occasion: o,
                      now: now,
                      onOpen: () => _openDonor(context, d.id),
                    );
                  },
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Text(
                  _query.isEmpty
                      ? 'ALL PROFILES · ${list.length}'
                      : '${list.length} FOUND',
                  style: text.labelSmall),
            ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SoftEmpty(
                    icon: Icons.person_search_outlined,
                    text: _query.isEmpty
                        ? 'No profiles here yet.'
                        : 'No one matches “$_query”. Check the spelling, or save a new profile.'),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: InfoCard(children: [
                  for (var i = 0; i < list.length; i++)
                    _DonorRow(
                        donor: list[i],
                        last: i == list.length - 1,
                        selected: _split && list[i].id == _selectedId),
                ]),
              ),
          ],
        ),
    );
  }
}

class _DonorRow extends StatelessWidget {
  const _DonorRow(
      {required this.donor, required this.last, this.selected = false});
  final Donor donor;
  final bool last;

  /// Open in the tablet panel right now.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final d = donor;
    final s = AppScope.of(context).guests.statsFor(d.id);
    final now = DateTime.now();
    return Column(
      children: [
        Material(
          color: selected ? AppColors.sand : Colors.transparent,
          child: InkWell(
            onTap: () => _openDonor(context, d.id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                children: [
                  DonorAvatar(donor: d, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(d.who,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700)),
                            ),
                            if (d.anonymous) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.visibility_off_outlined,
                                  size: 14, color: AppColors.muted),
                            ],
                          ],
                        ),
                        Text(
                            [
                              if (d.organisation.isNotEmpty) d.name,
                              if (d.place.isNotEmpty) d.place,
                              d.kind.label,
                            ].where((x) => x.isNotEmpty).join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(fontSize: 12.5)),
                        const SizedBox(height: 3),
                        Text(
                            [
                              '${s.visits} visit${s.visits == 1 ? '' : 's'}',
                              if (s.sent > 0) '${s.sent} sent',
                              if (s.totalGiven > 0) inRupees(s.totalGiven),
                              lastSeen(s.lastVisit, now),
                            ].join(' · '),
                            style: text.labelMedium?.copyWith(
                                fontSize: 12, color: AppColors.forest)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
        if (!last) const Divider(indent: 72, endIndent: 14, height: 1),
      ],
    );
  }
}

/// One gift received — at the gate or sent.
class _GiftRow extends StatelessWidget {
  const _GiftRow({required this.gift, required this.last});
  final GuestVisit gift;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final g = gift;
    final how = g.inPerson
        ? 'At the gate'
        : g.payMode?.label ?? (g.reference.isEmpty ? 'Sent' : g.reference);
    return Column(
      children: [
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: g.donorId == null
                ? null
                : () => _openDonor(context, g.donorId!),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: g.purpose.tint, shape: BoxShape.circle),
                    child: Icon(g.purpose.icon,
                        size: 20, color: g.purpose.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g.who,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelLarge?.copyWith(fontSize: 14)),
                        if (g.summary != g.purpose.label)
                          Text(g.summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                  fontSize: 12.5, color: AppColors.charcoal)),
                        Text('${Formatters.relativeDay(g.checkIn!)} · $how',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
                  if (g.amount > 0)
                    Text(Formatters.inr(g.amount),
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        ),
        if (!last) const Divider(indent: 66, endIndent: 14, height: 1),
      ],
    );
  }
}

/// Big summary of this month's money.
class _MonthCard extends StatelessWidget {
  const _MonthCard(
      {required this.total, required this.count, required this.month});
  final int total;
  final int count;
  final int month;

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        gradient: AppColors.greenGradient,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('RECEIVED IN ${_months[month - 1].toUpperCase()}',
              style: text.labelSmall?.copyWith(color: AppColors.sun)),
          const SizedBox(height: 6),
          Text(inRupees(total),
              style: AppTypography.figure(38,
                  color: AppColors.ivory, height: 1.05)),
          const SizedBox(height: 4),
          Text('$count donation${count == 1 ? '' : 's'} this month · money, meals and things',
              style: text.bodySmall?.copyWith(
                  color: AppColors.ivory.withValues(alpha: 0.8))),
        ],
      ),
    );
  }
}


/// Opens Scan & Support: the UPI QR and bank details for a donor at the desk.
class _ScanCard extends StatelessWidget {
  const _ScanCard();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: const ValueKey('open-scan-support'),
      onTap: () => GiveScreen.open(context),
      semanticLabel: 'Scan and support — show the UPI QR to a donor',
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        decoration: BoxDecoration(
          gradient: AppColors.greenGradient,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.qr_code_2_rounded,
                  size: 34, color: AppColors.forest),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Scan & Support',
                      style: text.titleMedium
                          ?.copyWith(color: AppColors.ivory)),
                  const SizedBox(height: 2),
                  Text('Show the UPI QR or bank details to a donor',
                      style: text.bodySmall?.copyWith(
                          color: AppColors.ivory.withValues(alpha: 0.8))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.sun),
          ],
        ),
      ),
    );
  }
}

/// A birthday or date coming up: who, what, when — and a quick wish.
class _OccasionCard extends StatelessWidget {
  const _OccasionCard({required this.donor, required this.occasion, required this.now, required this.onOpen});
  final Donor donor;
  final Occasion occasion;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final d = donor;
    final o = occasion;
    final days = o.date.difference(DateTime(now.year, now.month, now.day)).inDays;
    final canWish = d.okToContact && d.whatsappNumber.length == 10;
    final turning = o.turning != null && o.turning! > 0
        ? (o.kind == 'anniversary' ? ' · ${o.turning} yrs' : ' · turns ${o.turning}')
        : '';
    return Pressable(
      onTap: onOpen,
      semanticLabel: '${d.who}, ${o.title}, ${whenLabel(days)}',
      child: Container(
        width: 270,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
        decoration: BoxDecoration(
          gradient: AppColors.greenGradient,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: days == 0 ? AppColors.sun : Colors.transparent, width: 2)),
                  child: DonorAvatar(donor: d, size: 42),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          days == 0
                              ? 'TODAY'
                              : days == 1
                                  ? 'TOMORROW'
                                  : 'IN $days DAYS · ${Formatters.shortDate(o.date).toUpperCase()}',
                          style: text.labelSmall?.copyWith(color: AppColors.sun)),
                      Text(d.who,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(color: AppColors.ivory, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            Row(
              children: [
                Icon(o.icon, size: 16, color: AppColors.sun),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('${o.title}$turning',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: AppColors.ivory.withValues(alpha: 0.85))),
                ),
                if (canWish)
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => launchUrl(
                        Uri.parse('https://wa.me/91${d.whatsappNumber}?text=${Uri.encodeComponent(wishText(d, o))}'),
                        mode: LaunchMode.externalApplication),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.sun,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text('Wish',
                          style: text.labelMedium?.copyWith(color: AppColors.forest, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
