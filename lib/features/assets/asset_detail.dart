import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/toast.dart';
import '../../data/assets/asset.dart';
import '../../state/app_scope.dart';
import 'asset_form.dart';
import 'asset_parts.dart';
import 'asset_sheets.dart';

/// One thing: what it is, where, how it's doing, its problems and repairs,
/// and its servicing. Anyone can report a problem; managers do the rest.
class AssetDetail extends StatelessWidget {
  const AssetDetail({super.key, required this.assetId, this.inPanel = false});

  final String assetId;

  /// Shown beside the list on a tablet (no back button).
  final bool inPanel;

  static Future<void> open(BuildContext context, String id) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(backgroundColor: AppColors.ivory, body: AssetDetail(assetId: id))));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final a = app.assets.byId(assetId);
    if (a == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(app.assets.loaded ? 'This asset was removed.' : 'Loading…'),
        ),
      );
    }
    final text = Theme.of(context).textTheme;
    final manage = canManageAssets(context);
    final now = DateTime.now();
    final top = MediaQuery.paddingOf(context).top;
    final canPop = !inPanel && (ModalRoute.of(context)?.canPop ?? false);
    final open = a.openIssues;
    final closed = [for (final i in a.issues) if (!i.isOpen) i];
    final c = a.category;

    return Material(
      color: AppColors.ivory,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ---------------------------------------------------- Header
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(8, (inPanel ? 0 : top) + 6, 12, 22),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: a.disposed
                      ? const [Color(0xFF6B6B6B), Color(0xFF3F3F3F)]
                      : const [Color(0xFF1F5A47), Color(0xFF0F2A22)],
                ),
                borderRadius: BorderRadius.vertical(
                    bottom: const Radius.circular(AppRadius.xxl),
                    top: inPanel ? const Radius.circular(AppRadius.xxl) : Radius.zero),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (canPop)
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                        ),
                      const Spacer(),
                      if (manage) ...[
                        IconButton(
                          key: const ValueKey('edit-asset'),
                          tooltip: 'Change',
                          onPressed: () => showAssetForm(context, existing: a),
                          style: IconButton.styleFrom(backgroundColor: Colors.white24),
                          icon: const Icon(Icons.edit_outlined, color: Colors.white),
                        ),
                        const SizedBox(width: 6),
                        _MoreMenu(asset: a),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        GestureDetector(
                          onTap: a.photoUrl == null
                              ? (manage ? () => showAssetForm(context, existing: a) : null)
                              : () => viewAssetPhoto(context, a.photoUrl!, a.name),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(26),
                            ),
                            child: AssetThumb(asset: a, size: 96, radius: 23),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(c.icon, size: 14, color: AppColors.goldLight),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text('${c.label.toUpperCase()} · ${a.tag}',
                                        overflow: TextOverflow.ellipsis,
                                        style: text.labelSmall?.copyWith(
                                            color: AppColors.goldLight, letterSpacing: 0.6)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                a.quantity > 1 ? '${a.name}  ×${a.quantity}' : a.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.serif(26, color: Colors.white, height: 1.15),
                              ),
                              if (a.makeLine.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(a.makeLine,
                                    style: text.bodyMedium?.copyWith(color: Colors.white70)),
                              ],
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  ConditionPill(a.condition),
                                  if (a.where.isNotEmpty)
                                    SoftPill(
                                      icon: Icons.place_outlined,
                                      label: a.where,
                                      color: Colors.white,
                                      background: Colors.white24,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ---------------------------------------------------- Actions
          if (!a.disposed)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: _Action(
                        key: const ValueKey('report-problem'),
                        icon: Icons.report_problem_outlined,
                        label: 'Report a problem',
                        color: AppColors.attention,
                        background: AppColors.attentionSoft,
                        onTap: () => showReportProblem(context, asset: a),
                      ),
                    ),
                    if (manage) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Action(
                          icon: Icons.miscellaneous_services_outlined,
                          label: 'Log service',
                          color: AppColors.info,
                          background: AppColors.infoSoft,
                          onTap: () => showLogService(context, a),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Action(
                          icon: Icons.move_down_rounded,
                          label: 'Move',
                          color: AppColors.forest,
                          background: AppColors.sage,
                          onTap: () => showMoveAsset(context, a),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // ---------------------------------------------------- Alerts
          if (a.serviceDue(now) || a.warrantyEndingSoon(now) || a.disposed)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 14, AppSpacing.gutter, 0),
                child: Column(
                  children: [
                    if (a.disposed)
                      _Banner(
                        icon: Icons.inventory_2_outlined,
                        color: AppColors.textSecondary,
                        background: AppColors.neutralSoft,
                        text: 'Disposed${a.disposedOn == null ? '' : ' on ${dayLabel(a.disposedOn!)}'}'
                            '${a.disposedReason.isEmpty ? '' : ' — ${a.disposedReason}'}',
                      ),
                    if (a.serviceDue(now))
                      _Banner(
                        icon: Icons.event_repeat_rounded,
                        color: a.serviceOverdue(now) ? AppColors.attention : AppColors.info,
                        background: a.serviceOverdue(now) ? AppColors.attentionSoft : AppColors.infoSoft,
                        text: '${serviceWhen(a, now)} (${dayLabel(a.nextServiceOn!)})',
                        action: manage ? 'Log it' : null,
                        onAction: () => showLogService(context, a),
                      ),
                    if (a.warrantyEndingSoon(now))
                      _Banner(
                        icon: Icons.verified_user_outlined,
                        color: AppColors.goldDeep,
                        background: AppColors.sand,
                        text: 'Warranty ends ${dayLabel(a.warrantyUntil!)} — get anything fixed before then.',
                      ),
                  ],
                ),
              ),
            ),

          // ---------------------------------------------------- Problems
          SliverToBoxAdapter(
            child: AssetSectionTitle('Problems', count: open.isEmpty ? null : open.length),
          ),
          if (open.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                          a.issues.isEmpty
                              ? 'No problems reported.'
                              : 'Nothing open. ${a.issues.length} fixed or closed before.',
                          style: text.bodyMedium),
                    ),
                  ],
                ),
              ),
            ),
          for (final i in open)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: IssueCard(
                  issue: i,
                  onTap: manage ? () => showIssueSheet(context, a, i) : null,
                  trailing: _IssueTrailing(asset: a, issue: i, manage: manage),
                ),
              ),
            ),

          // ---------------------------------------------------- History
          if (closed.isNotEmpty || a.services.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: AssetSectionTitle('Repairs & servicing',
                  trailing: a.upkeep > 0
                      ? Text('${rupees(a.upkeep)} spent',
                          style: AppTypography.figure(14, color: AppColors.textSecondary))
                      : null),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
                child: _History(asset: a, closed: closed, manage: manage),
              ),
            ),
          ],

          // ---------------------------------------------------- Details
          const SliverToBoxAdapter(child: AssetSectionTitle('Details')),
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.hairline),
              ),
              child: LayoutBuilder(builder: (context, box) {
                final tiles = <Widget>[
                  InfoTile(label: 'Tag', value: a.tag, icon: Icons.sell_outlined),
                  if (a.serialNo.isNotEmpty)
                    InfoTile(label: 'Serial no.', value: a.serialNo, icon: Icons.qr_code_2_rounded),
                  if (a.purchasedOn != null)
                    InfoTile(
                        label: 'Bought',
                        value: '${dayLabel(a.purchasedOn!)} · ${a.ageLabel(now)}',
                        icon: Icons.shopping_bag_outlined),
                  if (a.cost != null)
                    InfoTile(
                        label: a.quantity > 1 ? 'Cost (all ${a.quantity})' : 'Cost',
                        value: rupees(a.cost),
                        icon: Icons.currency_rupee_rounded),
                  if (a.warrantyUntil != null)
                    InfoTile(
                      label: 'Warranty',
                      value: a.underWarranty(now)
                          ? 'Until ${dayLabel(a.warrantyUntil!)}'
                          : 'Ended ${dayLabel(a.warrantyUntil!)}',
                      valueColor: a.underWarranty(now) ? AppColors.success : AppColors.muted,
                      icon: Icons.verified_user_outlined,
                    ),
                  InfoTile(
                    label: 'Servicing',
                    value: a.serviceEveryMonths == null
                        ? 'Not needed'
                        : [
                            'Every ${a.serviceEveryMonths == 12 ? 'year' : '${a.serviceEveryMonths} months'}',
                            if (a.lastServiceOn != null) 'last ${Formatters.shortDate(a.lastServiceOn!)}',
                          ].join(' · '),
                    icon: Icons.event_repeat_rounded,
                  ),
                  if (a.vendor.isNotEmpty || a.vendorPhone.isNotEmpty)
                    InfoTile(
                      label: 'Shop / service',
                      value: [a.vendor, a.vendorPhone].where((s) => s.isNotEmpty).join(' · '),
                      icon: Icons.storefront_outlined,
                      onTap: a.vendorPhone.isEmpty ? null : () => callNumber(a.vendorPhone),
                    ),
                ];
                final two = box.maxWidth > 520;
                if (!two) return Column(children: tiles);
                return Wrap(
                  children: [
                    for (final t in tiles) SizedBox(width: (box.maxWidth - 1) / 2, child: t),
                  ],
                );
              }),
            ),
          ),
          if (a.notes.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 14, AppSpacing.gutter, 0),
                child: Text(a.notes, style: text.bodyMedium),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.gutter, 18, AppSpacing.gutter, MediaQuery.paddingOf(context).bottom + 40),
              child: Text(
                [
                  if (a.createdAt != null)
                    'Added ${Formatters.ago(a.createdAt!, now: now)}'
                        '${app.team.who(a.createdBy) == null ? '' : ' by ${app.team.who(a.createdBy)!.name}'}',
                  if (a.updatedAt != null)
                    'changed ${Formatters.ago(a.updatedAt!, now: now)}'
                        '${app.team.who(a.updatedBy) == null ? '' : ' by ${app.team.who(a.updatedBy)!.name}'}',
                ].join(' · '),
                style: text.bodySmall?.copyWith(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 6),
              Text(label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: color, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.charcoal, fontWeight: FontWeight.w600)),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: color),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// Manager: a "Fixed" tick. Reporter: take back a report nobody started.
class _IssueTrailing extends StatelessWidget {
  const _IssueTrailing({required this.asset, required this.issue, required this.manage});

  final Asset asset;
  final AssetIssue issue;
  final bool manage;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (manage) {
      return IconButton(
        tooltip: 'Work on it',
        onPressed: () => showIssueSheet(context, asset, issue),
        icon: const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
      );
    }
    final mine = issue.reportedBy != null && issue.reportedBy == app.team.myId;
    if (!mine || issue.status != IssueStatus.open) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Take back',
      onPressed: () async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('Take back this report?'),
            content: const Text('Only if it was a mistake, or it sorted itself out.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep')),
              TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Take back')),
            ],
          ),
        );
        if (ok != true) return;
        try {
          await app.assets.removeIssue(asset, issue);
          showToast('The report was taken back.', title: 'Removed', tone: ToastTone.info);
        } catch (e) {
          showToast('$e', title: 'Couldn’t take it back', tone: ToastTone.error);
        }
      },
      icon: const Icon(Icons.undo_rounded, color: AppColors.muted),
    );
  }
}

/// Fixed problems and services, newest first, on one timeline.
class _History extends StatelessWidget {
  const _History({required this.asset, required this.closed, required this.manage});

  final Asset asset;
  final List<AssetIssue> closed;
  final bool manage;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final rows = <(DateTime, Widget)>[
      for (final i in closed)
        (
          i.resolvedAt ?? i.reportedAt,
          _HistoryRow(
            icon: i.status.icon,
            color: i.status.color,
            title: i.status == IssueStatus.fixed ? 'Repaired' : 'Couldn’t be fixed',
            line: [i.problem, if (i.resolvedNote.isNotEmpty) i.resolvedNote].join(' — '),
            who: i.assignedTo,
            cost: i.cost,
            when: i.resolvedAt ?? i.reportedAt,
            onTap: manage ? () => showIssueSheet(context, asset, i) : null,
          )
        ),
      for (final s in asset.services)
        (
          s.doneOn,
          _HistoryRow(
            icon: s.kind.icon,
            color: AppColors.info,
            title: s.kind.label,
            line: s.note,
            who: s.doneBy,
            cost: s.cost,
            when: s.doneOn,
            onLongPress: manage
                ? () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: const Text('Remove this entry?'),
                        content: Text('${s.kind.label} on ${dayLabel(s.doneOn)}'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep')),
                          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remove')),
                        ],
                      ),
                    );
                    if (ok == true && context.mounted) {
                      try {
                        await AppScope.read(context).assets.removeService(asset, s);
                      } catch (e) {
                        showToast('$e', title: 'Couldn’t remove it', tone: ToastTone.error);
                      }
                    }
                  }
                : null,
          )
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        children: [
          for (var k = 0; k < rows.length; k++) ...[
            if (k > 0) const Divider(height: 1, indent: 56, color: AppColors.hairline),
            rows[k].$2,
          ],
          if (manage && asset.services.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text('Long-press a service to remove it.', style: text.bodySmall?.copyWith(fontSize: 11.5)),
            ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.line,
    required this.who,
    required this.cost,
    required this.when,
    this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String line;
  final String who;
  final num? cost;
  final DateTime when;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(title, style: text.titleSmall?.copyWith(fontSize: 14.5))),
                      Text(dayLabel(when), style: text.bodySmall?.copyWith(fontSize: 12)),
                    ],
                  ),
                  if (line.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(line, maxLines: 3, overflow: TextOverflow.ellipsis, style: text.bodySmall),
                  ],
                  if (who.isNotEmpty || (cost != null && cost! > 0)) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (who.isNotEmpty)
                          Expanded(
                            child: Text(who,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodySmall?.copyWith(
                                    fontSize: 12, color: AppColors.forest, fontWeight: FontWeight.w600)),
                          )
                        else
                          const Spacer(),
                        if (cost != null && cost! > 0)
                          Text(rupees(cost), style: AppTypography.figure(13.5)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.asset});

  final Asset asset;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final superAdmin = app.auth.role.seesActivity;
    return PopupMenuButton<String>(
      tooltip: 'More',
      style: IconButton.styleFrom(backgroundColor: Colors.white24),
      icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
      color: AppColors.ivory,
      onSelected: (v) async {
        switch (v) {
          case 'condition':
            showConditionSheet(context, asset);
          case 'photo':
            showAssetForm(context, existing: asset);
          case 'remove':
            final ok = await showDialog<bool>(
              context: context,
              builder: (d) => AlertDialog(
                title: Text('Remove ${asset.name}?'),
                content: const Text(
                    'Its problems and service history go too. To keep the record, mark it disposed instead.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep')),
                  TextButton(
                    onPressed: () => Navigator.pop(d, true),
                    style: TextButton.styleFrom(foregroundColor: AppColors.attention),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            );
            if (ok != true || !context.mounted) return;
            try {
              await app.assets.remove(asset);
              if (context.mounted) Navigator.of(context).maybePop();
              showToast('${asset.name} was removed.', title: 'Removed', tone: ToastTone.info);
            } catch (e) {
              showToast('$e', title: 'Couldn’t remove it', tone: ToastTone.error);
            }
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'condition',
          child: ListTile(
            leading: Icon(Icons.tune_rounded),
            title: Text('Condition / dispose'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        if (superAdmin)
          const PopupMenuItem(
            value: 'remove',
            child: ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: AppColors.attention),
              title: Text('Remove for good', style: TextStyle(color: AppColors.attention)),
              contentPadding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }
}
