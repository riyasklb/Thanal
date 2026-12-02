import 'package:flutter/material.dart';

import '../../../core/media/attachments.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/care/care_models.dart';
import '../../../data/models.dart';
import '../../../state/app_scope.dart';
import '../../../state/care_store.dart';
import '../../care/care_sheets.dart';
import '../sheets/medicine_sheets.dart';
import 'profile_parts.dart';

String _clock(TimeOfDay t) => Formatters.timeOfDay(t.hour, t.minute);
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// The resident's medicine chart and what was actually given over the last
/// days, in one card. Tap a medicine to change or stop it; "Give now" for
/// when-needed medicines. (The stock line shows only when
/// [medicineStockEnabled] is on.)
class MedicineChart extends StatelessWidget {
  const MedicineChart({super.key, required this.resident});
  final Resident resident;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    final editable = !r.hasLeft;
    final current = r.currentMedicines;
    final regular = [for (final m in current) if (!m.asNeeded) m]
      ..sort((a, b) => _first(a).compareTo(_first(b)));
    final sos = [for (final m in current) if (m.asNeeded) m];
    final past = r.pastMedicines;

    if (current.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_arrivalNote(r) case final note?)
            _ArrivalNote(text: note)
          else
            const SoftEmpty(
                icon: Icons.medication_outlined,
                text: 'No medicines on the chart. Add each one with its times — it then shows in the rounds.'),
          if (editable) ...[
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              key: const ValueKey('add-first-medicine'),
              onPressed: () => showMedicineSheet(context, r),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add a medicine'),
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50)),
            ),
          ],
          if (past.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _Past(resident: r, past: past),
          ],
        ],
      );
    }

    return LayoutBuilder(builder: (context, box) {
      // Seven days on a tablet, four on a phone.
      final n = box.maxWidth >= 640 ? 7 : 4;
      final today = _day(DateTime.now());
      final days = [for (var i = n - 1; i >= 0; i--) today.subtract(Duration(days: i))];
      final care = AppScope.of(context).care;
      final week = _WeekTally();
      for (final m in regular) {
        for (final t in m.times) {
          for (final d in days) {
            week.add(_DoseCell.of(care, r, m, t, d));
          }
        }
      }

      return Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (regular.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('EVERY DAY',
                          style: text.labelSmall
                              ?.copyWith(color: AppColors.goldDeep)),
                    ),
                    const SizedBox(width: 70),
                    for (final d in days)
                      SizedBox(
                        width: 34,
                        child: Column(
                          children: [
                            Text(
                                Formatters.weekdaysShort[d.weekday - 1]
                                    .substring(0, 2),
                                style: text.labelSmall?.copyWith(
                                    fontSize: 10,
                                    color: d == today ? AppColors.forest : null)),
                            Text('${d.day}',
                                style: text.labelMedium?.copyWith(
                                    fontWeight: d == today
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    color: d == today
                                        ? AppColors.forest
                                        : AppColors.textSecondary)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              for (final m in regular)
                _RegularRow(
                    resident: r,
                    medicine: m,
                    days: days,
                    editable: editable),
            ],
            if (sos.isNotEmpty) ...[
              Padding(
                padding: EdgeInsets.fromLTRB(14, regular.isEmpty ? 12 : 14, 14, 4),
                child: Text('WHEN NEEDED (SOS)',
                    style: text.labelSmall?.copyWith(color: AppColors.goldDeep)),
              ),
              for (final m in sos)
                _SosRow(resident: r, medicine: m, editable: editable),
            ],
            if (regular.isNotEmpty)
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.hairline)),
                ),
                child: Text(
                  week.summary(AppScope.of(context).care.trackingSince == null),
                  style: text.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: week.problems > 0
                          ? AppColors.warning
                          : AppColors.success),
                ),
              ),
            if (past.isNotEmpty)
              Container(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.hairline)),
                ),
                child: _Past(resident: r, past: past, flat: true),
              ),
          ],
        ),
      );
    });
  }

  static int _first(MedicinePlan m) =>
      m.times.isEmpty ? 9999 : m.times.first.hour * 60 + m.times.first.minute;

  /// What was written at admission, shown until the chart is set up.
  static String? _arrivalNote(Resident r) {
    for (final t in r.timeline) {
      if (t.title == 'Medicines on arrival' && t.detail.trim().isNotEmpty) {
        return t.detail.trim();
      }
    }
    return null;
  }
}

/// One dose on one day: what was recorded, or why there is nothing.
class _DoseCell {
  const _DoseCell(
      {this.rec,
      this.future = false,
      this.before = false,
      this.notOn = false,
      this.away = false});

  final DoseRecord? rec;
  final bool future;

  /// Before admission, before rounds were kept, or not on the chart then.
  final bool before;
  final bool notOn;

  /// Out at hospital when it was due.
  final bool away;

  /// Counts towards "given of due".
  bool get counts => !future && !before && !away;

  static _DoseCell of(CareStore care, Resident r, MedicinePlan m, TimeOfDay t,
      DateTime d) {
    final now = DateTime.now();
    final rec = care.dose(r.id, d, Medication(name: m.name, dose: m.dose, time: t));
    final due = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    final future = due.isAfter(now);
    final since = care.trackingSince;
    final notOn = !m.expected(d, t);
    final before = notOn ||
        d.isBefore(_day(r.admittedOn)) ||
        since == null ||
        d.isBefore(since);
    return _DoseCell(
      rec: rec,
      future: future,
      before: before,
      notOn: notOn,
      away: rec == null && !future && care.wasAwayAt(r.id, due),
    );
  }
}

/// Counts doses over the days shown, for the footer line.
class _WeekTally {
  int given = 0, notGiven = 0, due = 0;
  int get problems => notGiven + (due - given - notGiven);

  void add(_DoseCell c) {
    if (!c.counts) return;
    due++;
    if (c.rec?.state == DoseState.given) given++;
    if (c.rec != null && c.rec!.state != DoseState.given) notGiven++;
  }

  String summary(bool nothingYet) {
    if (due == 0) {
      return nothingYet
          ? 'Doses show here once the first round is saved.'
          : 'No doses due yet in these days.';
    }
    final missing = due - given - notGiven;
    return [
      '$given of $due doses given',
      if (notGiven > 0) '$notGiven refused or held',
      if (missing > 0) '$missing not recorded',
    ].join(' · ');
  }
}

class _RegularRow extends StatelessWidget {
  const _RegularRow({
    required this.resident,
    required this.medicine,
    required this.days,
    required this.editable,
  });
  final Resident resident;
  final MedicinePlan medicine;
  final List<DateTime> days;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final care = AppScope.of(context).care;
    final r = resident;
    final m = medicine;
    final now = DateTime.now();

    Widget cell(TimeOfDay t, DateTime d) {
      final c = _DoseCell.of(care, r, m, t, d);
      final rec = c.rec;
      final future = c.future, before = c.before, notOn = c.notOn, away = c.away;
      final (icon, color, bg) = rec != null
          ? (rec.state.icon, rec.state.color, rec.state.background)
          : away
              ? (Icons.local_hospital_outlined, AppColors.info, AppColors.infoSoft)
              : future || before
                  ? (null, AppColors.hairline, Colors.transparent)
                  : (Icons.remove_rounded, AppColors.muted, AppColors.cream);
      return Tooltip(
        message: rec == null
            ? (away
                ? 'In hospital'
                : notOn
                    ? 'Not on the chart that day'
                    : future
                        ? 'Later'
                        : before
                            ? 'Before rounds were kept here'
                            : 'Not recorded')
            : '${rec.state.label}${rec.byName.isEmpty ? '' : ' by ${rec.byName}'}'
                '${rec.at == null ? '' : ' · ${Formatters.time(rec.at!)}'}',
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: (future || before) && rec == null
                ? Border.all(color: AppColors.hairline)
                : null,
          ),
          child: icon == null ? null : Icon(icon, size: 16, color: color),
        ),
      );
    }

    final left = m.daysLeft(now);
    final course = m.endOn == null
        ? null
        : _day(m.startOn).isAfter(_day(now))
            ? 'Starts ${Formatters.relativeDay(m.startOn).toLowerCase()}'
            : left == 1
                ? 'Last day today'
                : 'Day ${_day(now).difference(_day(m.startOn)).inDays + 1} of '
                    '${_day(m.endOn!).difference(_day(m.startOn)).inDays + 1} · '
                    'last dose ${Formatters.dayDate(m.endOn!)}';
    final starts = m.endOn == null && _day(m.startOn).isAfter(_day(now))
        ? 'Starts ${Formatters.relativeDay(m.startOn).toLowerCase()}'
        : null;

    return InkWell(
      key: ValueKey('med-${m.name}'),
      onTap: editable ? () => showMedicineSheet(context, r, existing: m) : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.hairline)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              margin: const EdgeInsets.only(right: 10, top: 2),
              decoration: const BoxDecoration(
                  color: AppColors.sage, shape: BoxShape.circle),
              child: Icon(m.form.icon, size: 18, color: AppColors.forest),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(m.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(fontSize: 15)),
                      ),
                      if (m.prescriptionDocId != null)
                        _PaperIcon(resident: r, docId: m.prescriptionDocId!),
                    ],
                  ),
                  Text(
                    [
                      if (m.instructions.isNotEmpty) m.instructions,
                      if (m.purpose.isNotEmpty) m.purpose,
                      if (m.prescribedBy.isNotEmpty) m.prescribedBy,
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(fontSize: 12.5),
                  ),
                  if (course ?? starts case final c?)
                    Text(c,
                        style: text.bodySmall?.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.info)),
                  if (medicineStockEnabled) ...[
                    const SizedBox(height: 2),
                    StockLine(resident: r, medicine: m, tappable: editable),
                  ],
                ],
              ),
            ),
            Column(
              children: [
                for (final t in m.times)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 70,
                          child: Text(_clock(t),
                              textAlign: TextAlign.right,
                              style: text.labelMedium?.copyWith(
                                  color: AppColors.charcoal)),
                        ),
                        for (final d in days)
                          SizedBox(width: 34, child: Center(child: cell(t, d))),
                      ],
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

class _SosRow extends StatelessWidget {
  const _SosRow(
      {required this.resident, required this.medicine, required this.editable});
  final Resident resident;
  final MedicinePlan medicine;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = resident;
    final m = medicine;
    final today = givenToday(context, r, m);
    return InkWell(
      key: ValueKey('med-${m.name}'),
      onTap: editable ? () => showMedicineSheet(context, r, existing: m) : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.hairline)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              margin: const EdgeInsets.only(right: 10),
              decoration: const BoxDecoration(
                  color: AppColors.sand, shape: BoxShape.circle),
              child: Icon(m.form.icon, size: 18, color: AppColors.goldDeep),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.label, style: text.titleSmall?.copyWith(fontSize: 15)),
                  Text(
                    [
                      today.isEmpty
                          ? 'Not given today'
                          : 'Given ${today.length}× today · last ${_clock(today.last.due)}',
                      if (m.purpose.isNotEmpty) m.purpose,
                      if (m.instructions.isNotEmpty) m.instructions,
                    ].join(' · '),
                    style: text.bodySmall?.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (editable)
              FilledButton.tonalIcon(
                key: ValueKey('give-${m.name}'),
                onPressed: () => showGiveNowSheet(context, r, m),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Give now'),
              ),
          ],
        ),
      ),
    );
  }
}

/// "24 tablets · 12 days left" — tap to count the strip.
class StockLine extends StatelessWidget {
  const StockLine(
      {super.key,
      required this.resident,
      required this.medicine,
      this.tappable = true});
  final Resident resident;
  final MedicinePlan medicine;
  final bool tappable;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).care.stockOf(resident.id, medicine.name);
    final perDay = medicine.perDay;
    final String label;
    final Color c;
    if (s == null) {
      label = 'Count stock';
      c = AppColors.primary;
    } else {
      final d = s.daysLeft(perDay);
      label = perDay == 0
          ? '${s.count} ${s.unit} in hand'
          : '${s.count} ${s.unit} · $d day${d == 1 ? '' : 's'} left';
      c = perDay == 0
          ? AppColors.textSecondary
          : d <= 3
              ? AppColors.attention
              : d <= 7
                  ? AppColors.warning
                  : AppColors.success;
    }
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.inventory_2_outlined, size: 14, color: c),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: c)),
      ],
    );
    if (!tappable) return line;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => showStockSheet(
          context, resident, medicine.doseAt(DateTime.now())),
      child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4), child: line),
    );
  }
}

class _PaperIcon extends StatelessWidget {
  const _PaperIcon({required this.resident, required this.docId});
  final Resident resident;
  final String docId;

  @override
  Widget build(BuildContext context) {
    final doc = resident.attachments.where((a) => a.id == docId).firstOrNull;
    if (doc == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Prescription',
      visualDensity: VisualDensity.compact,
      onPressed: () => openAttachment(context, doc),
      icon: const Icon(Icons.receipt_long_outlined,
          size: 18, color: AppColors.primary),
    );
  }
}

class _Past extends StatefulWidget {
  const _Past({required this.resident, required this.past, this.flat = false});
  final Resident resident;
  final List<MedicinePlan> past;
  final bool flat;

  @override
  State<_Past> createState() => _PastState();
}

class _PastState extends State<_Past> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = widget.resident;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const ValueKey('past-medicines'),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                const Icon(Icons.history_rounded,
                    size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'Stopped and finished · ${widget.past.length}',
                      style: text.labelLarge
                          ?.copyWith(color: AppColors.textSecondary)),
                ),
                Icon(_open
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded),
              ],
            ),
          ),
        ),
        if (_open)
          for (final m in widget.past)
            InkWell(
              onTap: r.hasLeft ? null : () => showPastMedicineSheet(context, r, m),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(40, 6, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.label,
                              style: text.labelLarge?.copyWith(
                                  color: AppColors.textSecondary,
                                  decoration: TextDecoration.lineThrough)),
                          Text(
                            m.stoppedOn != null
                                ? 'Stopped ${Formatters.dayDate(m.stoppedOn!)}'
                                    '${m.stopReason.isEmpty ? '' : ' · ${m.stopReason}'}'
                                : 'Course finished ${Formatters.dayDate(m.endOn!)}',
                            style: text.bodySmall?.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (!r.hasLeft)
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.muted),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _ArrivalNote extends StatelessWidget {
  const _ArrivalNote({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.edit_note_rounded, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Written at admission',
                    style: t.labelLarge?.copyWith(color: AppColors.warning)),
                const SizedBox(height: 2),
                Text('“$text”',
                    style: t.bodyMedium?.copyWith(color: AppColors.charcoal)),
                const SizedBox(height: 4),
                Text('Add each one to the chart so it shows in the rounds.',
                    style: t.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
