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
  });

  final List<Layer> layers;
  final int capacity;
  final bool symbols;
  final bool complete;
  final bool selected;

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
    canvas.save();
    canvas.clipPath(_glassPath(w, h, stroke));
    final top = headroom(w);
    final unit = (h - top - stroke) / capacity;
    var y = h - stroke;
    for (final layer in layers) {
      if (layer.amount <= 0) continue;
      final lh = unit * layer.amount;
      final rect = Rect.fromLTRB(0, y - lh, w, y + 0.5);
      final color = labColors[layer.color % labColors.length];
      canvas.drawRect(rect, Paint()..color = color);
      // Leichter Glanz oben auf jeder Schicht
      canvas.drawRect(
        Rect.fromLTRB(0, y - lh, w, y - lh + min(lh, unit * 0.12)),
        Paint()..color = Colors.white.withValues(alpha: 0.18),
      );
      if (symbols && layer.amount >= 0.6) {
        _drawSymbols(canvas, layer, w, y, unit);
      }
      y -= lh;
    }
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
