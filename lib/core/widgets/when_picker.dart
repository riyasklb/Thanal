import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/formatters.dart';

/// Thanal's date picker: quick choices ("Today", "Yesterday"…), a calendar,
/// and a big, readable summary of what is chosen. A card on tablets, a
/// bottom sheet on phones.
Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
  String title = 'Choose a day',
}) =>
    _show(context,
        initial: initial,
        first: first,
        last: last,
        title: title,
        withTime: false);

/// Same as [pickDate] plus the time of day, with one-tap times (Now,
/// Morning, Noon…). Times outside [first]–[last] can't be chosen, so a
/// "when did it happen" can never land in the future.
Future<DateTime?> pickDateTime(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
  String title = 'When?',
}) =>
    _show(context,
        initial: initial,
        first: first,
        last: last,
        title: title,
        withTime: true);

Future<DateTime?> _show(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
  required String title,
  required bool withTime,
}) {
  final start = initial.isBefore(first)
      ? first
      : initial.isAfter(last)
          ? last
          : initial;
  final wide = MediaQuery.sizeOf(context).width >= 640;
  Widget panel() => _WhenPanel(
        initial: start,
        first: first,
        last: last,
        title: title,
        withTime: withTime,
        wide: wide,
      );
  if (wide) {
    return showDialog<DateTime>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xxl)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: panel(),
        ),
      ),
    );
  }
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (_) => panel(),
  );
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class _WhenPanel extends StatefulWidget {
  const _WhenPanel({
    required this.initial,
    required this.first,
    required this.last,
    required this.title,
    required this.withTime,
    required this.wide,
  });

  final DateTime initial;
  final DateTime first;
  final DateTime last;
  final String title;
  final bool withTime;
  final bool wide;

  @override
  State<_WhenPanel> createState() => _WhenPanelState();
}

class _WhenPanelState extends State<_WhenPanel> {
  late DateTime _day = _dateOnly(widget.initial);
  late TimeOfDay _time = TimeOfDay.fromDateTime(widget.initial);

  /// Bumped when a quick choice jumps to another day, so the calendar
  /// shows that day's month.
  int _jump = 0;

  static const _summaryWidth = 260.0;

  DateTime get _firstDay => _dateOnly(widget.first);
  DateTime get _lastDay => _dateOnly(widget.last);

  DateTime _at(DateTime day, TimeOfDay t) =>
      DateTime(day.year, day.month, day.day, t.hour, t.minute);

  DateTime get _value => widget.withTime ? _at(_day, _time) : _day;

  bool _dayOk(DateTime d) => !d.isBefore(_firstDay) && !d.isAfter(_lastDay);

  bool _timeOk(DateTime day, TimeOfDay t) {
    final v = _at(day, t);
    return !v.isBefore(widget.first) && !v.isAfter(widget.last);
  }

  /// Why the chosen moment can't be used, or null if it can.
  String? get _problem {
    if (!widget.withTime) return null;
    final v = _value;
    if (v.isAfter(widget.last)) {
      final soon = widget.last.difference(DateTime.now()).inMinutes.abs() < 2;
      return soon
          ? 'That time hasn’t come yet — choose an earlier time.'
          : 'Choose a time before ${Formatters.dayDate(widget.last)}, '
              '${Formatters.time(widget.last)}.';
    }
    if (v.isBefore(widget.first)) {
      return 'Choose a time after ${Formatters.dayDate(widget.first)}, '
          '${Formatters.time(widget.first)}.';
    }
    return null;
  }

  // ---------------------------------------------------------- Quick choices

  List<(String, DateTime)> get _quickDays {
    final today = _dateOnly(DateTime.now());
    return [
      ('Today', today),
      ('Yesterday', today.subtract(const Duration(days: 1))),
      ('2 days ago', today.subtract(const Duration(days: 2))),
      ('Tomorrow', today.add(const Duration(days: 1))),
      ('In a week', today.add(const Duration(days: 7))),
    ].where((q) => _dayOk(q.$2)).take(4).toList();
  }

  static const _quickTimes = [
    ('Morning', TimeOfDay(hour: 8, minute: 0)),
    ('Noon', TimeOfDay(hour: 12, minute: 0)),
    ('Afternoon', TimeOfDay(hour: 15, minute: 0)),
    ('Evening', TimeOfDay(hour: 18, minute: 0)),
    ('Night', TimeOfDay(hour: 21, minute: 0)),
  ];

  void _chooseDay(DateTime d, {bool jump = false}) => setState(() {
        _day = _dateOnly(d);
        if (jump) _jump++;
        // Moving to today with a time that hasn't come yet: use "now".
        if (widget.withTime && !_timeOk(_day, _time)) {
          final now = TimeOfDay.now();
          if (_timeOk(_day, now)) _time = now;
        }
      });

  Future<void> _otherTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Choose the time',
    );
    if (t != null) setState(() => _time = t);
  }

  // ----------------------------------------------------------------- Build

  @override
  Widget build(BuildContext context) {
    final body = _body(context);
    if (widget.wide) {
      // The calendar scrolls, so no IntrinsicHeight: the body sets the
      // height and the green panel fills it.
      return Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: _summaryWidth),
            child: SingleChildScrollView(child: body),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: _summaryWidth,
            child: _summary(context, tall: true),
          ),
        ],
      );
    }
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_summary(context, tall: false), body],
      ),
    );
  }

  /// The green panel: what is chosen, in big words.
  Widget _summary(BuildContext context, {required bool tall}) {
    final text = Theme.of(context).textTheme;
    final d = _day;
    final weekday = Formatters.longDate(d).split(',').first;
    final dayMonth = '${d.day} ${Formatters.longDate(d).split(' ').last}';
    final rel = _relative(d);

    final date = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(weekday,
            style: text.titleMedium?.copyWith(
                color: AppColors.ivory.withValues(alpha: 0.85),
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 2),
        Text(dayMonth,
            style: AppTypography.serif(tall ? 38 : 30, color: AppColors.ivory)),
        Text('${d.year}',
            style: text.bodyMedium
                ?.copyWith(color: AppColors.ivory.withValues(alpha: 0.6))),
      ],
    );
    final time = widget.withTime
        ? Text(Formatters.timeOfDay(_time.hour, _time.minute),
            style: AppTypography.stat(tall ? 30 : 24)
                .copyWith(color: AppColors.sun))
        : null;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.ivory.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(rel,
          style: text.labelMedium?.copyWith(
              color: AppColors.ivory, fontWeight: FontWeight.w600)),
    );
    final label = Text(widget.title.toUpperCase(),
        style: text.labelMedium?.copyWith(
            color: AppColors.goldLight,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700));

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.greenGradient),
      padding: EdgeInsets.fromLTRB(24, tall ? 28 : 22, 24, tall ? 28 : 20),
      child: tall
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                const SizedBox(height: 22),
                date,
                const SizedBox(height: 12),
                pill,
                if (time != null) ...[
                  const SizedBox(height: 26),
                  Text('AT',
                      style: text.labelSmall?.copyWith(
                          color: AppColors.ivory.withValues(alpha: 0.6),
                          letterSpacing: 1.4)),
                  const SizedBox(height: 2),
                  time,
                ],
                const Spacer(),
                Icon(widget.withTime
                        ? Icons.schedule_rounded
                        : Icons.event_available_outlined,
                    color: AppColors.ivory.withValues(alpha: 0.25), size: 40),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: date),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [?time, const SizedBox(height: 6), pill],
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _body(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final quick = _quickDays;
    final problem = _problem;
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(_day, now);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (quick.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final q in quick)
                  _Chip(
                    label: q.$1,
                    selected: DateUtils.isSameDay(_day, q.$2),
                    onTap: () => _chooseDay(q.$2, jump: true),
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          SizedBox(
            height: 300,
            child: CalendarDatePicker(
              key: ValueKey(_jump),
              initialDate: _day,
              firstDate: _firstDay,
              lastDate: _lastDay,
              currentDate: now,
              onDateChanged: _chooseDay,
            ),
          ),
          if (widget.withTime) ...[
            const Divider(height: 20),
            Text('Time', style: text.titleSmall),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isToday && _timeOk(_day, TimeOfDay.fromDateTime(now)))
                  _Chip(
                    label: 'Now',
                    icon: Icons.bolt_rounded,
                    selected: _time.hour == now.hour &&
                        (_time.minute - now.minute).abs() <= 1,
                    onTap: () =>
                        setState(() => _time = TimeOfDay.fromDateTime(now)),
                  ),
                for (final q in _quickTimes)
                  _Chip(
                    label: '${q.$1} · ${Formatters.timeOfDay(q.$2.hour, q.$2.minute)}',
                    selected: _time == q.$2,
                    enabled: _timeOk(_day, q.$2),
                    onTap: () => setState(() => _time = q.$2),
                  ),
                _Chip(
                  label: 'Other time',
                  icon: Icons.edit_outlined,
                  selected: false,
                  onTap: _otherTime,
                ),
              ],
            ),
          ],
          if (problem != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 18, color: AppColors.attention),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(problem,
                      style: text.bodySmall
                          ?.copyWith(color: AppColors.attention)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary),
                child: const Text('Cancel'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed:
                    problem == null ? () => Navigator.pop(context, _value) : null,
                icon: const Icon(Icons.check_rounded, size: 20),
                label: Text(_doneLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.forest,
                  foregroundColor: AppColors.ivory,
                  minimumSize: const Size(0, 50),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// "Use today, 5:55 PM" / "Use Tue, 2 Dec".
  String get _doneLabel {
    final day = DateUtils.isSameDay(_day, DateTime.now())
        ? 'today'
        : Formatters.dayDate(_day);
    return widget.withTime
        ? 'Use $day, ${Formatters.timeOfDay(_time.hour, _time.minute)}'
        : 'Use $day';
  }

  /// "Today", "Yesterday", "3 days ago", "In 5 days", "In 2 months".
  static String _relative(DateTime d) {
    final days = _dateOnly(d).difference(_dateOnly(DateTime.now())).inDays;
    if (days == 0) return 'Today';
    if (days == -1) return 'Yesterday';
    if (days == 1) return 'Tomorrow';
    final n = days.abs();
    final words = n < 14
        ? '$n days'
        : n < 60
            ? '${n ~/ 7} weeks'
            : n < 730
                ? '${n ~/ 30} months'
                : '${n ~/ 365} years';
    return days < 0 ? '$words ago' : 'In $words';
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
    this.icon,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = selected ? AppColors.ivory : AppColors.charcoal;
    return Opacity(
      opacity: enabled ? 1 : 0.38,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        child: Material(
          color: selected ? AppColors.forest : AppColors.surface,
          shape: StadiumBorder(
            side: BorderSide(
                color: selected ? AppColors.forest : AppColors.hairline),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: enabled ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: selected ? AppColors.sun : AppColors.primary),
                    const SizedBox(width: 6),
                  ],
                  Text(label,
                      style: text.labelLarge?.copyWith(
                          color: fg, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
