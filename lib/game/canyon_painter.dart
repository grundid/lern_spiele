import 'dart:math';

import 'package:flutter/material.dart';

import 'canyon_game.dart';

/// Zeichnet die Schlucht in Pseudo-3D (perspektivische Projektion von
/// Bodensegmenten und Felswänden), die Antwort-Ringe und das Raumschiff.
class CanyonPainter extends CustomPainter {
  CanyonPainter(this.game) : super(repaint: game);

  final CanyonGame game;

  static const double _segLen = 3;
  static const int _segCount = 40;
  static const double _nearZ = 0.7;
  static const double _viewDistance = _segLen * _segCount;

  static const _skyTop = Color(0xFF0A0E2A);
  static const _skyBottom = Color(0xFF4A2F6E);
  static const _fog = Color(0xFF6A4580);
  static const _floorA = Color(0xFFC9773F);
  static const _floorB = Color(0xFFB4652F);
  static const _wallLeftA = Color(0xFF8E4A2A);
  static const _wallLeftB = Color(0xFF7E3F23);
  static const _wallRightA = Color(0xFFA0552F);
  static const _wallRightB = Color(0xFF904A28);

  static final List<Offset> _stars = () {
    final rng = Random(7);
    return [for (var i = 0; i < 70; i++) Offset(rng.nextDouble(), rng.nextDouble())];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final scale = max(w, h * 1.2) * 0.5;
    final horizon = h * 0.36;

    final camX = CanyonGame.centerX(game.shipD) + game.shipLateral * 0.6;
    final camY = CanyonGame.flightY(game.shipD) + 1.2;

    Offset project(double x, double y, double z) {
      final p = 1 / z;
      return Offset(
        w / 2 + (x - camX) * p * scale,
        horizon - (y - camY) * p * scale,
      );
    }

    // Himmel & Sterne
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_skyTop, _skyBottom],
        ).createShader(Rect.fromLTWH(0, 0, w, horizon * 1.3)),
    );
    final starPaint = Paint()..color = Colors.white70;
    for (final s in _stars) {
      final twinkle = 0.8 + 0.6 * sin(game.time * 2 + s.dx * 40);
      canvas.drawCircle(
          Offset(s.dx * w, s.dy * horizon), twinkle, starPaint);
    }

    // Schlucht: von hinten nach vorne zeichnen
    final offset = game.distance % _segLen;
    final baseIndex = ((game.distance - offset) / _segLen).round();
    const hw = CanyonGame.canyonHalfWidth;
    const wallOut = 3.2;
    const wallUp = 5.5;

    for (var i = _segCount - 1; i >= 0; i--) {
      var z0 = i * _segLen - offset;
      final z1 = z0 + _segLen + 0.05; // minimale Überlappung gegen Spalten
      if (z1 <= _nearZ) continue;
      if (z0 < _nearZ) z0 = _nearZ;

      final d0 = game.distance + z0;
      final d1 = game.distance + z1;
      final c0 = CanyonGame.centerX(d0);
      final c1 = CanyonGame.centerX(d1);
      final f0 = CanyonGame.floorY(d0);
      final f1 = CanyonGame.floorY(d1);
      final fog = pow((z0 / _viewDistance).clamp(0.0, 1.0), 0.9) * 0.9;
      final even = (baseIndex + i).isEven;

      Color tint(Color c) => Color.lerp(c, _fog, fog.toDouble())!;

      final floor = Path()
        ..addPolygon([
          project(c0 - hw, f0, z0),
          project(c0 + hw, f0, z0),
          project(c1 + hw, f1, z1),
          project(c1 - hw, f1, z1),
        ], true);
      canvas.drawPath(floor, Paint()..color = tint(even ? _floorA : _floorB));

      final left = Path()
        ..addPolygon([
          project(c0 - hw, f0, z0),
          project(c0 - hw - wallOut, f0 + wallUp, z0),
          project(c1 - hw - wallOut, f1 + wallUp, z1),
          project(c1 - hw, f1, z1),
        ], true);
      canvas.drawPath(
          left, Paint()..color = tint(even ? _wallLeftA : _wallLeftB));

      final right = Path()
        ..addPolygon([
          project(c0 + hw, f0, z0),
          project(c0 + hw + wallOut, f0 + wallUp, z0),
          project(c1 + hw + wallOut, f1 + wallUp, z1),
          project(c1 + hw, f1, z1),
        ], true);
      canvas.drawPath(
          right, Paint()..color = tint(even ? _wallRightA : _wallRightB));
    }

    _paintGate(canvas, scale, project);
    _paintShip(canvas, scale, project);
  }

  void _paintGate(
    Canvas canvas,
    double scale,
    Offset Function(double, double, double) project,
  ) {
    final g = game.gate;
    if (g == null) return;
    final zc = g.z + CanyonGame.shipZ;
    final d = game.distance + zc;
    final cx = CanyonGame.centerX(d);
    final y = CanyonGame.flightY(d);
    final alpha = ((CanyonGame.spawnDistance - g.z) / 12).clamp(0.0, 1.0);
    final r = 0.55 / zc * scale;

    for (var i = 0; i < g.options.length; i++) {
      final pos = project(cx + g.laneOffsets[i], y, zc);
      canvas.drawCircle(
        pos,
        r,
        Paint()..color = const Color(0xFF4FC3F7).withValues(alpha: 0.18 * alpha),
      );
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.28
          ..color = const Color(0xFF29B6F6).withValues(alpha: 0.5 * alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.15),
      );
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.12
          ..color = const Color(0xFFE1F5FE).withValues(alpha: alpha),
      );

      final tp = TextPainter(
        text: TextSpan(
          text: '${g.options[i]}',
          style: TextStyle(
            color: Colors.white.withValues(alpha: alpha),
            fontSize: max(8, r * 0.8),
            fontWeight: FontWeight.w900,
            shadows: const [Shadow(blurRadius: 6, color: Colors.black)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _paintShip(
    Canvas canvas,
    double scale,
    Offset Function(double, double, double) project,
  ) {
    const z = CanyonGame.shipZ;
    final x = game.shipWorldX;
    final pos = project(x, CanyonGame.flightY(game.shipD), z);
    final shadow = project(x, CanyonGame.floorY(game.shipD), z);
    final s = 0.5 / z * scale;

    canvas.drawOval(
      Rect.fromCenter(center: shadow, width: s * 1.6, height: s * 0.3),
      Paint()..color = Colors.black.withValues(alpha: 0.3),
    );

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(game.lateralVelocity * 0.12);

    // Triebwerksglühen
    final flicker = 0.85 + 0.15 * sin(game.time * 40);
    final glow = Paint()
      ..color = const Color(0xFFFFB74D)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.12);
    for (final ex in [-0.28, 0.28]) {
      canvas.drawCircle(Offset(ex * s, 0.2 * s), 0.13 * s * flicker, glow);
    }

    final wings = Path()
      ..moveTo(-s, 0.18 * s)
      ..lineTo(0, -0.38 * s)
      ..lineTo(s, 0.18 * s)
      ..lineTo(0, 0.3 * s)
      ..close();
    canvas.drawPath(wings, Paint()..color = const Color(0xFFECEFF1));
    canvas.drawPath(
      wings,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.04
        ..color = const Color(0xFF546E7A),
    );
    // Flügelspitzen
    final tipPaint = Paint()..color = const Color(0xFFE53935);
    canvas.drawCircle(Offset(-s, 0.18 * s), s * 0.06, tipPaint);
    canvas.drawCircle(Offset(s, 0.18 * s), s * 0.06, tipPaint);
    // Cockpit
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(0, -0.04 * s), width: s * 0.34, height: s * 0.26),
      Paint()..color = const Color(0xFF29B6F6),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CanyonPainter oldDelegate) =>
      oldDelegate.game != game;
}
