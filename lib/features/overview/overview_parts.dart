import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/network/network_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/resident_avatar.dart';
import '../../data/care/care_models.dart';
import '../../data/models.dart';
import '../../data/rooms/room.dart';
import 'overview_period.dart';

// ============================================================ trend line

/// A small trend line for a number tile: soft fill, the latest point marked.
/// Draws itself in from the left whenever the numbers change.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    required this.color,
    this.height = 38,
  });

  final List<double> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(height: height);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(Object.hashAll(values)),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _SparkPainter(values, color, t),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color, this.t);

  final List<double> values;
  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final top = values.reduce(math.max);
    final n = values.length;
    Offset at(int i) {
      final v = top <= 0 ? 0.0 : values[i] / top;
      return Offset(i * w / (n - 1), h - 4 - v * (h - 10));
    }

    final pts = [for (var i = 0; i < n; i++) at(i)];
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < n; i++) {
      final a = pts[i - 1], b = pts[i];
      final mid = (a.dx + b.dx) / 2;
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w * t + 4, h));
    final fill = Path.from(line)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: top <= 0 ? 0.3 : 1),
    );
    canvas.restore();

    if (t > 0.97) {
      final last = pts.last;
      canvas.drawCircle(last, 4.6, Paint()..color = Colors.white);
      canvas.drawCircle(last, 3.2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.t != t || old.color != color || old.values != values;
}

// ========================================================= period switch

/// Today · This week · This month — a sliding pill.
class PeriodSwitch extends StatelessWidget {
  const PeriodSwitch({super.key, required this.value, required this.onChanged});

  final OverviewPeriod value;
  final ValueChanged<OverviewPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    const all = OverviewPeriod.values;
    final i = all.indexOf(value);
    return Container(
      width: 336,
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment(-1 + 2 * i / (all.length - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / all.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.forest,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.forest.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final p in all)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: p == value,
                    child: InkWell(
                      key: ValueKey('period-${p.name}'),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      onTap: () => onChanged(p),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p == value
                                ? AppColors.ivory
                                : AppColors.textSecondary,
                          ),
                          child: Text(p.label),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ========================================================== updated chip

/// "● Updated 2 min ago" on the green header — tap to refresh. Shows when
/// the numbers last came in, and says so plainly when offline.
class UpdatedChip extends StatefulWidget {
  const UpdatedChip({super.key, required this.at, required this.onRefresh});

  final DateTime? at;
  final Future<void> Function() onRefresh;

  @override
  State<UpdatedChip> createState() => _UpdatedChipState();
}

class _UpdatedChipState extends State<UpdatedChip>
    with SingleTickerProviderStateMixin {
  final _net = NetworkStatus.instance;
  late final _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat();
  Timer? _tick;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _net.addListener(_rebuild);
    // Keep "2 min ago" honest without anything else changing.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => _rebuild());
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    _pulse.dispose();
    _net.removeListener(_rebuild);
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = _net.online;
    final at = widget.at;
    final when = at == null ? 'just now' : _ago(at);
    final label = _busy
        ? 'Updating…'
        : online
            ? 'Updated $when'
            : 'Offline · updated $when';
    final dot = online ? const Color(0xFF7BE0A6) : AppColors.goldLight;
    return Semantics(
      button: true,
      label: '$label. Tap to refresh.',
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('overview-refresh'),
        onTap: _refresh,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: _busy
                    ? const CircularProgressIndicator(
                        strokeWidth: 1.8, color: AppColors.ivory)
                    : AnimatedBuilder(
                        animation: _pulse,
                        builder: (context, _) => CustomPaint(
                          painter: _PulsePainter(
                              online ? _pulse.value : 0, dot),
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ivory.withValues(alpha: 0.92))),
              const SizedBox(width: 6),
              Icon(Icons.refresh_rounded,
                  size: 15, color: AppColors.ivory.withValues(alpha: 0.7)),
            ],
          ),
        ),
      ),
    );
  }

  static String _ago(DateTime t) {
    final m = DateTime.now().difference(t).inMinutes;
    if (m < 1) return 'just now';
    if (m < 60) return '$m min ago';
    final h = m ~/ 60;
    if (h < 24) return '$h hr ago';
    return Formatters.relativeDay(t).toLowerCase();
  }
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (t > 0) {
      canvas.drawCircle(c, 3.5 + 4 * t,
          Paint()..color = color.withValues(alpha: 0.45 * (1 - t)));
    }
    canvas.drawCircle(c, 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.t != t || old.color != color;
}

// ================================================================= beds

/// Beds by building: a ring with the free beds, then one bar per building.
class BedsSummary extends StatelessWidget {
  const BedsSummary({super.key, required this.board});

  final BedBoard board;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final groups = _Building.group(board);
    if (groups.isEmpty) {
      return Text('No rooms with beds yet. Add them in Rooms & beds.',
          style: text.bodySmall);
    }
    final total = board.beds, used = board.inUse, free = board.free;
    final fill = total == 0 ? 0.0 : (used / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 92,
              height: 92,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: fill),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => CustomPaint(
                  painter: _RingPainter(v),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$free',
                            style: AppTypography.stat(26)
                                .copyWith(color: AppColors.forest)),
                        Text('free',
                            style: text.bodySmall?.copyWith(fontSize: 11.5)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$used of $total beds in use',
                      style: text.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '${(fill * 100).round()}% full',
                      if (board.away > 0) '${board.away} away tonight',
                      if (board.closedBeds > 0)
                        '${board.closedBeds} in closed rooms',
                    ].join(' · '),
                    style: text.bodySmall,
                  ),
                  if (board.needsBed.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _Chip(
                      icon: Icons.warning_amber_rounded,
                      text:
                          '${board.needsBed.length} resident${board.needsBed.length == 1 ? '' : 's'} without a bed',
                      color: AppColors.warning,
                      soft: AppColors.warningSoft,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final g in groups) _BuildingRow(g),
      ],
    );
  }
}

class _Building {
  _Building(this.name);
  final String name;
  int beds = 0, used = 0, away = 0, free = 0;
  bool allClosed = true;

  static List<_Building> group(BedBoard board) {
    final by = <String, _Building>{};
    for (final u in board.sleeping) {
      final r = u.room;
      final name = r.block.trim().isEmpty ? r.name : r.block.trim();
      final b = by[name] ??= _Building(name);
      b.beds += u.beds;
      b.used += u.inUse;
      b.away += u.away;
      b.free += u.free;
      if (!r.closed) b.allClosed = false;
    }
    return by.values.toList()
      ..sort((a, b) => b.beds.compareTo(a.beds));
  }
}

class _BuildingRow extends StatelessWidget {
  const _BuildingRow(this.b);
  final _Building b;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fill = b.beds == 0 ? 0.0 : (b.used / b.beds).clamp(0.0, 1.0);
    final (badge, fg, bg) = b.allClosed
        ? ('Closed', AppColors.textSecondary, AppColors.neutralSoft)
        : b.free == 0
            ? ('Full', AppColors.attention, AppColors.attentionSoft)
            : ('${b.free} free', AppColors.success, AppColors.successSoft);
    final bar = fill >= 1
        ? AppColors.attention
        : fill >= 0.85
            ? AppColors.gold
            : AppColors.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(b.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelLarge?.copyWith(fontSize: 14)),
              ),
              Text('${b.used}/${b.beds}',
                  style: text.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()])),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Text(badge,
                    style: TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fill),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 7,
                backgroundColor: AppColors.cream,
                color: bar,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fill);
  final double fill;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(
        center: size.center(Offset.zero), radius: size.shortestSide / 2 - 6);
    canvas.drawArc(
        r,
        0,
        2 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..color = AppColors.successSoft);
    canvas.drawArc(
        r,
        -math.pi / 2,
        2 * math.pi * fill,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..shader = const SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: 3 * math.pi / 2,
            colors: [AppColors.primary, AppColors.gold],
            transform: GradientRotation(-math.pi / 2),
          ).createShader(r));
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fill != fill;
}

class _Chip extends StatelessWidget {
  const _Chip(
      {required this.icon,
      required this.text,
      required this.color,
      required this.soft});
  final IconData icon;
  final String text;
  final Color color;
  final Color soft;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: soft, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600, color: color)),
            ),
          ],
        ),
      );
}

// ===================================================== out of the house

/// One person who is away: in hospital (with the trip) or on leave.
class AwayEntry {
  const AwayEntry({required this.resident, this.trip, this.note});

  final Resident resident;
  final HospitalTrip? trip;

  /// For leave: the latest note about it ("Went home on 10-day leave").
  final ActivityItem? note;

  bool get inHospital => resident.status == ResidentStatus.hospital;

  static List<AwayEntry> collect(
      List<Resident> residents, HospitalTrip? Function(String id)? tripFor) {
    final out = <AwayEntry>[];
    for (final r in residents) {
      if (r.status == ResidentStatus.hospital) {
        out.add(AwayEntry(resident: r, trip: tripFor?.call(r.id)));
      } else if (r.status == ResidentStatus.leave) {
        final notes = r.timeline
            .where((t) => t.title.toLowerCase().contains('leave'))
            .toList()
          ..sort((a, b) => b.at.compareTo(a.at));
        out.add(AwayEntry(resident: r, note: notes.firstOrNull));
      }
    }
    // Overdue first, then hospital before leave, then longest away.
    int rank(AwayEntry e) => e.overdue(DateTime.now()) ? 0 : e.inHospital ? 1 : 2;
    out.sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      if (c != 0) return c;
      return (a.since ?? DateTime.now()).compareTo(b.since ?? DateTime.now());
    });
    return out;
  }

  DateTime? get since => trip?.leftAt ?? note?.at;

  bool overdue(DateTime now) {
    final back = trip?.expectedBack;
    if (back == null) return false;
    return DateTime(now.year, now.month, now.day)
        .isAfter(DateTime(back.year, back.month, back.day));
  }
}

class AwayList extends StatelessWidget {
  const AwayList({super.key, required this.items, required this.onOpen});

  final List<AwayEntry> items;
  final void Function(Resident r) onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (items.isEmpty) {
      return Row(
        children: [
          const Icon(Icons.home_rounded, color: AppColors.success),
          const SizedBox(width: 10),
          Expanded(
              child: Text('Everyone is home today.', style: text.bodyMedium)),
        ],
      );
    }
    final now = DateTime.now();
    return Column(
      children: [
        for (final e in items.take(8))
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onOpen(e.resident),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  ResidentAvatar(resident: e.resident, size: 40, showStatus: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.resident.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelLarge?.copyWith(fontSize: 14)),
                        Text(_detail(e, now),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _badge(e, now),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static String _detail(AwayEntry e, DateTime now) {
    final since = e.since;
    final days = since == null
        ? null
        : DateTime(now.year, now.month, now.day)
            .difference(DateTime(since.year, since.month, since.day))
            .inDays;
    final how = days == null
        ? null
        : days == 0
            ? 'since today'
            : days == 1
                ? 'since yesterday'
                : '$days days';
    if (e.inHospital) {
      return [e.trip?.hospital ?? 'In hospital', ?how].join(' · ');
    }
    return [e.note?.title ?? 'On leave', ?how].join(' · ');
  }

  static Widget _badge(AwayEntry e, DateTime now) {
    final back = e.trip?.expectedBack;
    final (label, fg, bg) = e.overdue(now)
        ? ('Overdue', AppColors.attention, AppColors.attentionSoft)
        : back != null
            ? ('Back ${_day(back, now)}', AppColors.info, AppColors.infoSoft)
            : e.inHospital
                ? ('Hospital', AppColors.attention, AppColors.attentionSoft)
                : ('On leave', AppColors.info, AppColors.infoSoft);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
          color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(label,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
    );
  }

  static String _day(DateTime d, DateTime now) {
    final diff = DateTime(d.year, d.month, d.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    if (diff == 0) return 'today';
    if (diff == 1) return 'tomorrow';
    if (diff < 7) {
      const w = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return w[d.weekday - 1];
    }
    return Formatters.shortDate(d);
  }
}
