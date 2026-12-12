import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

/// Ergebnis eines gezeichneten Musters, bestimmt die Farbe danach.
enum PatternResult { neutral, ok, wrong }

/// 3×3-Punktefeld zum Zeichnen eines Musters (wie beim Handy-Entsperren).
///
/// Nach dem Loslassen wird [onDone] mit den Punkten (0–8, zeilenweise)
/// aufgerufen. Das Muster bleibt kurz in der Farbe des Ergebnisses stehen
/// und verschwindet dann.
class PatternPad extends StatefulWidget {
  const PatternPad({super.key, required this.onDone});

  final PatternResult Function(List<int> pattern) onDone;

  @override
  State<PatternPad> createState() => _PatternPadState();
}

class _PatternPadState extends State<PatternPad> {
  final List<int> _dots = [];
  Offset? _finger;
  PatternResult? _result;
  Timer? _clear;

  @override
  void dispose() {
    _clear?.cancel();
    super.dispose();
  }

  Offset _center(int dot, double cell) =>
      Offset((dot % 3 + 0.5) * cell, (dot ~/ 3 + 0.5) * cell);

  void _hit(Offset p, double cell) {
    for (var d = 0; d < 9; d++) {
      if (_dots.contains(d)) continue;
      if ((_center(d, cell) - p).distance > cell * 0.34) continue;
      // Liegt ein freier Punkt genau dazwischen, wird er mitgenommen.
      if (_dots.isNotEmpty) {
        final a = _dots.last;
        final (ar, ac, br, bc) = (a ~/ 3, a % 3, d ~/ 3, d % 3);
        if ((ar + br).isEven && (ac + bc).isEven) {
          final mid = (ar + br) ~/ 2 * 3 + (ac + bc) ~/ 2;
          if (!_dots.contains(mid)) _dots.add(mid);
        }
      }
      _dots.add(d);
      return;
    }
  }

  void _start(Offset p, double cell) {
    _clear?.cancel();
    setState(() {
      _dots.clear();
      _result = null;
      _finger = p;
      _hit(p, cell);
    });
  }

  void _move(Offset p, double cell) {
    if (_result != null) return;
    setState(() {
      _finger = p;
      _hit(p, cell);
    });
  }

  void _end() {
    if (_result != null) return;
    if (_dots.isEmpty) {
      setState(() => _finger = null);
      return;
    }
    final result = widget.onDone(List.unmodifiable(_dots));
    setState(() {
      _finger = null;
      _result = result;
    });
    _clear = Timer(
      Duration(milliseconds: result == PatternResult.wrong ? 900 : 500),
      () {
        if (!mounted) return;
        setState(() {
          _dots.clear();
          _result = null;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, c) {
          final cell = c.maxWidth / 3;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (d) => _start(d.localPosition, cell),
            onPanUpdate: (d) => _move(d.localPosition, cell),
            onPanEnd: (_) => _end(),
            onPanCancel: _end,
            child: CustomPaint(
              size: Size.infinite,
              painter: _PatternPainter(
                dots: List.of(_dots),
                finger: _finger,
                result: _result,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PatternPainter extends CustomPainter {
  _PatternPainter({
    required this.dots,
    required this.finger,
    required this.result,
  });

  final List<int> dots;
  final Offset? finger;
  final PatternResult? result;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 3;
    Offset center(int d) => Offset((d % 3 + 0.5) * cell, (d ~/ 3 + 0.5) * cell);
    final color = switch (result) {
      PatternResult.ok => const Color(0xFF66BB6A),
      PatternResult.wrong => const Color(0xFFEF5350),
      _ => const Color(0xFFFFCA28),
    };

    if (dots.isNotEmpty) {
      final path = Path()..moveTo(center(dots.first).dx, center(dots.first).dy);
      for (final d in dots.skip(1)) {
        path.lineTo(center(d).dx, center(d).dy);
      }
      if (finger != null) path.lineTo(finger!.dx, finger!.dy);
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.09
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    for (var d = 0; d < 9; d++) {
      final on = dots.contains(d);
      final c = center(d);
      if (on) {
        canvas.drawCircle(
          c,
          cell * 0.2,
          Paint()..color = color.withValues(alpha: 0.3),
        );
      }
      canvas.drawCircle(
        c,
        cell * (on ? 0.11 : 0.08),
        Paint()..color = on ? color : Colors.white70,
      );
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) =>
      old.finger != finger ||
      old.result != result ||
      old.dots.length != dots.length ||
      !_same(old.dots, dots);

  static bool _same(List<int> a, List<int> b) {
    for (var i = 0; i < min(a.length, b.length); i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
