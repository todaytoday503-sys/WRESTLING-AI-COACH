import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/wac_brand_mark.dart';

/// Full-screen animated WAC opening scene. A different wrestling action is
/// selected on each launch; the user can skip directly to the app.
class WacCinematicSplashScreen extends StatefulWidget {
  final Widget destination;
  const WacCinematicSplashScreen({super.key, required this.destination});

  @override
  State<WacCinematicSplashScreen> createState() =>
      _WacCinematicSplashScreenState();
}

class _WacCinematicSplashScreenState extends State<WacCinematicSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final int _technique;

  @override
  void initState() {
    super.initState();
    _technique = Random().nextInt(6);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4400),
    )..forward().whenComplete(_openApp);
  }

  void _openApp() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => widget.destination,
        transitionDuration: const Duration(milliseconds: 650),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF050B18),
        body: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _CinematicWrestlingPainter(
                  progress: _controller.value,
                  technique: _technique,
                ),
              ),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 14,
                right: 18,
                child: IconButton(
                  tooltip: 'تخطي',
                  onPressed: _openApp,
                  icon: const Icon(Icons.skip_next_rounded,
                      color: Colors.white70, size: 30),
                ),
              ),
              Positioned(
                bottom: MediaQuery.paddingOf(context).bottom + 26,
                left: 0,
                right: 0,
                child: Center(
                  child: Opacity(
                    opacity: (sin(_controller.value * pi) * .55 + .35)
                        .clamp(.25, .9).toDouble(),
                    child: const WacBrandMark(size: 74),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _CinematicWrestlingPainter extends CustomPainter {
  final double progress;
  final int technique;
  const _CinematicWrestlingPainter({
    required this.progress,
    required this.technique,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF071329), Color(0xFF101B35), Color(0xFF240F25)],
        ).createShader(rect),
    );

    final pulse = .5 + .5 * sin(progress * pi * 2.4);
    _drawGlow(canvas, Offset(size.width * .28, size.height * .42),
        size.width * (.34 + pulse * .035), const Color(0xFFFF3B30), .16);
    _drawGlow(canvas, Offset(size.width * .73, size.height * .42),
        size.width * (.34 + pulse * .035), const Color(0xFF087CFF), .16);
    _drawAiSkull(canvas, size, pulse);

    final phase = Curves.easeInOutCubic.transform(
      ((progress - .08) / .82).clamp(0.0, 1.0).toDouble(),
    );
    _drawWrestlers(canvas, size, phase, technique, pulse);

    // A subtle arena floor anchors the two figures.
    final floorY = size.height * .79;
    canvas.drawLine(
      Offset(size.width * .08, floorY),
      Offset(size.width * .92, floorY),
      Paint()
        ..color = Colors.white.withValues(alpha: .16)
        ..strokeWidth = 1.2,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * .5, floorY + 5),
        width: size.width * .72,
        height: 22,
      ),
      Paint()..color = Colors.black.withValues(alpha: .28),
    );
  }

  void _drawGlow(Canvas canvas, Offset center, double radius, Color color,
      double opacity) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: opacity), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  void _drawAiSkull(Canvas canvas, Size size, double pulse) {
    final c = Offset(size.width * .5, size.height * .33);
    final w = size.width * .47;
    final h = size.height * .27;
    final skull = Path()
      ..moveTo(c.dx - w * .38, c.dy - h * .20)
      ..quadraticBezierTo(c.dx - w * .38, c.dy - h * .58, c.dx, c.dy - h * .58)
      ..quadraticBezierTo(c.dx + w * .38, c.dy - h * .58, c.dx + w * .38, c.dy - h * .20)
      ..quadraticBezierTo(c.dx + w * .36, c.dy + h * .18, c.dx + w * .19, c.dy + h * .30)
      ..lineTo(c.dx + w * .16, c.dy + h * .48)
      ..lineTo(c.dx - w * .16, c.dy + h * .48)
      ..lineTo(c.dx - w * .19, c.dy + h * .30)
      ..quadraticBezierTo(c.dx - w * .36, c.dy + h * .18, c.dx - w * .38, c.dy - h * .20)
      ..close();
    canvas.drawPath(
      skull,
      Paint()
        ..color = const Color(0xFFB8C9E3).withValues(alpha: .055 + pulse * .025)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      skull,
      Paint()
        ..color = const Color(0xFFB8D7F7).withValues(alpha: .24 + pulse * .12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final eye = Paint()..color = const Color(0xFF050B18);
    canvas.drawOval(Rect.fromCenter(center: Offset(c.dx - w * .17, c.dy + h * .03), width: w * .17, height: h * .19), eye);
    canvas.drawOval(Rect.fromCenter(center: Offset(c.dx + w * .17, c.dy + h * .03), width: w * .17, height: h * .19), eye);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - w * .07, c.dy + h * .30)
        ..lineTo(c.dx, c.dy + h * .19)
        ..lineTo(c.dx + w * .07, c.dy + h * .30),
      Paint()
        ..color = const Color(0xFFB8D7F7).withValues(alpha: .35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Neural-circuit traces around the skull.
    final circuit = Paint()
      ..color = const Color(0xFF43E8FF).withValues(alpha: .35 + pulse * .2)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (var i = -2; i <= 2; i++) {
      final x = c.dx + i * w * .17;
      canvas.drawLine(Offset(x, c.dy - h * .55), Offset(x + i * 5, c.dy - h * .78), circuit);
      canvas.drawCircle(Offset(x + i * 5, c.dy - h * .78), 2.4, Paint()..color = circuit.color);
    }
  }

  void _drawWrestlers(Canvas canvas, Size size, double t, int move, double pulse) {
    final baseY = size.height * .70;
    final scale = size.width / 400;
    final red = const Color(0xFFFF493F);
    final blue = const Color(0xFF168BFF);
    final redGlow = Paint()..color = red.withValues(alpha: .22 + pulse * .12)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);
    final blueGlow = Paint()..color = blue.withValues(alpha: .22 + pulse * .12)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);

    // Six broad action silhouettes, selected randomly for each app opening.
    final close = t < .42 ? t / .42 : 1.0;
    final finish = t < .42 ? 0.0 : (t - .42) / .58;
    final attackShift = (move == 0 || move == 1 || move == 4) ? finish : finish * .55;
    final redX = size.width * (.31 + .07 * close + .07 * attackShift);
    final blueX = size.width * (.69 - .045 * close - .035 * attackShift);
    final lift = (move == 2 || move == 3) ? sin(finish * pi) * size.height * .09 : 0.0;

    canvas.drawCircle(Offset(redX, baseY - size.height * .20 - lift), 13 * scale, redGlow);
    canvas.drawCircle(Offset(blueX, baseY - size.height * .20 + lift * .25), 13 * scale, blueGlow);

    void line(Offset a, Offset b, Color color, double width) {
      canvas.drawLine(a, b, Paint()
        ..color = color
        ..strokeWidth = width * scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round);
    }

    void athlete(double x, Color color, bool attacker, double yOffset) {
      final head = Offset(x, baseY - size.height * .20 + yOffset);
      final shoulder = Offset(x, baseY - size.height * .14 + yOffset);
      final hip = Offset(x + (attacker ? 8 : -5) * scale, baseY - size.height * .075 + yOffset);
      canvas.drawCircle(head, 10 * scale, Paint()..color = color);
      line(shoulder, hip, color, 15);
      final armReach = attacker ? 30.0 : 20.0;
      final hand = Offset(x + (attacker ? armReach : -armReach) * scale,
          shoulder.dy + (move == 5 ? -10 : 8) * scale);
      line(shoulder, hand, color, 9);
      canvas.drawCircle(hand, 4 * scale, Paint()..color = color);
      final kneeA = Offset(hip.dx + (attacker ? -16 : 17) * scale, hip.dy + 25 * scale);
      final footA = Offset(kneeA.dx + (attacker ? -12 : 12) * scale, kneeA.dy + 12 * scale);
      final kneeB = Offset(hip.dx + (attacker ? 22 : -20) * scale, hip.dy + 15 * scale);
      final footB = Offset(kneeB.dx + (attacker ? 17 : -14) * scale, kneeB.dy + 20 * scale);
      line(hip, kneeA, color, 10);
      line(kneeA, footA, color, 9);
      line(hip, kneeB, color, 10);
      line(kneeB, footB, color, 9);
    }

    canvas.save();
    if (move == 2 || move == 3) {
      canvas.translate(0, -lift * .35);
    }
    athlete(redX, red, true, -lift);
    athlete(blueX, blue, false, lift * .3);
    // Contact/impact sparks mark the exchange without obscuring the figures.
    final spark = Offset((redX + blueX) / 2, baseY - size.height * .15);
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4 + t * pi;
      final end = spark + Offset(cos(a), sin(a)) * (8 + pulse * 5) * scale;
      line(spark, end, i.isEven ? const Color(0xFFFFB347) : const Color(0xFF7DEBFF), 1.6);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CinematicWrestlingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.technique != technique;
}
