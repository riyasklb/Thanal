import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/guests/donor.dart';
import '../../data/guests/guest_visit.dart';
import '../../state/app_scope.dart';
import 'donor_parts.dart';

/// Short line of what this donor has done with us.
String donorStatsLine(BuildContext context, Donor d) {
  final s = AppScope.of(context).guests.statsFor(d.id);
  return [
    '${s.visits} visit${s.visits == 1 ? '' : 's'}',
    if (s.sent > 0) '${s.sent} sent',
    if (s.totalGiven > 0) inRupees(s.totalGiven),
    lastSeen(s.lastVisit, DateTime.now()).toLowerCase(),
  ].join(' · ');
}

/// A new profile made from what was typed at the gate.
Donor donorFromVisit(GuestVisit g) => Donor(
      id: '',
      name: g.name.isEmpty ? g.organisation : g.name,
      kind: g.organisation.isNotEmpty
          ? DonorKind.organisation
          : DonorKind.person,
      since: DateTime.now(),
      phone: g.phone,
      organisation: g.organisation,
      tags: [
        if (g.purpose == GuestPurpose.sponsorMeal) 'Meal sponsor',
        if (g.purpose == GuestPurpose.volunteer) 'Volunteers',
        if (g.purpose == GuestPurpose.donateItems) 'Groceries',
      ],
    );

/// "Been here before?" — find a saved donor and use their profile.
class DonorFinder extends StatefulWidget {
  const DonorFinder(
      {super.key,
      required this.onPick,
      this.label = 'Been here before? Find their profile'});
  final ValueChanged<Donor> onPick;
  final String label;

  @override
  State<DonorFinder> createState() => _DonorFinderState();
}

class _DonorFinderState extends State<DonorFinder> {
  bool _open = false;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (!_open) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const ValueKey('find-donor'),
          onPressed: () => setState(() => _open = true),
          icon: const Icon(Icons.person_search_outlined, size: 19),
          label: Text(widget.label),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.hairline),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
      );
    }
    final found = _q.trim().length < 2
        ? const <Donor>[]
        : AppScope.of(context).guests.searchDonors(_q).take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Find a returning donor',
                hint: 'Name, phone, group or place',
                prefixIcon: Icons.search_rounded,
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            IconButton(
              tooltip: 'Close search',
              onPressed: () => setState(() {
                _open = false;
                _q = '';
              }),
              icon: const Icon(Icons.close_rounded, color: AppColors.muted),
            ),
          ],
        ),
        if (found.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Column(
              children: [
                for (final (i, d) in found.indexed) ...[
                  if (i > 0) const Divider(height: 1, indent: 60),
                  ListTile(
                    key: ValueKey('donor-hit-${d.id}'),
                    onTap: () => widget.onPick(d),
                    leading: DonorAvatar(donor: d, size: 38),
                    title: Text(d.who,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    subtitle: Text(donorStatsLine(context, d),
                        style: text.bodySmall?.copyWith(fontSize: 12)),
                    trailing: const Text('Use',
                        style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
          ),
        ] else if (_q.trim().length >= 2)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                'No saved profile matches. Fill in below — you can save one at the end.',
                style: text.bodySmall),
          ),
      ],
    );
  }
}

/// The donor this visit is being added to.
class DonorLinkCard extends StatelessWidget {
  const DonorLinkCard(
      {super.key,
      required this.donor,
      this.title,
      this.actionLabel = 'Remove',
      required this.onAction});
  final Donor donor;
  final String? title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: AppColors.sage.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          DonorAvatar(donor: donor, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(title!,
                      style: text.labelSmall?.copyWith(color: AppColors.forest)),
                Text(donor.who,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(donorStatsLine(context, donor),
                    style: text.bodySmall?.copyWith(fontSize: 12)),
              ],
            ),
          ),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(foregroundColor: AppColors.primary),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

/// Opt-in: keep a profile, only with their permission.
class SaveDonorToggle extends StatelessWidget {
  const SaveDonorToggle({
    super.key,
    required this.value,
    required this.consent,
    required this.onChanged,
    required this.onConsent,
  });
  final bool value;
  final bool consent;
  final ValueChanged<bool> onChanged;
  final ValueChanged<bool> onConsent;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchRow(
            title: 'Save a donor profile',
            subtitle:
                'Optional. Next time, search their name and see everything they’ve given.',
            value: value,
            onChanged: onChanged,
          ),
          if (value)
            CheckboxListTile(
              key: const ValueKey('donor-consent'),
              value: consent,
              onChanged: (v) => onConsent(v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primary,
              dense: true,
              title: const Text('They agreed we can keep their details'),
            ),
        ],
      );
}
