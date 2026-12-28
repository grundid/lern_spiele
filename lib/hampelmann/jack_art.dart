import 'dart:math';

import 'package:flutter/material.dart';

const jackBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFFB23A48), Color(0xFF4A1942)],
);

/// Bild für die Karte im Hauptmenü.
class JackArt extends StatelessWidget {
  const JackArt({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE082), Color(0xFFFF8A65)],
          ),
        ),
        child: CustomPaint(size: Size.infinite, painter: JackPainter(1)),
      );
}

/// Die Figur macht Hampelmänner vor.
class JackDemo extends StatefulWidget {
  const JackDemo({super.key});

  @override
  State<JackDemo> createState() => _JackDemoState();
}

class _JackDemoState extends State<JackDemo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _time,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: JackPainter((1 - cos(2 * pi * _time.value)) / 2),
        ),
      );
}

/// Ein Kind beim Hampelmann; [open] läuft von 0 (zu) bis 1 (auf).
class JackPainter extends CustomPainter {
  const JackPainter(this.open);

  final double open;

  static const _skin = Color(0xFFFFD9B3);
  static const _shirt = Color(0xFF29B6F6);
  static const _trousers = Color(0xFF3949AB);
  static const _dark = Color(0xFF4E342E);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide / 100;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(u);
    // In der Mitte der Bewegung ist das Kind in der Luft.
    paintKid(canvas, open: open, lift: sin(open * pi) * 5);
  }

  /// Zeichnet das Kind um den Nullpunkt, der Boden liegt bei 45. [open] sind
  /// Arme und Beine, [lift] ist die Sprunghöhe.
  static void paintKid(Canvas canvas, {required double open, double lift = 0}) {
    canvas.drawOval(
      Rect.fromCenter(
          center: const Offset(0, 45), width: 34 + 26 * open - lift, height: 5),
      Paint()..color = const Color(0x33000000),
    );
    canvas.translate(0, -lift);

    Paint limb(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;

    for (final s in [-1.0, 1.0]) {
      // Beine
      final hip = Offset(s * 5, 12), foot = Offset(s * (6 + 18 * open), 41);
      canvas.drawLine(hip, foot, limb(_trousers, 8.5));
      canvas.drawLine(foot + const Offset(0, 1.5), foot + Offset(s * 4.5, 1.5),
          limb(Colors.white, 6));
      // Arme: von unten an der Seite bis über den Kopf
      final angle = (-75 + 143 * open) * pi / 180;
      final shoulder = Offset(s * 10, -8);
      final dir = Offset(s * cos(angle), -sin(angle));
      canvas.drawLine(shoulder, shoulder + dir * 33, limb(_skin, 6));
      canvas.drawLine(shoulder, shoulder + dir * 11, limb(_shirt, 8));
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTRB(-12, -13, 12, 14), const Radius.circular(8)),
      Paint()..color = _shirt,
    );
    canvas.drawCircle(const Offset(0, 0), 4, Paint()..color = Colors.amber);

    // Kopf
    const head = Offset(0, -26);
    canvas.drawCircle(head + const Offset(0, -2), 13, Paint()..color = _dark);
    canvas.drawCircle(
        head + const Offset(0, 1.5), 11.5, Paint()..color = _skin);
    final eye = Paint()..color = _dark;
    canvas.drawCircle(head + const Offset(-4.2, 0), 1.5, eye);
    canvas.drawCircle(head + const Offset(4.2, 0), 1.5, eye);
    canvas.drawArc(
      Rect.fromCenter(center: head + const Offset(0, 3), width: 9, height: 8),
      0.2,
      pi - 0.4,
      false,
      Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(JackPainter old) => old.open != open;
}
