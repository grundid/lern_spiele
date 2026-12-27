import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'tower_puzzle.dart';

/// Farbe eines Hochhauses je nach Höhe.
const towerColors = [
  Color(0xFFFFCA28),
  Color(0xFF66BB6A),
  Color(0xFF29B6F6),
  Color(0xFFAB47BC),
  Color(0xFFEF5350),
  Color(0xFFFF8A3D),
];

Color towerColor(int height) => towerColors[(height - 1) % towerColors.length];

/// Platz für die Randzahlen rund um das Gitter, in Feldern.
const clueMargin = 0.85;

/// Die fertige Stadt: Das flache Feld kippt nach hinten, die Häuser wachsen
/// aus dem Boden, dann dreht sich alles im Kreis. Ziehen dreht von Hand.
class CityView extends StatefulWidget {
  const CityView({super.key, required this.puzzle, required this.heights});

  final TowerPuzzle puzzle;
  final List<int> heights;

  @override
  State<CityView> createState() => _CityViewState();
}

class _CityViewState extends State<CityView>
    with SingleTickerProviderStateMixin {
  final _tick = ValueNotifier(0);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _time = 0;
  double _angle = 0;
  bool _dragging = false;

  /// Eine Umdrehung in Sekunden.
  static const _turn = 16.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      _time += dt;
      // Dreht los, sobald das Feld gekippt ist; sanft anlaufen.
      final speed = ((_time - 0.9) / 1.5).clamp(0.0, 1.0);
      if (!_dragging) _angle += dt * speed * 2 * pi / _turn;
      _tick.value++;
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => GestureDetector(
        onHorizontalDragStart: (_) => _dragging = true,
        onHorizontalDragEnd: (_) => _dragging = false,
        onHorizontalDragCancel: () => _dragging = false,
        onHorizontalDragUpdate: (d) => _angle -= d.delta.dx / c.maxWidth * pi,
        child: CustomPaint(
          size: Size.infinite,
          painter: CityPainter(
            puzzle: widget.puzzle,
            heights: widget.heights,
            time: () => _time,
            angle: () => _angle,
            repaint: _tick,
          ),
        ),
      ),
    );
  }
}

/// Zeichnet die Stadt aus beliebiger Drehung.
class CityPainter extends CustomPainter {
  CityPainter({
    required this.puzzle,
    required this.heights,
    required this.time,
    required this.angle,
    super.repaint,
  });

  final TowerPuzzle puzzle;
  final List<int> heights;

  /// Sekunden seit dem Abschluss.
  final double Function() time;
  final double Function() angle;

  /// Höhe eines Stockwerks in Feldern.
  static const _floor = 0.55;

  /// Halbe Breite eines Hauses in Feldern.
  static const _half = 0.36;

  @override
  void paint(Canvas canvas, Size size) {
    final n = puzzle.size;
    final t = time();
    final tilt = Curves.easeInOutCubic.transform((t / 1.1).clamp(0.0, 1.0));
    final a = angle();
    final cosA = cos(a);
    final sinA = sin(a);
    // Blickwinkel: von senkrecht oben (flaches Feld) bis schräg.
    final pitch = pi / 2 - tilt * (pi / 2 - pi / 5.6);
    final flat = sin(pitch);
    final up = cos(pitch);

    final slab = n / 2 + 0.12;
    final reach = (n / 2 + clueMargin * 0.7) * sqrt2;
    final full = reach * 2 * sin(pi / 5.6) + n * _floor * cos(pi / 5.6) + 0.4;
    final scale3d = min(size.width / (2 * reach), size.height / full);
    final scale2d = size.shortestSide / (n + 2 * clueMargin);
    final scale = scale2d + (scale3d - scale2d) * tilt;
    final center = Offset(
      size.width / 2,
      size.height / 2 + n * _floor * up * scale * 0.42 * tilt,
    );

    /// Bodenpunkt (Mitte = 0) und Höhe auf den Bildschirm.
    Offset at(double x, double y, [double z = 0]) {
      final rx = x * cosA - y * sinA;
      final ry = x * sinA + y * cosA;
      return center + Offset(rx, ry * flat - z * up) * scale;
    }

    double depth(double x, double y) => x * sinA + y * cosA;

    Path poly(List<Offset> p) => Path()..addPolygon(p, true);

    // Boden: Rasenplatte mit Kante, darauf Straßen und Grundstücke.
    const corners = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)];
    for (var k = 0; k < 4; k++) {
      final (ax, ay) = corners[k];
      final (bx, by) = corners[(k + 1) % 4];
      if (depth(ax + bx, ay + by) <= 0) continue;
      canvas.drawPath(
        poly([
          at(ax * slab, ay * slab),
          at(bx * slab, by * slab),
          at(bx * slab, by * slab, -0.22),
          at(ax * slab, ay * slab, -0.22),
        ]),
        Paint()
          ..color = Color.lerp(const Color(0xFF3A4A5C), const Color(0xFF223040),
              _shade(ax + bx, ay + by, cosA))!,
      );
    }
    canvas.drawPath(
      poly([for (final (x, y) in corners) at(x * slab, y * slab)]),
      Paint()..color = const Color(0xFF546579),
    );
    for (var i = 0; i < n * n; i++) {
      final x = i % n - (n - 1) / 2;
      final y = i ~/ n - (n - 1) / 2;
      canvas.drawPath(
        poly([for (final (cx, cy) in corners) at(x + cx * .44, y + cy * .44)]),
        Paint()
          ..color = Color.lerp(
              const Color(0xFFF5F8FC), const Color(0xFF8BC34A), tilt)!,
      );
    }

    // Häuser und Randzahlen von hinten nach vorn.
    final items = <(double, void Function())>[];
    for (final side in TowerSide.values) {
      for (var i = 0; i < n; i++) {
        final clue = puzzle.clues(side)[i];
        if (clue == 0) continue;
        final along = i - (n - 1) / 2;
        final out = n / 2 + clueMargin * 0.5;
        final (x, y) = switch (side) {
          TowerSide.top => (along, -out),
          TowerSide.bottom => (along, out),
          TowerSide.left => (-out, along),
          TowerSide.right => (out, along),
        };
        items.add((
          depth(x, y),
          () => paintNumber(
              canvas, '$clue', at(x, y), scale * 0.42, const Color(0xFFFFE082)),
        ));
      }
    }
    for (var i = 0; i < n * n; i++) {
      final x = i % n - (n - 1) / 2;
      final y = i ~/ n - (n - 1) / 2;
      final h = heights[i];
      // Kleine Häuser sind zuerst fertig.
      final start = 0.9 + h * 0.12 + (i % n + i ~/ n) * 0.05;
      final grow =
          Curves.easeOutBack.transform(((t - start) / 0.8).clamp(0.0, 1.0));
      items.add((
        depth(x, y),
        () => _paintTower(
            canvas, at, x, y, h, grow, tilt, scale, cosA, sinA, flat, corners),
      ));
    }
    items.sort((p, q) => p.$1.compareTo(q.$1));
    for (final (_, draw) in items) {
      draw();
    }
  }

  /// 0 = hell, 1 = dunkel, je nachdem wie weit die Seite nach rechts zeigt.
  static double _shade(double nx, double ny, double cosA) =>
      ny == 0 ? 0.75 * cosA.abs() + 0.15 : 0.15 + 0.75 * (1 - cosA.abs());

  void _paintTower(
    Canvas canvas,
    Offset Function(double, double, [double]) at,
    double x,
    double y,
    int h,
    double grow,
    double tilt,
    double scale,
    double cosA,
    double sinA,
    double flat,
    List<(double, double)> corners,
  ) {
    final color = towerColor(h);
    final z = h * _floor * grow;
    final edge = Paint()
      ..color = Color.lerp(color, Colors.black, 0.55)!
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = scale * 0.018;

    if (z > 0) {
      for (var k = 0; k < 4; k++) {
        final (ax, ay) = corners[k];
        final (bx, by) = corners[(k + 1) % 4];
        final nx = (ax + bx) / 2;
        final ny = (ay + by) / 2;
        // Nur Wände, die zum Betrachter zeigen.
        if (nx * sinA + ny * cosA <= 0.001) continue;
        // Licht von links: Wände, die nach rechts zeigen, sind dunkler.
        final right = nx * cosA - ny * sinA;
        final wall = Color.lerp(color, Colors.black, 0.2 + 0.18 * right)!;
        Offset on(double u, double v) => at(
              x + (ax + (bx - ax) * u) * _half,
              y + (ay + (by - ay) * u) * _half,
              z * v,
            );
        final face = Path()
          ..addPolygon([on(0, 0), on(1, 0), on(1, 1), on(0, 1)], true);
        canvas.drawPath(face, Paint()..color = wall);
        // Ein Stockwerk pro Höhe, je zwei Fenster.
        for (var f = 0; f < h; f++) {
          for (final u in const [0.16, 0.58]) {
            final lit = (f * 3 + k * 5 + h + (u > 0.5 ? 1 : 0)) % 4 != 0;
            canvas.drawPath(
              Path()
                ..addPolygon([
                  on(u, (f + 0.25) / h),
                  on(u + 0.26, (f + 0.25) / h),
                  on(u + 0.26, (f + 0.78) / h),
                  on(u, (f + 0.78) / h),
                ], true),
              Paint()
                ..color =
                    lit ? const Color(0xFFFFF3C4) : const Color(0xFF90A4AE),
            );
          }
        }
        canvas.drawPath(face, edge);
      }
    }

    // Dach mit der Höhe darauf; im flachen Feld ist nur die Zahl zu sehen.
    final roof = Path()
      ..addPolygon([
        for (final (cx, cy) in corners) at(x + cx * _half, y + cy * _half, z),
      ], true);
    canvas.drawPath(
      roof,
      Paint()
        ..color =
            Color.lerp(color, Colors.white, 0.25)!.withValues(alpha: tilt),
    );
    if (z > 0) canvas.drawPath(roof, edge);
    final m = at(x, y, z);
    canvas.save();
    canvas.transform((Matrix4.identity()
          ..setEntry(0, 0, cosA)
          ..setEntry(0, 1, -sinA)
          ..setEntry(1, 0, sinA * flat)
          ..setEntry(1, 1, cosA * flat)
          ..setEntry(0, 3, m.dx)
          ..setEntry(1, 3, m.dy))
        .storage);
    paintNumber(canvas, '$h', Offset.zero, scale * 0.5,
        Color.lerp(towerInk(h), const Color(0xFF263238), tilt)!);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CityPainter old) => true;
}

/// Gut lesbare, dunklere Farbe für die Ziffer [height] auf hellem Grund.
Color towerInk(int height) =>
    Color.lerp(towerColor(height), Colors.black, 0.38)!;

/// Eine Zahl, mittig auf [center].
void paintNumber(
    Canvas canvas, String text, Offset center, double size, Color color,
    {FontWeight weight = FontWeight.w900}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: size,
        height: 1,
        fontWeight: weight,
        color: color,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  tp.dispose();
}
