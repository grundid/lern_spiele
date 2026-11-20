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
    return [
      for (var i = 0; i < 70; i++) Offset(rng.nextDouble(), rng.nextDouble())
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final scale = max(w, h * 1.2) * 0.5;
    final horizon = h * 0.36;

    // Die Kamera steht seitlich genau hinter dem Schiff. So deckt sich das
    // Schiff im Bild mit einem Ring genau dann, wenn es in der Spielwelt auf
    // ihn zufliegt – unabhängig davon, wie weit der Ring noch entfernt ist.
    final camX = game.shipWorldX;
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
      canvas.drawCircle(Offset(s.dx * w, s.dy * horizon), twinkle, starPaint);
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

    final aimed = game.aimedLane;
    for (var i = 0; i < g.options.length; i++) {
      final pos = project(cx + g.laneOffsets[i], y, zc);
      final isAimed = i == aimed;
      final ringColor =
          isAimed ? const Color(0xFFFFD54F) : const Color(0xFF29B6F6);
      final rimColor =
          isAimed ? const Color(0xFFFFF8E1) : const Color(0xFFE1F5FE);
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..color =
              ringColor.withValues(alpha: (isAimed ? 0.28 : 0.18) * alpha),
      );
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * (isAimed ? 0.36 : 0.28)
          ..color = ringColor.withValues(alpha: (isAimed ? 0.8 : 0.5) * alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.15),
      );
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * (isAimed ? 0.16 : 0.12)
          ..color = rimColor.withValues(alpha: alpha),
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

    // Raumschiff wie im App-Icon (design/icons/icon_c_schlucht.svg).
    // Die Icon-Koordinaten (Breite 300) werden auf die Schiffsbreite 2·s
    // skaliert.
    final k = s / 160;
    Offset p(double px, double py) => Offset(px * k, py * k);
    Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);

    // Triebwerksflammen, flackernd
    final flicker = 0.8 + 0.2 * sin(game.time * 40);
    final glow = Paint()
      ..color = const Color(0xFFFFB74D)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.1);
    for (final ex in [-28.0, 28.0]) {
      canvas.drawCircle(p(ex, 60 * flicker), 16 * k, glow);
      final boost = game.boosting ? 2.2 : 1.0;
      final outer = 40 + 70 * flicker * boost;
      final inner = 40 + 40 * flicker * boost;
      final sign = ex.sign;
      canvas.drawPath(
        poly([p(ex - 12 * sign, 40), p(ex, outer), p(ex + 12 * sign, 40)]),
        Paint()..color = const Color(0xFFFFB300),
      );
      canvas.drawPath(
        poly([p(ex - 6 * sign, 40), p(ex, inner), p(ex + 6 * sign, 40)]),
        Paint()..color = const Color(0xFFFF5722),
      );
    }

    // Flügel
    final wingPaint = Paint()..color = const Color(0xFF7C8CF0);
    canvas.drawPath(poly([p(-150, 60), p(-40, -10), p(-40, 40)]), wingPaint);
    canvas.drawPath(poly([p(150, 60), p(40, -10), p(40, 40)]), wingPaint);

    // Rumpf
    final body = Path()
      ..moveTo(0, -120 * k)
      ..cubicTo(40 * k, -80 * k, 55 * k, -20 * k, 55 * k, 40 * k)
      ..lineTo(-55 * k, 40 * k)
      ..cubicTo(-55 * k, -20 * k, -40 * k, -80 * k, 0, -120 * k)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFE8ECFF));

    // Cockpit
    canvas.drawOval(
      Rect.fromCenter(center: p(0, -30), width: 48 * k, height: 76 * k),
      Paint()..color = const Color(0xFF29B6F6),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CanyonPainter oldDelegate) =>
      oldDelegate.game != game;
}
