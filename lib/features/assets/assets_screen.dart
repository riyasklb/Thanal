import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/layout/split_pane.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../data/assets/asset.dart';
import '../../state/app_scope.dart';
import '../shared/page_header.dart';
import 'asset_detail.dart';
import 'asset_form.dart';
import 'asset_parts.dart';
import 'asset_sheets.dart';

/// What the list is narrowed to by the tiles at the top.
enum _View { all, problems, service, broken }

/// Assets — everything the home owns, where it is and how it is doing.
/// Problems and servicing come first; on a tablet the thing opens beside
/// the list.
class AssetsScreen extends StatefulWidget {
  const AssetsScreen({super.key, this.initial, this.problems = false});

  /// Open with this asset selected (from a notification).
  final String? initial;

  /// Open on the list of problems.
  final bool problems;

  static Future<void> open(BuildContext context,
          {String? assetId, bool problems = false, bool fromMenu = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          settings: fromMenu ? menuRoute : null,
          builder: (_) => Scaffold(
              backgroundColor: AppColors.ivory,
              body: AssetsScreen(initial: assetId, problems: problems))));

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen> {
  late String? _selected = widget.initial;
  late var _view = widget.problems ? _View.problems : _View.all;
  AssetCategory? _category;
  bool _disposed = false;
  String _q = '';
  bool _split = false;
  bool _opened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppScope.read(context).assets.start();
    // From a notification on a phone: open the thing itself.
    if (!_opened && widget.initial != null) {
      _opened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_split) AssetDetail.open(context, widget.initial!);
      });
    }
  }

  void _open(String id) {
    if (_split) {
      setState(() => _selected = id);
    } else {
      AssetDetail.open(context, id);
    }
  }

  Future<void> _add({AssetCategory? category}) async {
    final id = await showAssetForm(context, category: category);
    if (id != null && mounted) {
      setState(() {
        _view = _View.all;
        _selected = id;
      });
      if (!_split) AssetDetail.open(context, id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    _split = Breakpoints.useSidebar(context) && SplitPane.fits(width - 140);
    if (!_split) return _list(context);

    final store = app.assets;
    if (_selected != null && store.loaded && store.byId(_selected) == null) _selected = null;
    _selected ??= store.openIssues.firstOrNull?.assetId ?? store.active.firstOrNull?.id;
    return SplitPane(
      nested: true,
      list: _list(context),
      detailKey: ValueKey(_selected ?? 'none'),
      detail: _selected == null
          ? const SplitPlaceholder(
              icon: Icons.chair_outlined,
              title: 'Assets',
              message:
                  'Keep track of furniture, appliances and electronics — where they are, what needs repair and when servicing is due.',
            )
          : AssetDetail(assetId: _selected!, inPanel: true),
    );
  }

  Widget _list(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    final store = app.assets;
    final manage = canManageAssets(context);
    final now = DateTime.now();
    final sum = store.summary(now);
    final myReports = manage ? const <AssetIssue>[] : store.mine(app.team.myId);

    // ---------------------------------------------------- What to show
    final base = _disposed ? store.assets : store.active;
    Iterable<Asset> shown = base.where((a) => a.matches(_q));
    if (_category != null) shown = shown.where((a) => a.category == _category);
    shown = switch (_view) {
      _View.all => shown,
      _View.problems => shown.where((a) => a.openIssues.isNotEmpty),
      _View.service => shown.where((a) => a.serviceDue(now)),
      _View.broken => shown.where((a) => a.condition == AssetCondition.broken),
    };
    final list = shown.toList();

    final groups = <String, List<Asset>>{};
    for (final a in list) {
      final key = a.roomLabel.isNotEmpty ? a.roomLabel : (a.place.isNotEmpty ? a.place : 'Not placed yet');
      (groups[key] ??= []).add(a);
    }
    final keys = groups.keys.toList()
      ..sort((a, b) {
        if (a == 'Not placed yet') return 1;
        if (b == 'Not placed yet') return -1;
        return a.compareTo(b);
      });
    for (final g in groups.values) {
      g.sort((a, b) {
        final p = b.openIssues.length.compareTo(a.openIssues.length);
        return p != 0 ? p : a.name.compareTo(b.name);
      });
    }

    final counts = <AssetCategory, int>{};
    for (final a in store.active) {
      counts[a.category] = (counts[a.category] ?? 0) + 1;
    }
    final disposedCount = store.assets.length - store.active.length;

    final issues = _view == _View.problems
        ? [
            for (final i in store.openIssues)
              if (store.byId(i.assetId) case final a?)
                if (a.matches(_q) && (_category == null || a.category == _category)) (a, i)
          ]
        : const <(Asset, AssetIssue)>[];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: store.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 40),
          children: [
            PageHeader(
              title: 'Assets',
              subtitle: !store.loaded
                  ? (store.error != null ? 'Couldn’t load assets' : 'Loading…')
                  : _subtitle(sum, store.active.length),
              trailing: manage
                  ? FilledButton.icon(
                      key: const ValueKey('add-asset'),
                      onPressed: () => _add(),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.forest,
                        minimumSize: const Size(0, 46),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add'),
                    )
                  : FilledButton.icon(
                      key: const ValueKey('report-any'),
                      onPressed: () => showReportProblem(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.attention,
                        minimumSize: const Size(0, 46),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.report_problem_outlined),
                      label: const Text('Report'),
                    ),
            ),

            if (store.loaded && store.assets.isEmpty)
              _Empty(manage: manage, onAdd: (c) => _add(category: c))
            else ...[
              // ------------------------------------------------ Summary
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: AssetSummaryBar(items: [
                  SummaryItem(
                    value: '${store.active.length}',
                    label: 'Items',
                    color: AppColors.forest,
                    selected: _view == _View.all,
                    onTap: () => setState(() => _view = _View.all),
                  ),
                  SummaryItem(
                    value: '${sum.openIssues}',
                    label: sum.urgent > 0 ? '${sum.urgent} urgent' : 'To fix',
                    color: sum.urgent > 0 ? AppColors.attention : AppColors.warning,
                    alert: sum.openIssues > 0,
                    selected: _view == _View.problems,
                    onTap: () => setState(
                        () => _view = _view == _View.problems ? _View.all : _View.problems),
                  ),
                  SummaryItem(
                    value: '${sum.serviceDue}',
                    label: 'Service due',
                    color: AppColors.info,
                    alert: sum.serviceDue > 0,
                    selected: _view == _View.service,
                    onTap: () => setState(
                        () => _view = _view == _View.service ? _View.all : _View.service),
                  ),
                  SummaryItem(
                    value: '${sum.notWorking}',
                    label: 'Not working',
                    color: AppColors.attention,
                    alert: sum.notWorking > 0,
                    selected: _view == _View.broken,
                    onTap: () => setState(
                        () => _view = _view == _View.broken ? _View.all : _View.broken),
                  ),
                ]),
              ),

              // ------------------------------------------------ My reports
              if (myReports.isNotEmpty) ...[
                AssetSectionTitle('Your reports', count: myReports.length),
                for (final i in myReports)
                  if (store.byId(i.assetId) case final a?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: IssueCard(issue: i, asset: a, onTap: () => _open(a.id)),
                    ),
              ],

              // ------------------------------------------------ Search
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: SizedBox(
                  height: 46,
                  child: TextField(
                    key: const ValueKey('asset-search'),
                    onChanged: (v) => setState(() => _q = v.trim()),
                    style: text.bodyMedium?.copyWith(color: AppColors.charcoal),
                    decoration: InputDecoration(
                      hintText: 'Search name, room, brand or tag',
                      hintStyle: text.bodyMedium?.copyWith(color: AppColors.muted),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      filled: true,
                      fillColor: AppColors.surface,
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        borderSide: const BorderSide(color: AppColors.hairline),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        borderSide: const BorderSide(color: AppColors.hairline),
                      ),
                    ),
                  ),
                ),
              ),
              // One line of kinds; swipe for more.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    _KindChip(
                      gap: false,
                      label: 'All',
                      count: store.active.length,
                      selected: _category == null,
                      onTap: () => setState(() => _category = null),
                    ),
                    for (final c in AssetCategory.values)
                      if ((counts[c] ?? 0) > 0)
                        _KindChip(
                          label: c.label,
                          count: counts[c]!,
                          icon: c.icon,
                          color: c.color,
                          selected: _category == c,
                          onTap: () => setState(() => _category = _category == c ? null : c),
                        ),
                  ],
                ),
              ),

              // ------------------------------------------------ Problems view
              if (_view == _View.problems) ...[
                AssetSectionTitle('Needs fixing', count: issues.length),
                if (issues.isEmpty)
                  const _Nothing(icon: Icons.check_circle_rounded, text: 'Nothing waiting to be fixed.'),
                for (final (a, i) in issues)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: IssueCard(
                      issue: i,
                      asset: a,
                      onTap: () => _open(a.id),
                    ),
                  ),
              ] else ...[
                // ------------------------------------------------ Grouped list
                if (_view == _View.service || _view == _View.broken)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 0),
                    child: Text(
                      _view == _View.service ? 'Servicing due in the next 2 weeks' : 'Not working',
                      style: text.labelLarge?.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                if (store.loaded && list.isEmpty)
                  _Nothing(
                    icon: Icons.search_off_rounded,
                    text: _q.isNotEmpty ? 'Nothing matches “$_q”.' : 'Nothing here.',
                  ),
                for (final k in keys) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 20, AppSpacing.gutter, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Flexible(child: Text(k.toUpperCase(), style: text.labelSmall, overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 8),
                        Expanded(child: Container(height: 1, color: AppColors.hairline)),
                        const SizedBox(width: 8),
                        Text('${groups[k]!.length}', style: AppTypography.figure(12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  for (final a in groups[k]!)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: AssetRow(
                        asset: a,
                        showWhere: false,
                        selected: _split && a.id == _selected,
                        onTap: () => _open(a.id),
                      ),
                    ),
                ],
                if (disposedCount > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: TextButton.icon(
                      onPressed: () => setState(() => _disposed = !_disposed),
                      icon: Icon(_disposed ? Icons.visibility_off_outlined : Icons.inventory_2_outlined, size: 18),
                      label: Text(_disposed ? 'Hide disposed' : 'Show $disposedCount disposed'),
                      style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  static String _subtitle(AssetSummary s, int items) {
    if (items == 0) return 'Nothing added yet';
    return items == s.things
        ? '$items item${items == 1 ? '' : 's'}'
        : '$items items · ${Formatters.number(s.things)} pieces in all';
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 8, AppSpacing.gutter, 8),
        child: Row(
          children: [
            Icon(icon, color: AppColors.success, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
          ],
        ),
      );
}

/// Nothing added yet: what this is for, and quick starts.
class _Empty extends StatelessWidget {
  const _Empty({required this.manage, required this.onAdd});

  final bool manage;
  final ValueChanged<AssetCategory> onAdd;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(color: AppColors.sand, shape: BoxShape.circle),
              child: const Icon(Icons.chair_outlined, color: AppColors.goldDeep, size: 28),
            ),
            const SizedBox(height: 14),
            Text('Nothing on the list yet', style: AppTypography.serif(22)),
            const SizedBox(height: 6),
            Text(
              manage
                  ? 'Add the cots, fans, ACs, computers and the rest. Staff can then report a problem in two taps, and Thanal reminds you when servicing is due.'
                  : 'An admin or manager adds the home’s things here. Then you can report a problem in two taps.',
              style: text.bodyMedium,
            ),
            if (manage) ...[
              const SizedBox(height: 16),
              Text('START WITH', style: text.labelSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in AssetCategory.values.where((c) => c != AssetCategory.other))
                    ActionChip(
                      avatar: Icon(c.icon, size: 18, color: c.color),
                      label: Text(c.label),
                      backgroundColor: c.soft,
                      side: BorderSide.none,
                      onPressed: () => onAdd(c),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact filter chip: label and count, the kind's colour when on.
class _KindChip extends StatelessWidget {
  const _KindChip({
    this.gap = true,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.icon,
    this.color = AppColors.forest,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color color;

  /// Space before it (all but the first).
  final bool gap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = selected ? Colors.white : AppColors.charcoal;
    final chip = Material(
      color: selected ? color : AppColors.surface,
      shape: StadiumBorder(
          side: BorderSide(color: selected ? color : AppColors.hairline)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: EdgeInsets.fromLTRB(icon == null ? 14 : 10, 7, 12, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: selected ? Colors.white : color),
                const SizedBox(width: 5),
              ],
              Text(label,
                  style: text.labelMedium?.copyWith(
                      color: fg, fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(width: 6),
              Text('$count',
                  style: AppTypography.figure(12.5,
                      color: selected ? Colors.white70 : AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
    return gap ? Padding(padding: const EdgeInsets.only(left: 6), child: chip) : chip;
  }
}
