import 'package:flutter/material.dart';

/// Compact vector identity for WAC: two wrestlers with red/blue flame energy.
/// Kept vector-based so it stays crisp at launcher and in-app sizes.
class WacBrandMark extends StatelessWidget {
  final double size;
  const WacBrandMark({super.key, this.size = 120});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size * .78,
        child: CustomPaint(painter: _WacBrandPainter()),
      );
}

class _WacBrandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final sx = s.width / 240, sy = s.height / 188;
    canvas.save();
    canvas.scale(sx, sy);

    final red = const Color(0xFFFF3B30);
    final orange = const Color(0xFFFFA51F);
    final blue = const Color(0xFF087CFF);
    final cyan = const Color(0xFF43E8FF);
    final white = const Color(0xFFF4F8FF);

    Paint fill(Color c) => Paint()..color = c..style = PaintingStyle.fill;
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Fire/brain energy above each athlete's head.
    final leftFlame = Path()
      ..moveTo(91, 61)..cubicTo(69, 43, 80, 24, 72, 8)
      ..cubicTo(98, 22, 103, 7, 107, 0)
      ..cubicTo(120, 23, 111, 38, 126, 52)
      ..close();
    canvas.drawPath(leftFlame, fill(orange));
    canvas.drawPath(leftFlame, stroke(red, 4));
    final rightFlame = Path()
      ..moveTo(149, 61)..cubicTo(171, 43, 160, 24, 168, 8)
      ..cubicTo(142, 22, 137, 7, 133, 0)
      ..cubicTo(120, 23, 129, 38, 114, 52)
      ..close();
    canvas.drawPath(rightFlame, fill(cyan));
    canvas.drawPath(rightFlame, stroke(blue, 4));

    // Heads and shoulders.
    canvas.drawCircle(const Offset(99, 62), 20, fill(red));
    canvas.drawCircle(const Offset(141, 62), 20, fill(blue));
    canvas.drawCircle(const Offset(99, 62), 20, stroke(orange, 3));
    canvas.drawCircle(const Offset(141, 62), 20, stroke(cyan, 3));

    // Compact wrestling singlet torsos.
    final leftBody = Path()
      ..moveTo(84, 80)..lineTo(61, 91)..lineTo(48, 133)
      ..lineTo(76, 144)..lineTo(111, 112)..lineTo(116, 91)..close();
    final rightBody = Path()
      ..moveTo(156, 80)..lineTo(179, 91)..lineTo(192, 133)
      ..lineTo(164, 144)..lineTo(129, 112)..lineTo(124, 91)..close();
    canvas.drawPath(leftBody, fill(red));
    canvas.drawPath(rightBody, fill(blue));
    canvas.drawPath(leftBody, stroke(white, 2.5));
    canvas.drawPath(rightBody, stroke(white, 2.5));

    // Arms locked together in a neutral tie-up.
    canvas.drawLine(const Offset(78, 94), const Offset(119, 111), stroke(red, 13));
    canvas.drawLine(const Offset(162, 94), const Offset(121, 111), stroke(blue, 13));
    canvas.drawLine(const Offset(78, 94), const Offset(119, 111), stroke(white, 2));
    canvas.drawLine(const Offset(162, 94), const Offset(121, 111), stroke(white, 2));
    canvas.drawCircle(const Offset(120, 111), 7, fill(const Color(0xFFFFD6B0)));

    // Bent legs, balanced low wrestling stance.
    canvas.drawLine(const Offset(68, 137), const Offset(48, 164), stroke(red, 15));
    canvas.drawLine(const Offset(48, 164), const Offset(83, 173), stroke(red, 15));
    canvas.drawLine(const Offset(172, 137), const Offset(192, 164), stroke(blue, 15));
    canvas.drawLine(const Offset(192, 164), const Offset(157, 173), stroke(blue, 15));
    canvas.drawLine(const Offset(68, 137), const Offset(48, 164), stroke(white, 2));
    canvas.drawLine(const Offset(172, 137), const Offset(192, 164), stroke(white, 2));

    // Small glow strokes make the flame colors read at small sizes.
    canvas.drawLine(const Offset(96, 48), const Offset(89, 30), stroke(orange, 3));
    canvas.drawLine(const Offset(144, 48), const Offset(151, 30), stroke(cyan, 3));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
