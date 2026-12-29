import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';

import '../buchstaben/letter_levels.dart';
import 'coloring_data.dart';

/// Zeichenfläche für die Ausmalblätter: Bildschirm oder PDF. Beide bekommen
/// dieselben Befehle, damit die Vorschau genau dem Ausdruck entspricht.
abstract class SheetSurface {
  void path(VectorPath path, {int? fill, int? stroke, double width = 0});

  /// Verschiebt, vergrößert und beschneidet alles bis zum nächsten [pop].
  void push({double dx = 0, double dy = 0, double scale = 1, VectorPath? clip});
  void pop();

  /// Kleingedrucktes in einer gewöhnlichen Schrift.
  void smallText(String text, double x, double y, double size,
      {bool right = false});
}

const _outline = 0xFF333333;
const _white = 0xFFFFFFFF;
const _grey = 0xFF777777;

/// Größe des Blattes in Millimetern (A4).
const sheetSize = Size(210, 297);

/// Zeichnet das Bild. Ohne [signs] wird es ausgemalt, sonst stehen die
/// Buchstaben in den weißen Feldern. [fillOf] ersetzt die Farben der Teile
/// (nach Nummer), [outline] die der Linien.
void drawPicture(
  SheetSurface s,
  ColoringData data,
  ColoringPicture picture, {
  Map<String, String>? signs,
  int Function(int part)? fillOf,
  int outline = _outline,
}) {
  for (final (i, part) in picture.parts.indexed) {
    final int? fill;
    if (part.color == null && part.fill == null) {
      fill = null;
    } else if (fillOf != null) {
      fill = fillOf(i);
    } else if (part.color == null) {
      fill = part.fill;
    } else {
      fill = signs == null ? data.palette[part.color] : _white;
    }
    if (part.clip != null) s.push(clip: part.clip);
    if (part.shapes.length > 1) {
      // Gemeinsamer Umriss: erst alle Linien doppelt breit, dann füllen.
      if (part.line > 0) {
        for (final d in part.shapes) {
          s.path(d, stroke: outline, width: part.line * 2);
        }
      }
      for (final d in part.shapes) {
        s.path(d, fill: fill);
      }
    } else {
      s.path(
        part.shapes.single,
        fill: fill,
        stroke: part.line > 0 ? outline : null,
        width: part.line,
      );
    }
    if (part.clip != null) {
      s.pop();
      s.path(part.clip!, stroke: outline, width: 7);
    }
  }
  if (signs != null) drawSpots(s, data, picture, signs);
}

/// Schreibt die Buchstaben in die Felder, außer an den Stellen [skip].
void drawSpots(
  SheetSurface s,
  ColoringData data,
  ColoringPicture picture,
  Map<String, String> signs, {
  Set<int> skip = const {},
}) {
  for (final (i, spot) in picture.spots.indexed) {
    if (skip.contains(i)) continue;
    final char = spotLetter(picture, signs, i);
    final size = spot.size * 1.15;
    final glyph = data.font[char];
    drawText(s, data.font, char, spot.x,
        spot.y - glyph.bounds.center.dy * size / 1000, size,
        color: 0xFF555555, center: true);
  }
}

/// Text in Grundschrift, [y] ist die Grundlinie.
void drawText(
  SheetSurface s,
  GlyphFont font,
  String text,
  double x,
  double y,
  double size, {
  int color = 0xFF000000,
  bool center = false,
  double bold = 0,
}) {
  final k = size / 1000;
  if (center) x -= font.widthOf(text) * size / 2;
  for (final char in text.split('')) {
    final glyph = font[char];
    s.push(dx: x, dy: y, scale: k);
    s.path(glyph.path,
        fill: color, stroke: bold > 0 ? color : null, width: bold / k);
    s.pop();
    x += glyph.width * k;
  }
}

/// Zeichnet das ganze A4-Blatt (in Millimetern): oben Schreibzeilen, unten
/// das Bild mit den Buchstaben. [coloredPencils] = Stifte in Farbe.
void drawSheet(
  SheetSurface s,
  ColoringData data,
  ColoringPicture picture,
  Map<String, String> signs, {
  bool coloredPencils = true,
}) {
  final font = data.font;
  final upper = picture.letter, lower = picture.letter.toLowerCase();
  void line(double x1, double y1, double x2, double y2, int color, double w) =>
      s.path(VectorPath.polygon([x1, y1, x2, y2], close: false),
          stroke: color, width: w);

  // Kopf. Lange Wörter werden kleiner, damit sie vor das Namensfeld passen.
  const left = 22.0, right = 200.0;
  drawText(s, font, '$upper $lower', left, 25, 20);
  final wordX = max(59.0, 30 + 20 * font.widthOf('$upper $lower'));
  drawText(s, font, picture.word, wordX, 25,
      min(20, (114 - wordX) / font.widthOf(picture.word)));
  drawText(s, font, 'Name:', 122, 20, 6);
  line(141, 20.5, right, 20.5, 0xFF888888, .3);

  // Fünf Schreibzeilen, Großbuchstaben 10 mm hoch.
  const size = 10 / .81;
  final xHeight = -font['x'].bounds.top / 1000 * size;
  final rows = [
    (upper, upper, 6), (upper, upper, 3), //
    (lower, lower, 6), (lower, lower, 3), (upper, lower, 6),
  ];
  for (final (i, (a, b, count)) in rows.indexed) {
    final base = 44 + i * 16.5;
    s.path(VectorPath.rect(left, base - xHeight, right - left, xHeight),
        fill: 0xFFF1F1F1);
    for (final y in [base - 10, base - xHeight, base + .25 * size]) {
      line(left, y, right, y, 0xFFBBBBBB, .2);
    }
    line(left, base, right, base, _grey, .35);
    final models = a == b ? 1 : 2;
    for (var k = 0; k < count; k++) {
      final char = k.isEven ? a : b;
      if (k < models) {
        drawText(s, font, char, 25 + k * 14, base, size);
      } else {
        drawText(s, data.dots, char, 25 + k * 14, base, size,
            color: 0xFF555555, bold: .28);
      }
    }
  }

  // Stifte mit Farbnamen, damit es auch ohne Farbdruck geht.
  for (final (i, color) in picture.colors.indexed) {
    final sign = signs[color]!;
    final fill = coloredPencils ? data.palette[color]! : _white;
    void shape(List<double> p, int c) =>
        s.path(VectorPath.polygon(p), fill: c, stroke: _outline, width: .35);
    s.push(dx: left + i * 30, dy: 120);
    shape([0, .4, 15, .4, 20, 4, 15, 7.6, 0, 7.6],
        coloredPencils ? 0xFFF6DFBD : _white);
    shape([0, .4, 15, .4, 15, 7.6, 0, 7.6], fill);
    shape([18.2, 2.7, 20, 4, 18.2, 5.3], fill);
    final name = min(4.6, 13.6 / font.widthOf(color));
    drawText(s, font, color, 7.5, 4 + name * .28, name, center: true);
    drawText(s, font, sign, 20.8, 7.4, min(9.5, 7.8 / font.widthOf(sign)));
    s.pop();
  }

  // Bild mit Rahmen.
  s.push(
    dx: left,
    dy: 133.5,
    scale: (right - left) / data.width,
    clip: VectorPath.rect(0, 0, data.width, data.height),
  );
  drawPicture(s, data, picture, signs: signs);
  s.path(VectorPath.rect(3, 3, data.width - 6, data.height - 6),
      stroke: _outline, width: 7);
  s.pop();

  if (picture.hasWhite) {
    s.smallText('Felder ohne Buchstaben bleiben weiß.', left, 276, 3);
  }
  s.smallText(grundschriftCredit, right, 276, 3, right: true);
  // Mitte für den Locher.
  line(5, 148.5, 12, 148.5, _grey, .35);
}

/// Zeichnet auf den Bildschirm.
class CanvasSurface implements SheetSurface {
  CanvasSurface(this.canvas);

  final Canvas canvas;

  @override
  void path(VectorPath path, {int? fill, int? stroke, double width = 0}) {
    if (fill != null) canvas.drawPath(path.ui, Paint()..color = Color(fill));
    if (stroke != null) {
      canvas.drawPath(
        path.ui,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Color(stroke),
      );
    }
  }

  @override
  void push(
      {double dx = 0, double dy = 0, double scale = 1, VectorPath? clip}) {
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);
    if (clip != null) canvas.clipPath(clip.ui);
  }

  @override
  void pop() => canvas.restore();

  @override
  void smallText(String text, double x, double y, double size,
      {bool right = false}) {
    // In Millimetern wäre die Schrift winzig: größer setzen, dann verkleinern.
    final tp = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size * 10, color: const Color(_grey)),
      ),
    )..layout();
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(.1);
    tp.paint(
      canvas,
      Offset(right ? -tp.width : 0,
          -tp.computeDistanceToActualBaseline(TextBaseline.alphabetic)),
    );
    canvas.restore();
    tp.dispose();
  }
}

/// Zeichnet in eine PDF-Seite. Dort zeigt y nach oben und eine Einheit ist
/// 1/72 Zoll, deshalb liegt alles in einer gespiegelten Ebene.
class PdfSurface implements SheetSurface {
  PdfSurface(this._g, this._font, double pageHeight) {
    _g.saveContext();
    _g.setTransform(Matrix4.identity()
      ..translateByDouble(0, pageHeight, 0, 1)
      ..scaleByDouble(PdfPageFormat.mm, -PdfPageFormat.mm, 1, 1));
    _g.setLineCap(PdfLineCap.round);
    _g.setLineJoin(PdfLineJoin.round);
  }

  final PdfGraphics _g;
  final PdfFont _font;

  void finish() => _g.restoreContext();

  void _trace(VectorPath path) => path.visit(
        moveTo: _g.moveTo,
        lineTo: _g.lineTo,
        curveTo: _g.curveTo,
        close: _g.closePath,
      );

  @override
  void path(VectorPath path, {int? fill, int? stroke, double width = 0}) {
    if (fill == null && stroke == null) return;
    if (fill != null) _g.setFillColor(PdfColor.fromInt(fill));
    if (stroke != null) {
      _g.setStrokeColor(PdfColor.fromInt(stroke));
      _g.setLineWidth(width);
    }
    _trace(path);
    if (stroke == null) {
      _g.fillPath();
    } else if (fill == null) {
      _g.strokePath();
    } else {
      _g.fillAndStrokePath();
    }
  }

  @override
  void push(
      {double dx = 0, double dy = 0, double scale = 1, VectorPath? clip}) {
    _g.saveContext();
    if (dx != 0 || dy != 0 || scale != 1) {
      _g.setTransform(Matrix4.identity()
        ..translateByDouble(dx, dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1));
    }
    if (clip != null) {
      _trace(clip);
      _g.clipPath();
    }
  }

  @override
  void pop() => _g.restoreContext();

  @override
  void smallText(String text, double x, double y, double size,
      {bool right = false}) {
    final width = _font.stringMetrics(text).advanceWidth * size;
    _g.saveContext();
    _g.setTransform(Matrix4.identity()
      ..translateByDouble(right ? x - width : x, y, 0, 1)
      ..scaleByDouble(1, -1, 1, 1));
    _g.setFillColor(PdfColor.fromInt(_grey));
    _g.drawString(_font, size, text, 0, 0);
    _g.restoreContext();
  }
}

/// Das Blatt als PDF (eine A4-Seite).
Future<Uint8List> buildSheetPdf(
  ColoringData data,
  ColoringPicture picture,
  Map<String, String> signs, {
  bool coloredPencils = true,
}) {
  final document = PdfDocument();
  final page = PdfPage(document, pageFormat: PdfPageFormat.a4);
  final surface = PdfSurface(
      page.getGraphics(), PdfFont.helvetica(document), PdfPageFormat.a4.height);
  drawSheet(surface, data, picture, signs, coloredPencils: coloredPencils);
  surface.finish();
  return document.save();
}

/// Vorschau des ganzen Blattes.
class SheetPainter extends CustomPainter {
  SheetPainter(this.data, this.picture, this.signs,
      {required this.coloredPencils});

  final ColoringData data;
  final ColoringPicture picture;
  final Map<String, String> signs;
  final bool coloredPencils;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    canvas.scale(size.width / sheetSize.width);
    drawSheet(CanvasSurface(canvas), data, picture, signs,
        coloredPencils: coloredPencils);
  }

  @override
  bool shouldRepaint(SheetPainter old) =>
      old.picture != picture ||
      old.signs != signs ||
      old.coloredPencils != coloredPencils;
}

/// Das ausgemalte Bild, für die Auswahl.
class PicturePainter extends CustomPainter {
  PicturePainter(this.data, this.picture);

  final ColoringData data;
  final ColoringPicture picture;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / data.width, size.height / data.height);
    drawPicture(CanvasSurface(canvas), data, picture);
  }

  @override
  bool shouldRepaint(PicturePainter old) => old.picture != picture;
}
