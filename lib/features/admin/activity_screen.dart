import 'dart:async';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/toast.dart';
import '../../data/auth/account.dart';
import '../../data/auth/auth_api.dart';
import '../../state/app_scope.dart';
import '../shared/page_header.dart';
import 'activity/activity_kinds.dart';
import 'activity/activity_parts.dart';
import 'activity/activity_pdf.dart';
import '../../core/widgets/when_picker.dart';

/// Who did what, when — every change made in Thanal, newest first. Super
/// Admin only; nothing here can be edited or deleted.
///
/// Pick a period, narrow it by area, person or "worth a look" (access
/// changes and removals), tap an entry for the full story, and share the
/// view as a PDF report. Follows new actions live.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const ActivityScreen()));

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  ActivityPeriod _period = ActivityPeriod.today;
  DateTime _picked = DateTime.now();
  ActivityArea? _area;
  String? _actor; // actor id, or name for the system
  bool _flagged = false;
  String _query = '';
  final _search = TextEditingController();

  List<ActivityEntry> _all = const [];
  bool _loading = true;
  String? _error;
  int _loadSeq = 0;
  static const _limit = 1500;

  late final AuthApi _api;
  RealtimeChannel? _live;
  Timer? _debounce;
  final _shareKey = GlobalKey();
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _api = AppScope.read(context).auth.api;
    _load();
    _live = _api.watchActivity(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 700), () {
        // Only periods that include "now" can get new entries.
        final (_, to) = _period.range(DateTime.now(), _picked);
        if (to.isAfter(DateTime.now())) _load(quiet: true);
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final ch = _live;
    if (ch != null) _api.unwatch(ch).catchError((_) {});
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    final seq = ++_loadSeq;
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final (from, to) = _period.range(DateTime.now(), _picked);
    try {
      final list =
          await AppScope.read(context).auth.activity(from: from, to: to);
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _all = list;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loading = false;
        if (!quiet) _error = '$e';
      });
    }
  }

  Future<void> _setPeriod(ActivityPeriod p) async {
    if (p == ActivityPeriod.day) {
      final now = DateTime.now();
      final d = await pickDate(
        context,
        initial: _picked.isAfter(now) ? now : _picked,
        first: now.subtract(const Duration(days: 730)),
        last: now,
        title: 'Show the activity of',
      );
      if (d == null) return;
      _picked = d;
    }
    setState(() => _period = p);
    _load();
  }

  // --------------------------------------------------------------- filters

  static String _actorKey(ActivityEntry e) => e.actorId ?? e.actorName;

  bool _matchesQuery(ActivityEntry e) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return e.action.toLowerCase().contains(q) ||
        e.detail.toLowerCase().contains(q) ||
        e.actorName.toLowerCase().contains(q) ||
        (e.actorRole?.label.toLowerCase().contains(q) ?? false) ||
        ActivityArea.of(e).label.toLowerCase().contains(q);
  }

  List<ActivityEntry> _filtered({
    bool area = true,
    bool actor = true,
    bool flagged = true,
  }) =>
      [
        for (final e in _all)
          if ((!area || _area == null || ActivityArea.of(e) == _area) &&
              (!actor || _actor == null || _actorKey(e) == _actor) &&
              (!flagged || !_flagged || isSensitive(e)) &&
              _matchesQuery(e))
            e
      ];

  bool get _anyFilter =>
      _area != null || _actor != null || _flagged || _query.trim().isNotEmpty;

  void _clearFilters() {
    _search.clear();
    setState(() {
      _area = null;
      _actor = null;
      _flagged = false;
      _query = '';
    });
  }

  String _periodLabel() {
    final (from, _) = _period.range(DateTime.now(), _picked);
    return switch (_period) {
      ActivityPeriod.today => 'Today, ${longDay(from)}',
      ActivityPeriod.yesterday => 'Yesterday, ${longDay(from)}',
      ActivityPeriod.week =>
        'Last 7 days, ${Formatters.shortDate(from)} – ${Formatters.shortDate(DateTime.now())}',
      ActivityPeriod.month =>
        'Last 30 days, ${Formatters.shortDate(from)} – ${Formatters.shortDate(DateTime.now())}',
      ActivityPeriod.day => longDay(from),
    };
  }

  String _filtersLabel() {
    final name = _actor == null
        ? null
        : _all.where((e) => _actorKey(e) == _actor).firstOrNull?.actorName;
    return [
      if (_area != null) _area!.label,
      ?name,
      if (_flagged) 'worth a look',
      if (_query.trim().isNotEmpty) '“${_query.trim()}”',
    ].join(' · ');
  }

  void _open(ActivityEntry e) => showActivityDetail(
        context,
        e,
        onPerson: (k) => setState(() => _actor = k),
        onArea: (a) => setState(() => _area = a),
      );

  Future<void> _share(List<ActivityEntry> shown) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final bytes = await activityReportPdf(
        entries: shown,
        period: _periodLabel(),
        filters: _filtersLabel(),
        preparedBy: AppScope.read(context).auth.current?.name ?? 'Thanal',
      );
      final (from, _) = _period.range(DateTime.now(), _picked);
      final d = '${from.year}-${from.month.toString().padLeft(2, '0')}-'
          '${from.day.toString().padLeft(2, '0')}';
      final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Thanal-activity-$d.pdf',
        bounds: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (_) {
      showToast('Couldn’t make the report. Please try again.',
          tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final shown = _filtered();
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 1000;
          final main = _mainColumn(context, shown, wide: wide);
          if (!wide) return main;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: main),
              SizedBox(
                width: c.maxWidth >= 1250 ? 380 : 340,
                child: _glance(context, shown),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _mainColumn(BuildContext context, List<ActivityEntry> shown,
      {required bool wide}) {
    final text = Theme.of(context).textTheme;
    final pad = EdgeInsets.symmetric(horizontal: wide ? 24 : AppSpacing.gutter);

    // Group what is shown by day (already newest first).
    final days = <(DateTime, List<ActivityEntry>)>[];
    for (final e in shown) {
      final d = DateTime(e.at.year, e.at.month, e.at.day);
      if (days.isEmpty || days.last.$1 != d) days.add((d, []));
      days.last.$2.add(e);
    }

    return RefreshIndicator(
      color: AppColors.forest,
      onRefresh: () => _load(quiet: true),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics()),
        slivers: [
          SliverToBoxAdapter(
            child: PageHeader(
              title: 'Activity log',
              subtitle: 'Every change in Thanal — who, what and when',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _LivePill(),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    key: _shareKey,
                    onPressed: _loading || _sharing ? null : () => _share(shown),
                    icon: _sharing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.ios_share_rounded, size: 18),
                    label: const Text('Report'),
                  ),
                ],
              ),
            ),
          ),

          // ------------------------------------------------------ period
          SliverToBoxAdapter(
            child: SizedBox(
              height: 58,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.fromLTRB(pad.left, 14, pad.right, 0),
                children: [
                  for (final p in ActivityPeriod.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _Pill(
                        key: ValueKey('period-${p.name}'),
                        label: p == ActivityPeriod.day &&
                                _period == ActivityPeriod.day
                            ? Formatters.shortDate(_picked)
                            : p.label,
                        icon: p == ActivityPeriod.day
                            ? Icons.event_outlined
                            : null,
                        selected: _period == p,
                        onTap: () => _setPeriod(p),
                      ),
                    ),
                ],
              ),
            ),
          ),

          if (_loading && _all.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: Center(
                    child: CircularProgressIndicator(color: AppColors.forest)),
              ),
            )
          else if (_error != null)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Couldn’t load the log',
                message: _error!,
                actionLabel: 'Try again',
                onAction: _load,
              ),
            )
          else ...[
            // ---------------------------------------------------- summary
            SliverToBoxAdapter(
              child: Padding(
                padding: pad.copyWith(top: 16),
                child: _Summary(
                  entries: shown,
                  flagged: _flagged,
                  onFlagged: () => setState(() => _flagged = !_flagged),
                  onArea: (a) => setState(() => _area = a),
                ),
              ),
            ),

            // ----------------------------------------------------- search
            SliverToBoxAdapter(
              child: Padding(
                padding: pad.copyWith(top: 16),
                child: TextField(
                  key: const ValueKey('activity-search'),
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search a name, resident, room or action',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded)),
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      borderSide: const BorderSide(color: AppColors.hairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      borderSide: const BorderSide(color: AppColors.hairline),
                    ),
                  ),
                ),
              ),
            ),

            // -------------------------------------------- area / people
            SliverToBoxAdapter(child: _areaChips(pad)),
            SliverToBoxAdapter(child: _peopleChips(pad)),

            if (_anyFilter)
              SliverToBoxAdapter(
                child: Padding(
                  padding: pad.copyWith(top: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.filter_alt_outlined,
                          size: 17, color: AppColors.goldDeep),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                            'Showing ${shown.length} of ${_all.length} · ${_filtersLabel()}',
                            style: text.labelMedium
                                ?.copyWith(color: AppColors.goldDeep)),
                      ),
                      TextButton(
                        key: const ValueKey('activity-clear'),
                        onPressed: _clearFilters,
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                ),
              ),

            // -------------------------------------------------- timeline
            if (shown.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: _anyFilter
                      ? Icons.filter_alt_off_outlined
                      : Icons.history_rounded,
                  title: _anyFilter ? 'Nothing matches' : 'A quiet day',
                  message: _anyFilter
                      ? 'Try another area or person, or clear the filters.'
                      : 'Nothing was recorded for ${_period.label.toLowerCase()}. '
                          'Every change people make shows up here as it happens.',
                  actionLabel: _anyFilter ? 'Clear filters' : null,
                  onAction: _anyFilter ? _clearFilters : null,
                ),
              )
            else
              SliverPadding(
                padding: pad.copyWith(
                    top: 8,
                    bottom: MediaQuery.paddingOf(context).bottom + 40),
                sliver: SliverList.builder(
                  itemCount: days.length + (_all.length >= _limit ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == days.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                            'Showing the latest ${Formatters.number(_limit)}. Pick a shorter period to see everything.',
                            textAlign: TextAlign.center,
                            style: text.bodySmall),
                      );
                    }
                    final (day, items) = days[i];
                    return _DayCard(
                      day: day,
                      entries: items,
                      onTap: _open,
                    );
                  },
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _areaChips(EdgeInsets pad) {
    final base = _filtered(area: false);
    final counts = <ActivityArea, int>{};
    for (final e in base) {
      counts.update(ActivityArea.of(e), (v) => v + 1, ifAbsent: () => 1);
    }
    final areas = [
      for (final a in ActivityArea.values)
        if ((counts[a] ?? 0) > 0 || a == _area) a
    ];
    if (areas.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(pad.left, 12, pad.right, 0),
        children: [
          _Pill(
            label: 'All areas',
            count: base.length,
            selected: _area == null,
            onTap: () => setState(() => _area = null),
          ),
          for (final a in areas)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _Pill(
                key: ValueKey('area-${a.name}'),
                label: a.short,
                icon: a.icon,
                iconColor: a.accent,
                count: counts[a] ?? 0,
                selected: _area == a,
                onTap: () => setState(() => _area = _area == a ? null : a),
              ),
            ),
        ],
      ),
    );
  }

  Widget _peopleChips(EdgeInsets pad) {
    final base = _filtered(actor: false);
    final counts = <String, (ActivityEntry, int)>{};
    for (final e in base) {
      final k = _actorKey(e);
      final c = counts[k];
      counts[k] = (c?.$1 ?? e, (c?.$2 ?? 0) + 1);
    }
    final people = counts.entries.toList()
      ..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    if (people.length < 2 && _actor == null) return const SizedBox.shrink();
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(pad.left, 10, pad.right, 0),
        children: [
          for (final p in people)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _PersonPill(
                entry: p.value.$1,
                count: p.value.$2,
                selected: _actor == p.key,
                onTap: () =>
                    setState(() => _actor = _actor == p.key ? null : p.key),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------- at a glance

  Widget _glance(BuildContext context, List<ActivityEntry> shown) {
    final byArea = <ActivityArea, int>{};
    final byPerson = <String, (ActivityEntry, int)>{};
    for (final e in shown) {
      byArea.update(ActivityArea.of(e), (v) => v + 1, ifAbsent: () => 1);
      final k = _actorKey(e);
      byPerson[k] = (byPerson[k]?.$1 ?? e, (byPerson[k]?.$2 ?? 0) + 1);
    }
    final areas = byArea.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final people = byPerson.entries.toList()
      ..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    final flagged = [for (final e in shown) if (isSensitive(e)) e];
    final text = Theme.of(context).textTheme;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
          0, 24, 24, MediaQuery.paddingOf(context).bottom + 32),
      children: [
        Text('AT A GLANCE', style: text.labelSmall),
        const SizedBox(height: 10),
        GlanceCard(
          title: 'Through the day',
          subtitle: _period == ActivityPeriod.today ||
                  _period == ActivityPeriod.yesterday ||
                  _period == ActivityPeriod.day
              ? 'Actions each hour'
              : 'Actions each hour, all days together',
          child: HourBars(entries: shown),
        ),
        const SizedBox(height: 14),
        GlanceCard(
          title: 'By area',
          subtitle: 'Tap one to show only that',
          child: areas.isEmpty
              ? Text('Nothing yet.', style: text.bodySmall)
              : Column(
                  children: [
                    for (final a in areas)
                      CountBar(
                        leading: AreaIcon(a.key, size: 30),
                        label: a.key.label,
                        count: a.value,
                        max: areas.first.value,
                        color: a.key.accent,
                        selected: _area == a.key,
                        onTap: () => setState(
                            () => _area = _area == a.key ? null : a.key),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        GlanceCard(
          title: 'Who was busy',
          subtitle: 'Tap a person to see everything they did',
          child: people.isEmpty
              ? Text('Nobody yet.', style: text.bodySmall)
              : Column(
                  children: [
                    for (final p in people.take(8))
                      CountBar(
                        leading: ActorAvatar(entry: p.value.$1, size: 30),
                        label: p.value.$1.actorName,
                        subtitle: p.value.$1.actorRole?.label,
                        count: p.value.$2,
                        max: people.first.value.$2,
                        color: AppColors.forest,
                        selected: _actor == p.key,
                        onTap: () => setState(
                            () => _actor = _actor == p.key ? null : p.key),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        GlanceCard(
          title: 'Worth a look',
          subtitle: 'Access changes and things removed',
          child: flagged.isEmpty
              ? Row(
                  children: [
                    const Icon(Icons.verified_outlined,
                        size: 18, color: AppColors.success),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Nothing unusual in this view.',
                          style: text.bodySmall
                              ?.copyWith(color: AppColors.charcoal)),
                    ),
                  ],
                )
              : Column(
                  children: [
                    for (final e in flagged.take(5))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: AreaIcon(ActivityArea.of(e), size: 30),
                        title: Text(e.action,
                            style: text.labelLarge?.copyWith(fontSize: 13.5)),
                        subtitle: Text(
                            '${e.actorName} · ${Formatters.relativeDay(e.at)} ${clock(e.at)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        onTap: () => _open(e),
                      ),
                    if (flagged.length > 5 || !_flagged)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => setState(() => _flagged = true),
                          child: Text(_flagged
                              ? 'Showing all ${flagged.length} on the left'
                              : 'Show only these (${flagged.length})'),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

// ======================================================================

/// Four numbers for what is shown: actions, people, busiest area, flagged.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.entries,
    required this.flagged,
    required this.onFlagged,
    required this.onArea,
  });

  final List<ActivityEntry> entries;
  final bool flagged;
  final VoidCallback onFlagged;
  final ValueChanged<ActivityArea> onArea;

  @override
  Widget build(BuildContext context) {
    final people = {for (final e in entries) e.actorId ?? e.actorName}.length;
    final byArea = <ActivityArea, int>{};
    for (final e in entries) {
      byArea.update(ActivityArea.of(e), (v) => v + 1, ifAbsent: () => 1);
    }
    final top = byArea.entries.isEmpty
        ? null
        : byArea.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final sensitive = entries.where(isSensitive).length;
    final last = entries.isEmpty ? null : entries.first;

    final tiles = [
      _Tile(
        icon: Icons.bolt_rounded,
        value: Formatters.number(entries.length),
        label: entries.length == 1 ? 'action' : 'actions',
        detail: last == null ? 'None yet' : 'Last ${Formatters.ago(last.at)}',
      ),
      _Tile(
        icon: Icons.groups_2_outlined,
        value: '$people',
        label: people == 1 ? 'person' : 'people',
        detail: 'made changes',
      ),
      _Tile(
        icon: top?.key.icon ?? Icons.insights_outlined,
        value: top?.key.short ?? '—',
        label: 'busiest area',
        detail: top == null ? '' : '${top.value} action${top.value == 1 ? '' : 's'}',
        onTap: top == null ? null : () => onArea(top.key),
        small: true,
      ),
      _Tile(
        key: const ValueKey('activity-flagged'),
        icon: Icons.flag_outlined,
        value: '$sensitive',
        label: 'worth a look',
        detail: flagged ? 'Showing only these' : 'Access & removals',
        color: sensitive > 0 ? AppColors.attention : null,
        selected: flagged,
        onTap: onFlagged,
      ),
    ];

    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 640 ? 4 : 2;
      const gap = 10.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    });
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.detail,
    this.color,
    this.onTap,
    this.selected = false,
    this.small = false,
  });

  final IconData icon;
  final String value;
  final String label;
  final String detail;
  final Color? color;
  final VoidCallback? onTap;
  final bool selected;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = color ?? AppColors.forest;
    return Material(
      color: selected ? AppColors.attentionSoft : AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
                color: selected
                    ? AppColors.attention.withValues(alpha: 0.5)
                    : AppColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(label.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(fontSize: 10.5)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: small
                      ? AppTypography.serif(22, color: accent, height: 1.1)
                      : AppTypography.serif(30, color: accent, height: 1.05)),
              const SizedBox(height: 2),
              Text(detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One day of the timeline.
class _DayCard extends StatelessWidget {
  const _DayCard(
      {required this.day, required this.entries, required this.onTap});
  final DateTime day;
  final List<ActivityEntry> entries;
  final void Function(ActivityEntry) onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final rel = Formatters.relativeDay(day);
    final long = longDay(day);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Row(
              children: [
                Text(rel.toUpperCase(), style: text.labelSmall),
                if (!long.startsWith(rel)) ...[
                  const SizedBox(width: 8),
                  Text(long,
                      style: text.bodySmall?.copyWith(fontSize: 12.5)),
                ],
                const Spacer(),
                Text(
                    '${entries.length} action${entries.length == 1 ? '' : 's'}',
                    style: text.bodySmall?.copyWith(fontSize: 12.5)),
              ],
            ),
          ),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              side: const BorderSide(color: AppColors.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, e) in entries.indexed)
                  ActivityRow(
                    entry: e,
                    first: i == 0,
                    last: i == entries.length - 1,
                    onTap: () => onTap(e),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded choice pill with an optional icon and count.
class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;
  final int? count;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.forest : AppColors.surface,
        shape: StadiumBorder(
            side: BorderSide(
                color: selected ? AppColors.forest : AppColors.hairline)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      size: 17,
                      color: selected
                          ? AppColors.sun
                          : iconColor ?? AppColors.textSecondary),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? AppColors.ivory : AppColors.charcoal)),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text('$count',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: selected ? AppColors.sun : AppColors.goldDeep)),
                ],
              ],
            ),
          ),
        ),
      );
}

class _PersonPill extends StatelessWidget {
  const _PersonPill({
    required this.entry,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final ActivityEntry entry;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.forest : AppColors.surface,
        shape: StadiumBorder(
            side: BorderSide(
                color: selected ? AppColors.forest : AppColors.hairline)),
        child: InkWell(
          key: ValueKey('person-${entry.actorId ?? entry.actorName}'),
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ActorAvatar(entry: entry, size: 28),
                const SizedBox(width: 8),
                Text(entry.actorName,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? AppColors.ivory : AppColors.charcoal)),
                const SizedBox(width: 6),
                Text('$count',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: selected ? AppColors.sun : AppColors.goldDeep)),
              ],
            ),
          ),
        ),
      );
}

/// A soft pulsing dot: new actions appear without pulling to refresh.
class _LivePill extends StatefulWidget {
  const _LivePill();

  @override
  State<_LivePill> createState() => _LivePillState();
}

class _LivePillState extends State<_LivePill>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'New actions appear here as they happen',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.successSoft,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: Tween(begin: 0.35, end: 1.0).animate(_pulse),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                      color: AppColors.success, shape: BoxShape.circle),
                ),
              ),
              const SizedBox(width: 6),
              const Text('Live',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.success)),
            ],
          ),
        ),
      );
}
