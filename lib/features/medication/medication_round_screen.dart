import 'package:flutter/material.dart';

import '../../core/widgets/toast.dart';

import '../../core/layout/readable_width.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/pressable.dart';
import '../../data/care/care_models.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../admission/admission_widgets.dart';

enum RoundSlot {
  morning('Morning', 5, 11),
  afternoon('Afternoon', 11, 17),
  evening('Evening', 17, 24);

  const RoundSlot(this.label, this.fromHour, this.toHour);

  final String label;
  final int fromHour;
  final int toHour;

  bool contains(TimeOfDay t) => t.hour >= fromHour && t.hour < toHour;

  static RoundSlot now() {
    final h = DateTime.now().hour;
    return values.firstWhere((s) => h >= s.fromHour && h < s.toHour,
        orElse: () => RoundSlot.morning);
  }
}

enum DoseStatus {
  pending('Pending', Icons.radio_button_unchecked_rounded, AppColors.muted,
      AppColors.cream),
  given('Given', Icons.check_circle_rounded, AppColors.primary,
      AppColors.successSoft),
  refused('Refused', Icons.do_not_disturb_on_outlined, AppColors.attention,
      AppColors.attentionSoft),
  held('Held', Icons.pause_circle_outline_rounded, AppColors.warning,
      AppColors.warningSoft),
  missed('Missed', Icons.error_outline_rounded, AppColors.attention,
      AppColors.attentionSoft);

  const DoseStatus(this.label, this.icon, this.color, this.background);

  final String label;
  final IconData icon;
  final Color color;
  final Color background;
}

/// Ward medication round — a fast, safe checklist.
///
/// Allergies are shown on every card; residents away from the home are
/// separated so their doses are never marked by mistake.
class MedicationRoundScreen extends StatefulWidget {
  const MedicationRoundScreen({super.key, this.slot});

  /// Round to open; defaults to the one happening now.
  final RoundSlot? slot;

  static Future<void> open(BuildContext context, {RoundSlot? slot}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) =>
              ReadableWidth(child: MedicationRoundScreen(slot: slot))));

  @override
  State<MedicationRoundScreen> createState() => _MedicationRoundScreenState();
}

class _MedicationRoundScreenState extends State<MedicationRoundScreen> {
  late final AppState _app = AppScope.read(context);
  late RoundSlot _slot = widget.slot ?? RoundSlot.now();
  bool _pendingOnly = false;

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Saved for everyone: what was recorded for this dose today.
  DoseRecord? _recordOf(Resident r, int i) =>
      _app.care.dose(r.id, _today, r.medications[i]);

  DoseStatus _statusOf(Resident r, int i) {
    final rec = _recordOf(r, i);
    return rec == null
        ? DoseStatus.pending
        : DoseStatus.values.byName(rec.state.name);
  }

  List<(Resident, List<int>)> _entries({required bool present}) {
    final out = <(Resident, List<int>)>[];
    for (final r in _app.residents) {
      if ((r.status == ResidentStatus.present) != present) continue;
      final idx = [
        for (var i = 0; i < r.medications.length; i++)
          if (_slot.contains(r.medications[i].time)) i,
      ];
      if (idx.isNotEmpty) out.add((r, idx));
    }
    return out;
  }

  void _set(Resident r, int i, DoseStatus s) {
    HapticFeedback.selectionClick();
    _app.care
        .markDose(r, r.medications[i],
            s == DoseStatus.pending ? null : DoseState.values.byName(s.name))
        .catchError((Object e) {
      showToast('$e', title: 'Not saved', tone: ToastTone.error);
    });
  }

  void _toggle(Resident r, int i) {
    final current = _statusOf(r, i);
    _set(r, i,
        current == DoseStatus.given ? DoseStatus.pending : DoseStatus.given);
  }

  Future<void> _chooseStatus(Resident r, int i) async {
    final m = r.medications[i];
    final choice = await showModalBottomSheet<DoseStatus>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
      ),
      builder: (context) {
        final text = Theme.of(context).textTheme;
        const hints = {
          DoseStatus.given: 'Taken in front of staff',
          DoseStatus.refused: 'Resident declined this dose',
          DoseStatus.held: 'Withheld on doctor’s or nurse’s advice',
          DoseStatus.missed: 'Not given — will be reported',
          DoseStatus.pending: 'Not recorded yet',
        };
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.xs),
                child: Text('${m.name} · ${m.dose}', style: text.titleLarge),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.sm),
                child: Text(r.displayName, style: text.bodyMedium),
              ),
              for (final s in DoseStatus.values)
                ListTile(
                  minTileHeight: 56,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
                  leading: Icon(s.icon, color: s.color),
                  title: Text(s.label, style: text.titleSmall),
                  subtitle: Text(hints[s]!, style: text.bodySmall),
                  onTap: () => Navigator.pop(context, s),
                ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ),
        );
      },
    );
    if (choice != null) _set(r, i, choice);
  }

  Map<DoseStatus, int> _counts(List<(Resident, List<int>)> entries) {
    final c = {for (final s in DoseStatus.values) s: 0};
    for (final (r, idx) in entries) {
      for (final i in idx) {
        c[_statusOf(r, i)] = c[_statusOf(r, i)]! + 1;
      }
    }
    return c;
  }

  Future<void> _complete(List<(Resident, List<int>)> entries) async {
    final counts = _counts(entries);
    final pending = counts[DoseStatus.pending]!;
    if (pending > 0) {
      final go = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        backgroundColor: AppColors.ivory,
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$pending ${pending == 1 ? 'dose is' : 'doses are'} still pending',
                      style: text.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                      'Completing now marks them as missed and notifies the duty nurse.',
                      style: text.bodyMedium),
                  const SizedBox(height: AppSpacing.lg),
                  FlowBottomBar(
                    primaryLabel: 'Keep going',
                    onPrimary: () => Navigator.pop(context, false),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.attention,
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Mark as missed & complete'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
      if (go != true || !mounted) return;
      try {
        await Future.wait([
          for (final (r, idx) in entries)
            for (final i in idx)
              if (_statusOf(r, i) == DoseStatus.pending)
                _app.care.markDose(r, r.medications[i], DoseState.missed),
        ]);
      } catch (e) {
        if (mounted) showToast('$e', title: 'Not saved', tone: ToastTone.error);
        return;
      }
      if (!mounted) return;
    }
    final c = _counts(entries);
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop();
    showToast(
        '${c[DoseStatus.given]} given'
        '${c[DoseStatus.refused]! > 0 ? ', ${c[DoseStatus.refused]} refused' : ''}'
        '${c[DoseStatus.held]! > 0 ? ', ${c[DoseStatus.held]} held' : ''}'
        '${c[DoseStatus.missed]! > 0 ? ', ${c[DoseStatus.missed]} missed' : ''}',
        title: '${_slot.label} round complete',
        tone: c[DoseStatus.missed]! > 0 ? ToastTone.warning : ToastTone.success);
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context); // rebuild when doses change on any tablet
    final text = Theme.of(context).textTheme;
    final entries = _entries(present: true);
    final away = _entries(present: false);
    final counts = _counts(entries);
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    final done = total - counts[DoseStatus.pending]!;
    final visible = _pendingOnly
        ? entries
            .where((e) =>
                e.$2.any((i) => _statusOf(e.$1, i) == DoseStatus.pending))
            .toList()
        : entries;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                                size: 20),
                          ),
                          Expanded(
                            child: Text('Medication round',
                                style: text.titleMedium),
                          ),
                          Text(Formatters.relativeDay(DateTime.now()),
                              style: text.bodySmall),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter,
                          AppSpacing.md, AppSpacing.gutter, AppSpacing.md),
                      child: _SlotPicker(
                        value: _slot,
                        onChanged: (s) => setState(() => _slot = s),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: AppSpacing.pagePadding,
                      child: _ProgressPanel(
                        done: done,
                        total: total,
                        counts: counts,
                        slot: _slot,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter,
                          AppSpacing.xl, AppSpacing.gutter, AppSpacing.sm),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                                entries.length == 1 ? '1 resident' : '${entries.length} residents',
                                style: text.titleLarge),
                          ),
                          _HomeChip(
                            label: 'Pending only',
                            selected: _pendingOnly,
                            onTap: () =>
                                setState(() => _pendingOnly = !_pendingOnly),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (visible.isEmpty)
                    SliverToBoxAdapter(
                      child: EmptyState(
                        compact: true,
                        icon: total == 0
                            ? Icons.medication_outlined
                            : Icons.task_alt_rounded,
                        title: total == 0
                            ? 'No doses this round'
                            : 'Everything recorded',
                        message: total == 0
                            ? 'No medicines are scheduled for the ${_slot.label.toLowerCase()}.'
                            : 'Every dose in this round has been recorded.',
                      ),
                    )
                  else
                    SliverPadding(
                      padding: AppSpacing.pagePadding,
                      sliver: SliverList.separated(
                        itemCount: visible.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, n) {
                          final (r, idx) = visible[n];
                          return _ResidentDoses(
                            resident: r,
                            indexes: idx,
                            statusOf: (i) => _statusOf(r, i),
                            recordOf: (i) => _recordOf(r, i),
                            onToggle: (i) => _toggle(r, i),
                            onMore: (i) => _chooseStatus(r, i),
                          );
                        },
                      ),
                    ),
                  if (away.isNotEmpty)
                    SliverToBoxAdapter(
                      child: _AwayPanel(entries: away),
                    ),
                  const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xxl)),
                ],
              ),
            ),
            FlowBottomBar(
              primaryLabel: counts[DoseStatus.pending]! > 0
                  ? 'Complete round · ${counts[DoseStatus.pending]} pending'
                  : 'Complete round',
              onPrimary: () => _complete(entries),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ Pieces

class _SlotPicker extends StatelessWidget {
  const _SlotPicker({required this.value, required this.onChanged});

  final RoundSlot value;
  final ValueChanged<RoundSlot> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          for (final s in RoundSlot.values)
            Expanded(
              child: Semantics(
                selected: s == value,
                button: true,
                label: '${s.label} round',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(s);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: s == value ? AppColors.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      boxShadow: s == value
                          ? [
                              BoxShadow(
                                color: AppColors.forest.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      s.label,
                      style: text.labelLarge?.copyWith(
                        color: s == value
                            ? AppColors.charcoal
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HomeChip extends StatelessWidget {
  const _HomeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Semantics(
        selected: selected,
        child: Pressable(
          onTap: onTap,
          semanticLabel: label,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.forest : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                  color: selected ? AppColors.forest : AppColors.hairline),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: selected ? AppColors.ivory : AppColors.charcoal,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel({
    required this.done,
    required this.total,
    required this.counts,
    required this.slot,
  });

  final int done;
  final int total;
  final Map<DoseStatus, int> counts;
  final RoundSlot slot;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final pct = total == 0 ? 1.0 : done / total;
    final light = AppColors.ivory.withValues(alpha: 0.72);
    return Semantics(
      label: '$done of $total doses recorded',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.forest,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 72,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: pct),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: v,
                      strokeWidth: 7,
                      strokeCap: StrokeCap.round,
                      backgroundColor: AppColors.ivory.withValues(alpha: 0.12),
                      color: AppColors.gold,
                    ),
                    Center(
                      child: Text('${(v * 100).round()}%',
                          style: text.titleMedium
                              ?.copyWith(color: AppColors.ivory)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${slot.label.toUpperCase()} ROUND',
                      style: text.labelSmall?.copyWith(color: AppColors.gold)),
                  const SizedBox(height: 4),
                  Text('$done of $total doses',
                      style: text.titleLarge?.copyWith(color: AppColors.ivory)),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '${counts[DoseStatus.pending]} pending',
                      if (counts[DoseStatus.refused]! > 0)
                        '${counts[DoseStatus.refused]} refused',
                      if (counts[DoseStatus.held]! > 0)
                        '${counts[DoseStatus.held]} held',
                      if (counts[DoseStatus.missed]! > 0)
                        '${counts[DoseStatus.missed]} missed',
                    ].join(' · '),
                    style: text.bodySmall?.copyWith(color: light),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResidentDoses extends StatelessWidget {
  const _ResidentDoses({
    required this.resident,
    required this.indexes,
    required this.statusOf,
    required this.recordOf,
    required this.onToggle,
    required this.onMore,
  });

  final Resident resident;
  final List<int> indexes;
  final DoseStatus Function(int) statusOf;
  final DoseRecord? Function(int) recordOf;
  final ValueChanged<int> onToggle;
  final ValueChanged<int> onMore;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
            child: Row(
              children: [
                MonogramAvatar(
                    name: r.fullName, size: 40, background: r.careType.tint),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.displayName, style: text.titleSmall),
                      Text(r.room,
                          style: text.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                Tooltip(
                  message: r.mobility.label,
                  child:
                      Icon(r.mobility.icon, size: 20, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (r.allergies.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.attentionSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 16, color: AppColors.attention),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Allergy: ${r.allergies.join(', ')}',
                        style: text.labelMedium
                            ?.copyWith(color: AppColors.attention)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          for (final i in indexes) ...[
            const Divider(indent: 16, endIndent: 16),
            _DoseRow(
              med: r.medications[i],
              status: statusOf(i),
              record: recordOf(i),
              onTap: () => onToggle(i),
              onMore: () => onMore(i),
            ),
          ],
          const SizedBox(height: AppSpacing.xxs),
        ],
      ),
    );
  }
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({
    required this.med,
    required this.status,
    required this.onTap,
    required this.onMore,
    this.record,
  });

  final Medication med;
  final DoseStatus status;

  /// Who recorded it and when.
  final DoseRecord? record;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final time = Formatters.timeOfDay(med.time.hour, med.time.minute);
    final exception = status != DoseStatus.pending && status != DoseStatus.given;
    return Semantics(
      button: true,
      label: '${med.name} ${med.dose} at $time, ${status.label}. '
          'Tap to ${status == DoseStatus.given ? 'undo' : 'mark given'}. '
          'Long press for more options',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onMore,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 8, 4, 8),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(time,
                    style: text.labelLarge?.copyWith(fontSize: 13)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(med.name,
                        style: text.titleSmall?.copyWith(
                          decoration: status == DoseStatus.given
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: AppColors.muted,
                        )),
                    Text(
                        [
                          if (med.dose.isNotEmpty) med.dose,
                          if (med.form != MedicineForm.tablet) med.form.label,
                        ].join(' · '),
                        style: text.bodySmall),
                    if (med.instructions.isNotEmpty)
                      Text(med.instructions,
                          style: text.bodySmall?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDeep)),
                    if (record != null)
                      Text(
                        '${record!.state.label}'
                        '${record!.byName.isEmpty ? '' : ' by ${record!.byName.split(' ').first}'}'
                        '${record!.at == null ? '' : ' · ${Formatters.time(record!.at!)}'}',
                        style: text.bodySmall?.copyWith(
                            fontSize: 11.5, color: status.color),
                      ),
                  ],
                ),
              ),
              if (exception)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: status.background,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(status.label,
                      style:
                          text.labelMedium?.copyWith(color: status.color)),
                )
              else
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: Icon(
                    status.icon,
                    key: ValueKey(status),
                    size: 30,
                    color: status.color,
                  ),
                ),
              IconButton(
                tooltip: 'More options',
                onPressed: onMore,
                icon: const Icon(Icons.more_vert_rounded,
                    color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AwayPanel extends StatelessWidget {
  const _AwayPanel({required this.entries});

  final List<(Resident, List<int>)> entries;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.xl, AppSpacing.gutter, 0),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 18, color: AppColors.info),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text('Away from the home — not in this round',
                      style: text.labelLarge),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final (r, idx) in entries)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${r.displayName} · ${r.status.label} · ${idx.length} ${idx.length == 1 ? 'dose' : 'doses'}',
                  style: text.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
