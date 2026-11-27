import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models.dart';

enum VitalMetric {
  bp('Blood pressure', 'mmHg', 90, 140),
  sugar('Sugar', 'mg/dL', 70, 180),
  spo2('SpO₂', '%', 94, 100),
  weight('Weight', 'kg', null, null);

  const VitalMetric(this.label, this.unit, this.low, this.high);

  final String label;
  final String unit;
  final num? low;
  final num? high;

  List<double?> primary(List<Vitals> h) => [
        for (final v in h)
          switch (this) {
            VitalMetric.bp => v.systolic?.toDouble(),
            VitalMetric.sugar => v.sugar?.toDouble(),
            VitalMetric.spo2 => v.spo2?.toDouble(),
            VitalMetric.weight => v.weight,
          },
      ];

  List<double?>? secondary(List<Vitals> h) => this == VitalMetric.bp
      ? [for (final v in h) v.diastolic?.toDouble()]
      : null;
}

/// Lightweight line chart with a shaded "normal range" band.
class VitalsChart extends StatelessWidget {
  const VitalsChart({super.key, required this.history, required this.metric});

  final List<Vitals> history;
  final VitalMetric metric;

  @override
  Widget build(BuildContext context) {
    final h = history.length > 14
        ? history.sublist(history.length - 14)
        : history;
    return Semantics(
      label: '${metric.label} trend over ${h.length} readings',
      child: SizedBox(
        height: 150,
        child: CustomPaint(
          size: Size.infinite,
          painter: _ChartPainter(
            dates: [for (final v in h) v.takenAt],
            a: metric.primary(h),
            b: metric.secondary(h),
            low: metric.low?.toDouble(),
            high: metric.high?.toDouble(),
            labelStyle: Theme.of(context)
                .textTheme
                .bodySmall!
                .copyWith(fontSize: 10, color: AppColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.dates,
    required this.a,
    required this.b,
    required this.low,
    required this.high,
    required this.labelStyle,
  });

  final List<DateTime> dates;
  final List<double?> a;
  final List<double?>? b;
  final double? low;
  final double? high;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [...a, ...?b].whereType<double>().toList();
    if (values.isEmpty) return;
    var minV = values.reduce(math.min);
    var maxV = values.reduce(math.max);
    if (low != null) minV = math.min(minV, low!);
    if (high != null) maxV = math.max(maxV, high!);
    final pad = (maxV - minV) * 0.12 + 1;
    minV -= pad;
    maxV += pad;

    const left = 30.0, bottom = 18.0, top = 6.0;
    final w = size.width - left;
    final hgt = size.height - bottom - top;
    double x(int i) => left + (a.length == 1 ? w / 2 : w * i / (a.length - 1));
    double y(double v) => top + hgt * (1 - (v - minV) / (maxV - minV));

    // Normal band
    if (low != null && high != null) {
      canvas.drawRect(
        Rect.fromLTRB(left, y(high!), size.width, y(low!)),
        Paint()..color = AppColors.successSoft.withValues(alpha: 0.7),
      );
    }

    // Axis labels
    void label(String s, Offset o, {TextAlign align = TextAlign.left}) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: labelStyle),
        textDirection: TextDirection.ltr,
        textAlign: align,
      )..layout();
      tp.paint(canvas, o);
    }

    for (final v in [maxV - pad, minV + pad]) {
      label(v.round().toString(), Offset(0, y(v) - 6));
      canvas.drawLine(
          Offset(left, y(v)),
          Offset(size.width, y(v)),
          Paint()
            ..color = AppColors.hairline
            ..strokeWidth = 1);
    }
    if (dates.isNotEmpty) {
      label(Formatters.shortDate(dates.first), Offset(left, size.height - 13));
      final last = Formatters.shortDate(dates.last);
      final tp = TextPainter(
          text: TextSpan(text: last, style: labelStyle),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(size.width - tp.width, size.height - 13));
    }

    void series(List<double?> s, Color color, {bool fill = false}) {
      final path = Path();
      var started = false;
      final pts = <Offset>[];
      for (var i = 0; i < s.length; i++) {
        final v = s[i];
        if (v == null) continue;
        final p = Offset(x(i), y(v));
        pts.add(p);
        started ? path.lineTo(p.dx, p.dy) : path.moveTo(p.dx, p.dy);
        started = true;
      }
      if (pts.isEmpty) return;
      if (fill) {
        final area = Path.from(path)
          ..lineTo(pts.last.dx, top + hgt)
          ..lineTo(pts.first.dx, top + hgt)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)],
            ).createShader(Rect.fromLTWH(0, top, size.width, hgt)),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      for (final p in pts) {
        canvas.drawCircle(p, 2.4, Paint()..color = color);
      }
      final lastP = pts.last;
      canvas.drawCircle(lastP, 5, Paint()..color = Colors.white);
      canvas.drawCircle(lastP, 3.6, Paint()..color = color);
    }

    series(a, AppColors.forest, fill: true);
    if (b != null) series(b!, AppColors.gold);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) =>
      old.a != a || old.b != b || old.dates != dates;
}
