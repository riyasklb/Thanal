import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Editorial illustration for the welcome section: a village at golden
/// hour, homes on the hillside and a small family walking together.
///
/// Abstract and dignified by design — no faces, no hardship imagery.
/// Replace with a consented photograph via `HeroSection(image: ...)`.
class HeroArtPainter extends CustomPainter {
  const HeroArtPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Sky — a restrained two-stop wash, forest to primary.
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF244A3F), AppColors.primary],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    // Sun with soft halos.
    final sun = Offset(w * 0.74, h * 0.40);
    final r = math.min(w, h) * 0.17;
    for (final (scale, alpha) in [(2.3, 0.06), (1.6, 0.10)]) {
      canvas.drawCircle(
          sun, r * scale, Paint()..color = AppColors.gold.withValues(alpha: alpha));
    }
    canvas.drawCircle(sun, r, Paint()..color = const Color(0xFFE2B66F));

    // Birds
    final bird = Paint()
      ..color = AppColors.ivory.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    void drawBird(double x, double y, double s) {
      final p = Path()
        ..moveTo(x - s, y)
        ..quadraticBezierTo(x - s * 0.5, y - s * 0.6, x, y)
        ..quadraticBezierTo(x + s * 0.5, y - s * 0.6, x + s, y);
      canvas.drawPath(p, bird);
    }

    drawBird(w * 0.22, h * 0.22, 7);
    drawBird(w * 0.30, h * 0.17, 5);
    drawBird(w * 0.36, h * 0.26, 4);

    // Far hills
    _hill(canvas, size, const Color(0xFF3A735C), [0.62, 0.50, 0.58, 0.48, 0.60]);
    // Mid hill
    _hill(canvas, size, const Color(0xFF2A604C), [0.74, 0.62, 0.68, 0.70, 0.64]);

    // Homes on the mid hill
    _home(canvas, Offset(w * 0.16, h * 0.655), 22, lit: true);
    _home(canvas, Offset(w * 0.27, h * 0.635), 17);
    _home(canvas, Offset(w * 0.52, h * 0.67), 19, lit: true);

    // Trees
    _tree(canvas, Offset(w * 0.40, h * 0.66), 16);
    _tree(canvas, Offset(w * 0.07, h * 0.70), 13);
    _tree(canvas, Offset(w * 0.90, h * 0.66), 18);

    // Foreground meadow
    _hill(canvas, size, AppColors.forest, [0.86, 0.80, 0.84, 0.78, 0.82]);

    // A path winding towards the homes
    final path = Path()
      ..moveTo(w * 0.42, h)
      ..quadraticBezierTo(w * 0.50, h * 0.88, w * 0.62, h * 0.82)
      ..lineTo(w * 0.66, h * 0.82)
      ..quadraticBezierTo(w * 0.58, h * 0.90, w * 0.56, h)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.gold.withValues(alpha: 0.22));

    // Family walking together (abstract figures)
    final base = h * 0.885;
    _figure(canvas, Offset(w * 0.70, base), 30, AppColors.ivory);
    _figure(canvas, Offset(w * 0.765, base + 1), 20, AppColors.gold);
    _figure(canvas, Offset(w * 0.825, base), 28, const Color(0xFFE6DFCC));
  }

  void _hill(Canvas canvas, Size size, Color color, List<double> ys) {
    final w = size.width;
    final h = size.height;
    final p = Path()..moveTo(0, h * ys.first);
    final step = w / (ys.length - 1);
    for (var i = 1; i < ys.length; i++) {
      final x0 = step * (i - 1);
      final x1 = step * i;
      p.cubicTo(x0 + step * 0.5, h * ys[i - 1], x1 - step * 0.5, h * ys[i],
          x1, h * ys[i]);
    }
    p
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  void _home(Canvas canvas, Offset bottomCenter, double s, {bool lit = false}) {
    final body = RRect.fromRectAndCorners(
      Rect.fromCenter(
        center: bottomCenter.translate(0, -s * 0.32),
        width: s,
        height: s * 0.64,
      ),
      bottomLeft: const Radius.circular(2),
      bottomRight: const Radius.circular(2),
    );
    canvas.drawRRect(body, Paint()..color = AppColors.ivory.withValues(alpha: 0.92));
    final roof = Path()
      ..moveTo(bottomCenter.dx - s * 0.62, bottomCenter.dy - s * 0.60)
      ..lineTo(bottomCenter.dx, bottomCenter.dy - s * 1.08)
      ..lineTo(bottomCenter.dx + s * 0.62, bottomCenter.dy - s * 0.60)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFC98A3D));
    final door = Rect.fromLTWH(bottomCenter.dx - s * 0.11,
        bottomCenter.dy - s * 0.34, s * 0.22, s * 0.34);
    canvas.drawRect(
        door, Paint()..color = lit ? AppColors.gold : AppColors.primary);
  }

  void _tree(Canvas canvas, Offset base, double s) {
    canvas.drawLine(
      base,
      base.translate(0, -s * 0.5),
      Paint()
        ..color = const Color(0xFF1E3D34)
        ..strokeWidth = 2,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: base.translate(0, -s * 0.95), width: s * 0.8, height: s * 1.2),
      Paint()..color = const Color(0xFF1F5040),
    );
  }

  void _figure(Canvas canvas, Offset feet, double height, Color color) {
    final paint = Paint()..color = color;
    final headR = height * 0.15;
    final bodyH = height * 0.62;
    final bodyW = height * 0.40;
    canvas.drawCircle(feet.translate(0, -bodyH - headR * 1.35), headR, paint);
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(feet.dx - bodyW / 2, feet.dy - bodyH, bodyW, bodyH),
      topLeft: Radius.circular(bodyW / 2),
      topRight: Radius.circular(bodyW / 2),
      bottomLeft: const Radius.circular(3),
      bottomRight: const Radius.circular(3),
    );
    canvas.drawRRect(body, paint);
  }

  @override
  bool shouldRepaint(covariant HeroArtPainter oldDelegate) => false;
}
