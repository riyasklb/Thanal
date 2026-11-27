import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Hope Foundation mark — a sprout cradled by an open arc, drawn in gold
/// on forest green. Vector, so it stays crisp at any size.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.forest,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: CustomPaint(painter: _SproutPainter()),
    );
  }
}

class _SproutPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = AppColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = AppColors.gold;

    // Cradling arc (open hands)
    final arc = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.52), width: w * 0.56, height: h * 0.44);
    canvas.drawArc(arc, 0.25, 2.64, false, stroke);

    // Stem
    canvas.drawLine(
        Offset(w * 0.5, h * 0.70), Offset(w * 0.5, h * 0.40), stroke);

    // Leaves
    final left = Path()
      ..moveTo(w * 0.5, h * 0.48)
      ..quadraticBezierTo(w * 0.30, h * 0.46, w * 0.32, h * 0.28)
      ..quadraticBezierTo(w * 0.48, h * 0.30, w * 0.5, h * 0.48)
      ..close();
    final right = Path()
      ..moveTo(w * 0.5, h * 0.42)
      ..quadraticBezierTo(w * 0.70, h * 0.40, w * 0.69, h * 0.21)
      ..quadraticBezierTo(w * 0.53, h * 0.23, w * 0.5, h * 0.42)
      ..close();
    canvas.drawPath(left, fill);
    canvas.drawPath(right, fill);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
