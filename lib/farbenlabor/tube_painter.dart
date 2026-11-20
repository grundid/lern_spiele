import 'dart:math';

import 'package:flutter/material.dart';

/// Die Farben im Labor (kräftig und gut unterscheidbar).
const labColors = [
  Color(0xFFE53935), // Rot
  Color(0xFFFB8C00), // Orange
  Color(0xFFFDD835), // Gelb
  Color(0xFF7CB342), // Hellgrün
  Color(0xFF00897B), // Türkis
  Color(0xFF29B6F6), // Himmelblau
  Color(0xFF3949AB), // Indigo
  Color(0xFF8E24AA), // Lila
  Color(0xFFF06292), // Rosa
  Color(0xFF6D4C41), // Braun
];

/// Ein Symbol pro Farbe – hilft Kindern mit Farbschwäche.
const labSymbols = ['●', '▲', '■', '★', '◆', '♥', '✚', '☾', '♣', '✿'];

/// Hintergrund des Farbenlabors.
const labBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF120E2E), Color(0xFF34205E)],
);

/// Eine Flüssigkeitsschicht: Farbe und Menge (in Schichten, auch Bruchteile
/// während der Gieß-Animation).
typedef Layer = ({int color, double amount});

/// Zeichnet ein offenes Reagenzglas mit Flüssigkeitsschichten.
/// Die Zeichenfläche ist das Glas selbst (Breite w, Höhe h).
class TubePainter extends CustomPainter {
  TubePainter({
    required this.layers,
    required this.capacity,
    this.symbols = false,
    this.complete = false,
    this.selected = false,
    this.tilt = 0,
    this.wave = 0,
    this.wavePhase = 0,
  });

  final List<Layer> layers;
  final int capacity;
  final bool symbols;
  final bool complete;
  final bool selected;

  /// Drehung des Glases (wie bei Transform.rotate). Die Flüssigkeit bleibt
  /// trotzdem waagerecht und fließt zur tieferen Seite.
  final double tilt;

  /// Stärke der Welle auf der Oberfläche (0 = glatt, 1 = kräftig).
  final double wave;
  final double wavePhase;

  static final Map<String, TextPainter> _symbolCache = {};

  /// Abstand vom oberen Rand bis zur maximalen Füllhöhe.
  static double headroom(double w) => w * 0.45;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = w * 0.07;
    final glass = _glassPath(w, h, stroke / 2);

    // Glas innen leicht getönt
    canvas.drawPath(
        glass, Paint()..color = Colors.white.withValues(alpha: 0.1));

    // Flüssigkeit
    final top = headroom(w);
    final unit = (h - top - stroke) / capacity;
    canvas.save();
    canvas.clipPath(_glassPath(w, h, stroke));
    _paintLiquid(canvas, w, h, stroke, unit);
    canvas.restore();

    // Glanzstreifen und Rand
    canvas.drawLine(
      Offset(w * 0.28, top * 0.9),
      Offset(w * 0.28, h - w * 0.55),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = w * 0.08
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      glass,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = selected
            ? const Color(0xFFFFE082)
            : Colors.white.withValues(alpha: 0.75),
    );
    // Lippe oben
    canvas.drawLine(
      Offset(-stroke * 0.6, stroke / 2),
      Offset(w + stroke * 0.6, stroke / 2),
      Paint()
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.85),
    );

    if (complete) {
      final cork = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, -w * 0.35, w * 0.76, w * 0.55),
        Radius.circular(w * 0.12),
      );
      canvas.drawRRect(cork, Paint()..color = const Color(0xFFC08A5B));
      canvas.drawRRect(
        cork,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.04
          ..color = const Color(0xFF8D5B32),
      );
    }
  }

  /// Zeichnet die Schichten mit waagerechten Grenzen – auch im gekippten
  /// Glas. Jede Schicht behält dabei ihre Menge (Fläche).
  void _paintLiquid(
      Canvas canvas, double w, double h, double stroke, double unit) {
    // Richtung „nach unten“ (Schwerkraft) und quer dazu, im Glas gemessen.
    final g = Offset(sin(tilt), cos(tilt));
    final e = Offset(cos(tilt), -sin(tilt));
    final inner = _interior(w, h, stroke);
    final big = (w + h) * 2;
    final visible = [
      for (var i = 0; i < layers.length; i++)
        if (layers[i].amount > 0.001) i,
    ];

    Offset at(double s, double d) => e * s + g * d;
    Path band(double Function(double) upper, double Function(double) lower) {
      final path = Path();
      const steps = 28;
      final span = w + h;
      for (var i = 0; i <= steps; i++) {
        final s = -span + 2 * span * i / steps;
        final p = at(s, upper(s));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      for (var i = steps; i >= 0; i--) {
        final s = -span + 2 * span * i / steps;
        final p = at(s, lower(s));
        path.lineTo(p.dx, p.dy);
      }
      return path..close();
    }

    final amp = unit * 0.22 * wave;
    final waveLength = w * 1.15;
    double surface(double depth, double s) =>
        depth - amp * sin(2 * pi * s / waveLength + wavePhase);

    var cumulative = 0.0;
    double? deeper;
    for (final i in visible) {
      final layer = layers[i];
      cumulative += layer.amount;
      // Grenze so legen, dass darunter genau die Menge [cumulative] steht.
      final flatY = (h - stroke) - unit * cumulative;
      final depth = tilt == 0
          ? flatY
          : _depthForArea(
              inner, g, _areaBeyond(inner, const Offset(0, 1), flatY));
      final isTop = i == visible.last;
      final lower = deeper ?? big;
      final upper =
          isTop ? (double s) => surface(depth, s) : (double _) => depth;
      final color = labColors[layer.color % labColors.length];
      canvas.drawPath(band(upper, (_) => lower), Paint()..color = color);
      // Leichter Glanz oben auf jeder Schicht
      canvas.drawPath(
        band(upper, (s) => min(lower, upper(s) + unit * 0.12)),
        Paint()..color = Colors.white.withValues(alpha: 0.18),
      );
      if (symbols && tilt == 0 && layer.amount >= 0.6) {
        _drawSymbols(canvas, layer, w, lower == big ? h - stroke : lower, unit);
      }
      deeper = depth;
    }
  }

  /// Kippwinkel (im Uhrzeigersinn, 0 … π/2), bei dem die Menge [volume]
  /// gerade bis an die untere Kante der Glasöffnung reicht – so weit muss
  /// das Glas zum Gießen gekippt werden.
  static double pourAngle(double w, double h, int capacity, double volume) {
    final stroke = w * 0.07;
    final unit = (h - headroom(w) - stroke) / capacity;
    final inner = _interior(w, h, stroke);
    final target =
        _areaBeyond(inner, const Offset(0, 1), (h - stroke) - unit * volume);
    final lip = Offset(w - stroke, 0);
    double held(double a) {
      final g = Offset(sin(a), cos(a));
      return _areaBeyond(inner, g, lip.dx * g.dx + lip.dy * g.dy);
    }

    var lo = 0.0;
    var hi = pi / 2;
    for (var i = 0; i < 30; i++) {
      final mid = (lo + hi) / 2;
      if (held(mid) > target) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return (lo + hi) / 2;
  }

  /// Innenraum des Glases als Vieleck (für die Flächenberechnung).
  static List<Offset> _interior(double w, double h, double inset) {
    final r = w / 2 - inset;
    final cy = h - w / 2;
    return [
      Offset(inset, 0),
      Offset(inset, cy),
      for (var i = 1; i < 16; i++)
        Offset(w / 2 - r * cos(pi * i / 16), cy + r * sin(pi * i / 16)),
      Offset(w - inset, cy),
      Offset(w - inset, 0),
    ];
  }

  /// Fläche des Vielecks auf der Seite mit p·g ≥ c (unterhalb der Linie).
  static double _areaBeyond(List<Offset> poly, Offset g, double c) {
    final clipped = <Offset>[];
    for (var i = 0; i < poly.length; i++) {
      final a = poly[i];
      final b = poly[(i + 1) % poly.length];
      final da = a.dx * g.dx + a.dy * g.dy - c;
      final db = b.dx * g.dx + b.dy * g.dy - c;
      if (da >= 0) clipped.add(a);
      if ((da >= 0) != (db >= 0)) {
        final t = da / (da - db);
        clipped.add(a + (b - a) * t);
      }
    }
    var area = 0.0;
    for (var i = 0; i < clipped.length; i++) {
      final a = clipped[i];
      final b = clipped[(i + 1) % clipped.length];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    return area.abs() / 2;
  }

  /// Tiefe c, bei der unterhalb genau [area] Fläche liegt.
  static double _depthForArea(List<Offset> poly, Offset g, double area) {
    var lo = double.infinity;
    var hi = -double.infinity;
    for (final p in poly) {
      final d = p.dx * g.dx + p.dy * g.dy;
      lo = min(lo, d);
      hi = max(hi, d);
    }
    for (var i = 0; i < 30; i++) {
      final mid = (lo + hi) / 2;
      if (_areaBeyond(poly, g, mid) > area) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return (lo + hi) / 2;
  }

  void _drawSymbols(
      Canvas canvas, Layer layer, double w, double bottom, double unit) {
    final symbol = labSymbols[layer.color % labSymbols.length];
    final fontSize = min(w * 0.42, unit * 0.6);
    final tp = _symbolCache.putIfAbsent(
      '$symbol@${fontSize.toStringAsFixed(1)}',
      () => TextPainter(
        text: TextSpan(
          text: symbol,
          style: TextStyle(
            fontSize: fontSize,
            color: Colors.white.withValues(alpha: 0.85),
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    final whole = layer.amount.floor();
    for (var i = 0; i < whole; i++) {
      final cy = bottom - unit * (i + 0.5);
      tp.paint(canvas, Offset(w / 2 - tp.width / 2, cy - tp.height / 2));
    }
  }

  /// Glasform: oben offen, unten rund. [inset] verkleinert die Form.
  static Path _glassPath(double w, double h, double inset) {
    final r = w / 2 - inset;
    return Path()
      ..moveTo(inset, 0)
      ..lineTo(inset, h - w / 2)
      ..arcToPoint(
        Offset(w - inset, h - w / 2),
        radius: Radius.circular(r),
        clockwise: false,
      )
      ..lineTo(w - inset, 0);
  }

  @override
  bool shouldRepaint(TubePainter old) => true;
}
