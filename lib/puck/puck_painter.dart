import 'dart:math';

import 'package:flutter/material.dart';

import '../bewegung/floor_game.dart';
import '../hampelmann/jack_art.dart';

const puckBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF3D5AA8), Color(0xFF14233A)],
);

/// Was gerade auf dem Feld zu sehen ist. Quer zählt -1 bis 1, in der Tiefe
/// ist 1 bei den Füßen.
class PuckScene {
  const PuckScene({this.puck, this.target, this.ready = false, this.hit = 0});

  final (double, double)? puck;

  /// Hier kommt der Puck an.
  final double? target;

  /// Jetzt springen!
  final bool ready;

  /// So stark leuchtet die Bande nach einem Treffer, 0 bis 1.
  final double hit;
}

/// Spielfeld, Banden und Puck über dem Kamerabild.
class PuckPainter extends CustomPainter {
  PuckPainter({
    required this.view,
    required this.half,
    required this.scene,
    super.repaint,
  });

  final FloorView view;

  /// So weit reicht das Feld zu jeder Seite, in Beinlängen.
  final double half;

  /// Bekommt die Tiefe am unteren Bildrand.
  final PuckScene Function(double near) scene;

  /// Tiefe der Bande hinter dem Kind.
  static const back = 1.25;

  /// Halbe Breite des Pucks in Beinlängen.
  static const _radius = 0.3;

  static double nearOf(FloorView view, Size size) =>
      view.nearest(size.height) * 0.85;

  Offset _at(double x, double z, [double up = 0]) => Offset(
        view.center + x * view.leg / z,
        view.y(z) - up * view.leg / z,
      );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final near = nearOf(view, size);
    final now = scene(near);
    _field(canvas, near, now.hit);
    if (now.target case final x?) _target(canvas, x * half, now.ready);
    if (now.puck case (final x, final z)) {
      _puck(canvas, x * half, z, now.ready);
    }
    canvas.restore();
  }

  void _field(Canvas canvas, double near, double hit) {
    final w = half + _radius;
    Path quad(Offset a, Offset b, Offset c, Offset d) =>
        Path()..addPolygon([a, b, c, d], true);

    final top = view.y(back), bottom = view.y(near);
    canvas.drawPath(
      quad(_at(-w, back), _at(w, back), _at(w, near), _at(-w, near)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFB3E5FC).withValues(alpha: 0.35),
            const Color(0xFF4FC3F7).withValues(alpha: 0.75),
            const Color(0xFF0277BD).withValues(alpha: 0.95),
          ],
          stops: const [0, 0.3, 1],
        ).createShader(Rect.fromLTRB(0, top, 1, bottom)),
    );
    final line = Paint()..color = Colors.white.withValues(alpha: 0.55);
    // Die Linie, auf der das Kind steht.
    canvas.drawLine(_at(-w, 1), _at(w, 1), line..strokeWidth = view.leg * 0.03);
    canvas.drawLine(
        _at(0, 1), _at(0, near), line..strokeWidth = view.leg * 0.015);

    const wall = 0.16;
    final side = Paint()
      ..color = const Color(0xFFFFC107).withValues(alpha: 0.85);
    for (final s in [-w, w]) {
      canvas.drawPath(
        quad(
            _at(s, back), _at(s, near), _at(s, near, wall), _at(s, back, wall)),
        side,
      );
    }
    canvas.drawPath(
      quad(
          _at(-w, back), _at(w, back), _at(w, back, wall), _at(-w, back, wall)),
      Paint()
        ..color = Color.lerp(const Color(0xFFFFC107), Colors.red, hit)!
            .withValues(alpha: 0.6 + 0.4 * hit),
    );
  }

  Rect _disc(double x, double z, double radius) {
    // Ein Bein ist etwa ein Viertel des Abstands zur Kamera lang.
    final depth = radius * 0.25;
    return Rect.fromLTRB(
      _at(x - radius, z).dx,
      view.y(z + depth),
      _at(x + radius, z).dx,
      view.y(max(0.1, z - depth)),
    );
  }

  void _target(Canvas canvas, double x, bool ready) {
    final rect = _disc(x, 0.94, _radius * 1.35);
    final color = ready ? const Color(0xFF69F0AE) : Colors.white;
    canvas
      ..drawOval(rect, Paint()..color = color.withValues(alpha: 0.35))
      ..drawOval(
        rect,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = view.leg * 0.04,
      );
  }

  void _puck(Canvas canvas, double x, double z, bool ready) {
    final rect = _disc(x, z, _radius);
    final h = view.leg * 0.14 / z;
    final top = rect.shift(Offset(0, -h));
    final color = ready ? const Color(0xFF00C853) : const Color(0xFFE53935);
    final dark = Color.lerp(color, Colors.black, 0.35)!;
    canvas
      ..drawOval(rect.shift(Offset(0, h * 0.25)).inflate(h * 0.2),
          Paint()..color = Colors.black38)
      ..drawOval(rect, Paint()..color = dark)
      ..drawRect(
          Rect.fromLTRB(rect.left, top.center.dy, rect.right, rect.center.dy),
          Paint()..color = dark)
      ..drawOval(top, Paint()..color = color)
      ..drawOval(
        Rect.fromCenter(
            center: top.center,
            width: top.width * 0.6,
            height: top.height * 0.6),
        Paint()
          ..color = Colors.white70
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1, h * 0.18),
      );
  }

  @override
  bool shouldRepaint(PuckPainter old) => true;
}

/// Die Figur springt auf den Puck, [time] in Sekunden: für das Bild im Menü
/// (steht) und zum Vormachen (läuft).
class PuckDemoPainter extends CustomPainter {
  const PuckDemoPainter(this.time);

  final double time;

  /// Alle so viele Sekunden kommt der Puck.
  static const _period = 3.0;

  /// Dann landet die Figur auf ihm.
  static const _land = 1.8;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final side = size.shortestSide;
    final rect =
        Alignment.center.inscribe(Size.square(side), Offset.zero & size);
    final view = FloorView(
      center: rect.center.dx,
      feet: rect.top + side * 0.7,
      leg: side * 0.27,
    );
    final t = time % _period, turn = (time / _period).floor();
    // Mal kommt er von links, mal von rechts, und geht dorthin zurück.
    final s = turn.isEven ? 1.0 : -1.0;
    PuckPainter(
      view: view,
      half: 1.1,
      scene: (near) {
        final k = t <= _land
            ? t / _land
            : max(0.0, 1 - (t - _land) / (_period - _land));
        return PuckScene(
          puck: ((1 - k) * s, near + (1 - near) * k),
          ready: t > _land - 0.6 && t < _land,
        );
      },
    ).paint(canvas, size);

    final x = ((t - _land + 0.3) / 0.3).clamp(-1.0, 1.0);
    final lift = 1 - x * x;
    canvas.save();
    canvas.translate(rect.center.dx, view.feet);
    canvas.scale(side * 0.62 / 100);
    canvas.translate(0, -45);
    JackPainter.paintKid(canvas, open: 0.12 + 0.35 * lift, lift: 17 * lift);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PuckDemoPainter old) => old.time != time;
}
