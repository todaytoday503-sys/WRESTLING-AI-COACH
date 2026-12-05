import 'package:flutter/material.dart';

/// WAC identity: a bold, flame-accented letter W, restored as the primary mark.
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
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 240, sy = size.height / 188;
    canvas.save();
    canvas.scale(sx, sy);

    final orange = const Color(0xFFFFA51F);
    final red = const Color(0xFFFF3B30);
    final blue = const Color(0xFF087CFF);
    final white = const Color(0xFFF4F8FF);

    final glow = Paint()
      ..color = orange.withValues(alpha: .18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13);
    final wPath = Path()
      ..moveTo(35, 42)
      ..lineTo(76, 151)
      ..quadraticBezierTo(80, 163, 91, 163)
      ..quadraticBezierTo(101, 163, 105, 151)
      ..lineTo(120, 111)
      ..lineTo(135, 151)
      ..quadraticBezierTo(139, 163, 149, 163)
      ..quadraticBezierTo(160, 163, 164, 151)
      ..lineTo(205, 42);
    canvas.drawPath(wPath, glow);
    canvas.drawPath(wPath, Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFC247), Color(0xFFFF4B36), Color(0xFF168BFF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(const Rect.fromLTWH(35, 42, 170, 121))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 23
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
    canvas.drawPath(wPath, Paint()
      ..color = white.withValues(alpha: .92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);

    final leftFlame = Path()
      ..moveTo(53, 42)..quadraticBezierTo(28, 18, 45, 2)
      ..quadraticBezierTo(47, 19, 69, 25)..close();
    final rightFlame = Path()
      ..moveTo(187, 42)..quadraticBezierTo(212, 18, 195, 2)
      ..quadraticBezierTo(193, 19, 171, 25)..close();
    canvas.drawPath(leftFlame, Paint()..color = orange);
    canvas.drawPath(leftFlame, Paint()..color = red..style = PaintingStyle.stroke..strokeWidth = 3);
    canvas.drawPath(rightFlame, Paint()..color = const Color(0xFF42DFFF));
    canvas.drawPath(rightFlame, Paint()..color = blue..style = PaintingStyle.stroke..strokeWidth = 3);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
