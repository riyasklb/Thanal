import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/widgets/toast.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/monogram_avatar.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../sheets/visitor_sheets.dart';
import '../../shared/by_line.dart';
import '../widgets/profile_parts.dart';
import '../../visitors/auto_checkout.dart';

List<Widget> visitorsTab(BuildContext context, Resident r) {
  final text = Theme.of(context).textTheme;
  final now = DateTime.now();
  final active = r.activeVisit;
  final past = r.visits.where((v) => !v.isActive).toList();
  final last30 =
      past.where((v) => now.difference(v.checkIn).inDays <= 30).length;

  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: active != null
          ? _LiveVisit(resident: r, visit: active)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: r.status == ResidentStatus.present
                      ? () => showCheckInSheet(context, resident: r)
                      : null,
                  icon: const Icon(Icons.login_rounded, size: 19),
                  label: Text(r.status == ResidentStatus.present
                      ? 'Check in a visitor'
                      : '${r.firstName} is ${r.status.label.toLowerCase()}'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: AppColors.forest,
                    foregroundColor: AppColors.ivory,
                    shape: const StadiumBorder(),
                    textStyle: text.labelLarge?.copyWith(fontSize: 15),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                        child: _Stat(
                            value: '$last30', label: 'Visits in 30 days')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Stat(
                        value: past.isEmpty
                            ? '—'
                            : '${now.difference(past.first.checkIn).inDays}d',
                        label: 'Since last visit',
                      ),
                    ),
                  ],
                ),
              ],
            ),
    ),
    if (r.isMinor)
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: SoftEmpty(
            icon: Icons.shield_outlined,
            text:
                'Child safeguarding: only approved visitors can meet this child. Officials (CWC, police) are logged separately.'),
      ),
    ProfileSection(
      title: 'Approved visitors',
      actionLabel: 'Approve',
      onAction: () => showAddApprovedVisitorSheet(context, r),
      child: r.approvedVisitors.isEmpty
          ? const SoftEmpty(
              icon: Icons.person_search_outlined,
              text: 'No approved visitors yet. Add family or guardians after checking their ID.')
          : InfoCard(children: [
              for (var i = 0; i < r.approvedVisitors.length; i++)
                _ApprovedRow(
                  resident: r,
                  visitor: r.approvedVisitors[i],
                  last: i == r.approvedVisitors.length - 1,
                ),
            ]),
    ),
    ProfileSection(
      title: 'Visit history',
      subtitle: past.isEmpty ? null : '${past.length} visits recorded',
      child: past.isEmpty
          ? const SoftEmpty(
              icon: Icons.history_rounded, text: 'No visits recorded yet.')
          : InfoCard(children: [
              for (var i = 0; i < past.length && i < 8; i++)
                _VisitRow(visit: past[i], last: i == past.length - 1 || i == 7),
            ]),
    ),
  ];
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Text(value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

/// Live visit card — the timer ticks every 30 s.
class _LiveVisit extends StatefulWidget {
  const _LiveVisit({required this.resident, required this.visit});

  final Resident resident;
  final Visit visit;

  @override
  State<_LiveVisit> createState() => _LiveVisitState();
}

class _LiveVisitState extends State<_LiveVisit> {
  late final Timer _t =
      Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = widget.visit;
    final soft = AppColors.ivory.withValues(alpha: 0.75);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.forest,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                    color: Color(0xFF6FD08C), shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text('VISITING NOW',
                  style: text.labelSmall?.copyWith(color: AppColors.gold)),
              const Spacer(),
              Text(Formatters.duration(v.duration),
                  style: text.labelLarge?.copyWith(color: AppColors.ivory)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              MonogramAvatar(
                  name: v.visitorName, size: 44, background: AppColors.cream),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.visitorName,
                        style: AppTypography.serif(19, color: AppColors.ivory)),
                    Text(
                        '${v.relation} · ${v.purpose.label} · since ${Formatters.time(v.checkIn)}',
                        style: text.bodySmall?.copyWith(color: soft)),
                    ByLine(v.by, verb: 'Let in by', color: soft),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => showCheckOutSheet(context, widget.resident, v),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Check out'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                backgroundColor: AppColors.sun,
                foregroundColor: AppColors.charcoal,
                shape: const StadiumBorder(),
                textStyle: text.labelLarge,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedRow extends StatelessWidget {
  const _ApprovedRow({
    required this.resident,
    required this.visitor,
    required this.last,
  });

  final Resident resident;
  final ApprovedVisitor visitor;
  final bool last;

  Future<void> _options(BuildContext context) async {
    final text = Theme.of(context).textTheme;
    final store = AppScope.read(context).store;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.ivory,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(visitor.name, style: AppTypography.serif(22)),
            ),
            ListTile(
              leading: const Icon(Icons.login_rounded, color: AppColors.forest),
              title: Text('Check in now', style: text.titleSmall),
              enabled: resident.activeVisit == null &&
                  resident.status == ResidentStatus.present,
              onTap: () => Navigator.pop(s, 'in'),
            ),
            ListTile(
              leading: const Icon(Icons.person_remove_outlined,
                  color: AppColors.attention),
              title: Text('Remove from approved list',
                  style: text.titleSmall?.copyWith(color: AppColors.attention)),
              onTap: () => Navigator.pop(s, 'remove'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'in') {
      try {
        await store.checkIn(resident.id,
            visitorName: visitor.name,
            relation: visitor.relation,
            purpose: VisitPurpose.family);
        if (context.mounted) {
          showToast('${visitor.name} is checked in.', title: 'Visitor in');
        }
      } catch (e) {
        if (context.mounted) {
          showToast('$e', tone: ToastTone.error);
        }
      }
    } else if (choice == 'remove') {
      await store.removeApprovedVisitor(resident.id, visitor.id);
      if (context.mounted) {
        showToast('${visitor.name} is no longer an approved visitor.',
            title: 'Removed', tone: ToastTone.info);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = visitor;
    return Column(
      children: [
        InkWell(
          onTap: () => _options(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                MonogramAvatar(
                    name: v.name, size: 40, background: AppColors.cream),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                              child: Text(v.name,
                                  style: text.titleSmall
                                      ?.copyWith(fontSize: 14.5))),
                          if (v.isGuardian) ...[
                            const SizedBox(width: 6),
                            const Tag(
                                label: 'Guardian',
                                color: AppColors.goldDeep,
                                background: AppColors.sand),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                          '${v.relation} · Ph ••${v.phoneLast4} · ${v.idProof.label}${v.idLast4.isEmpty ? '' : ' ••${v.idLast4}'}',
                          style: text.bodySmall?.copyWith(fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      ByLine(v.by, verb: 'Approved by', at: v.approvedOn),
                    ],
                  ),
                ),
                Icon(
                  v.idProof == IdProof.none
                      ? Icons.gpp_maybe_outlined
                      : Icons.verified_user_outlined,
                  size: 18,
                  color: v.idProof == IdProof.none
                      ? AppColors.warning
                      : AppColors.success,
                ),
              ],
            ),
          ),
        ),
        if (!last) const Divider(indent: 66, endIndent: 14),
      ],
    );
  }
}

class _VisitRow extends StatelessWidget {
  const _VisitRow({required this.visit, required this.last});

  final Visit visit;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = visit;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                    color: AppColors.cream, shape: BoxShape.circle),
                child: Icon(v.purpose.icon, size: 18, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${v.visitorName} · ${v.relation}',
                        style: text.labelLarge?.copyWith(fontSize: 13.5)),
                    Text(
                        '${Formatters.dayDate(v.checkIn)} · ${Formatters.time(v.checkIn)} · ${Formatters.duration(v.duration)}',
                        style: text.bodySmall?.copyWith(fontSize: 12)),
                    ByLine(v.by, verb: 'Let in by'),
                    if (v.autoCheckedOut && v.checkOut != null)
                      AutoCheckedOutLine(checkIn: v.checkIn, checkOut: v.checkOut!)
                    else if (v.checkOut != null && v.checkedOutBy != v.by)
                      ByLine(v.checkedOutBy, verb: 'Seen out by', at: v.checkOut, timeOnly: true),
                    if (v.notes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text('“${v.notes}”',
                            style: text.bodySmall?.copyWith(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: AppColors.charcoal)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!last) const Divider(indent: 62, endIndent: 14),
      ],
    );
  }
}
