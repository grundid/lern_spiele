import 'package:flutter/material.dart';

import 'body.dart';

/// Zeichnet das Strichmännchen über das eingepasste Kamerabild.
class SkeletonPainter extends CustomPainter {
  const SkeletonPainter(this.frame, {this.color = const Color(0xFF4DD0E1)});

  final BodyFrame? frame;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame;
    if (f == null || f.points.isEmpty) return;
    // Derselbe Ausschnitt wie beim Kamerabild (.resizeAspect).
    final fitted =
        applyBoxFit(BoxFit.contain, Size(f.aspect, 1), size).destination;
    final rect = Alignment.center.inscribe(fitted, Offset.zero & size);
    Offset? at(Joint j) {
      final p = f.points[j];
      return p == null
          ? null
          : rect.topLeft + Offset(p.dx * rect.width, (1 - p.dy) * rect.height);
    }

    final u = rect.shortestSide / 100;
    final line = Paint()
      ..color = color
      ..strokeWidth = u * 1.2
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in bodyBones) {
      final p = at(a), q = at(b);
      if (p != null && q != null) canvas.drawLine(p, q, line);
    }
    final dot = Paint()..color = Colors.white;
    for (final j in Joint.values) {
      if (at(j) case final p?) {
        canvas.drawCircle(p, u * (j == Joint.nose ? 2 : 1.2), dot);
      }
    }
  }

  @override
  bool shouldRepaint(SkeletonPainter old) =>
      old.frame != frame || old.color != color;
}
