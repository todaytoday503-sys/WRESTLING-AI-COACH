import 'package:flutter/material.dart';

/// Minimal WAC identity: a single W monogram, red on the left and blue on
/// the right. No background, wrestlers, flames, text, or decorative elements.
class WacBrandMark extends StatelessWidget {
  final double size;

  const WacBrandMark({super.key, this.size = 120});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _WacBrandPainter()),
      );
}

class _WacBrandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 120;
    final sy = size.height / 120;
    canvas.save();
    canvas.scale(sx, sy);

    final red = Paint()
      ..color = const Color(0xFFFF3B30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final blue = Paint()
      ..color = const Color(0xFF087CFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final leftHalf = Path()
      ..moveTo(14, 28)
      ..lineTo(32, 88)
      ..lineTo(60, 45);
    final rightHalf = Path()
      ..moveTo(60, 45)
      ..lineTo(88, 88)
      ..lineTo(106, 28);

    canvas.drawPath(leftHalf, red);
    canvas.drawPath(rightHalf, blue);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WacBrandPainter oldDelegate) => false;
}
