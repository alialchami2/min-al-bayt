import 'package:flutter/material.dart';

import 'app_design.dart';

class DishGlyph extends StatelessWidget {
  const DishGlyph({super.key, this.size = 20, this.color = AppDesign.featured});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _DishPainter(color));
}

class _DishPainter extends CustomPainter {
  const _DishPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round;

    final steam = Path()
      ..moveTo(9, 8)
      ..cubicTo(5.5, 5.5, 11, 4.5, 8.5, 2)
      ..moveTo(14.5, 8)
      ..cubicTo(11.5, 6, 16, 5.5, 15, 3.5);
    canvas.drawPath(steam, stroke);
    canvas.drawOval(const Rect.fromLTWH(2, 10.1, 20, 10.4), stroke);
    final rim = Path()
      ..moveTo(6.6, 15.1)
      ..cubicTo(8.7, 17.7, 15.3, 18.1, 17.4, 15.1);
    canvas.drawPath(rim, stroke);
  }

  @override
  bool shouldRepaint(_DishPainter oldDelegate) => oldDelegate.color != color;
}
