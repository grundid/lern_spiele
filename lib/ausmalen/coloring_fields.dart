import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'coloring_data.dart';
import 'coloring_sheet.dart';

/// Ein Feld zum Ausmalen: eine von Linien umschlossene Fläche.
class ColoringField {
  ColoringField._(this.color, this.spots, this.bounds, this.image);

  /// Name der Malfarbe.
  final String color;

  /// Nummern der Buchstaben in diesem Feld ([ColoringPicture.spots]).
  final List<int> spots;

  /// Lage im Bild.
  final Rect bounds;

  /// Die Fläche in ihrer Farbe, bis unter die Linien, sonst durchsichtig.
  final ui.Image image;

  void draw(Canvas canvas, [double opacity = 1]) => canvas.drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        bounds,
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = Color.fromRGBO(0, 0, 0, opacity),
      );
}

/// Zeichnet das unausgemalte Bild [lines] über die Farben: Weiß lässt sie
/// durch, die Linien bleiben stehen. Einmal für alle Felder, denn einzelnes
/// Multiplizieren zieht auf iOS Streifen durchs Bild und ist langsam.
void drawLinesOver(Canvas canvas, ui.Picture lines, Size size) {
  canvas.saveLayer(Offset.zero & size, Paint()..blendMode = BlendMode.multiply);
  canvas.drawPicture(lines);
  canvas.restore();
}

/// Die Felder eines Bildes. Sie entstehen wie in tool/ausmalbilder/blatt.js:
/// Das Bild wird klein gemalt, jeder Teil in einer eigenen Kennfarbe; jede
/// zusammenhängende Fläche mit einem Buchstaben ist ein Feld.
class ColoringFields {
  ColoringFields._(this.fields, this._map, this._w, this._h);

  /// Rasterpunkte je Bildeinheit.
  static const _k = 0.5;

  /// So weit reicht die Farbe unter die Linien (in Rasterpunkten).
  static const _spread = 8;

  final List<ColoringField> fields;

  /// Nummer des Feldes je Rasterpunkt, -1 = kein Feld.
  final Int16List _map;
  final int _w, _h;

  void dispose() {
    for (final f in fields) {
      f.image.dispose();
    }
  }

  /// Das Feld an der Stelle [p] (oder `null`).
  int? fieldAt(Offset p) {
    final x = (p.dx * _k).floor(), y = (p.dy * _k).floor();
    if (x < 0 || y < 0 || x >= _w || y >= _h) return null;
    final f = _map[y * _w + x];
    return f < 0 ? null : f;
  }

  /// Das nächste Feld im Umkreis, das [test] erfüllt. So lassen sich auch
  /// kleine Felder mit dem Finger treffen.
  int? nearest(Offset p, double radius, bool Function(int field) test) {
    final cx = (p.dx * _k).floor(), cy = (p.dy * _k).floor();
    final r = (radius * _k).ceil();
    int? best;
    var bestD = r * r + 1;
    for (var y = max(0, cy - r); y <= min(_h - 1, cy + r); y++) {
      for (var x = max(0, cx - r); x <= min(_w - 1, cx + r); x++) {
        final d = (x - cx) * (x - cx) + (y - cy) * (y - cy);
        if (d >= bestD) continue;
        final f = _map[y * _w + x];
        if (f >= 0 && test(f)) {
          best = f;
          bestD = d;
        }
      }
    }
    return best;
  }

  static Future<ColoringFields> build(
      ColoringData data, ColoringPicture picture) async {
    final w = (data.width * _k).round(), h = (data.height * _k).round();

    // Kennfarbe eines Teils: Stufen von 40, damit kleine Rundungsfehler der
    // Grafikkarte nicht stören. Schwarz bleibt den Linien.
    int key(int i) {
      final n = i + 1;
      return 0xFF000000 |
          (n % 7) * 40 << 16 |
          (n ~/ 7 % 7) * 40 << 8 |
          (n ~/ 49) * 40;
    }

    assert(picture.parts.length < 342);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(_k);
    drawPicture(CanvasSurface(canvas), data, picture,
        fillOf: key, outline: 0xFF000000);
    final drawing = recorder.endRecording();
    final image = await drawing.toImage(w, h);
    drawing.dispose();
    final px = (await image.toByteData())!;
    image.dispose();

    // Welcher Teil liegt an welchem Punkt? -1 = Linie.
    final part = Int16List(w * h);
    int level(int v) {
      final n = (v + 20) ~/ 40;
      return (v - n * 40).abs() <= 4 ? n : -1;
    }

    for (var i = 0; i < w * h; i++) {
      final r = level(px.getUint8(4 * i));
      final g = level(px.getUint8(4 * i + 1));
      final b = level(px.getUint8(4 * i + 2));
      final n = r < 0 || g < 0 || b < 0 ? 0 : r + 7 * g + 49 * b;
      part[i] = n <= picture.parts.length ? n - 1 : -1;
    }

    // Von jedem Buchstaben aus die Fläche füllen.
    final map = Int16List(w * h)..fillRange(0, w * h, -1);
    final colors = <String>[];
    final spots = <List<int>>[];
    final areas = <List<int>>[];
    for (final (s, spot) in picture.spots.indexed) {
      final start = (spot.y * _k).floor() * w + (spot.x * _k).floor();
      if (map[start] >= 0) {
        spots[map[start]].add(s);
        continue;
      }
      final v = part[start];
      if (v < 0 || picture.parts[v].color != spot.color) continue;
      final id = areas.length;
      final area = [start];
      map[start] = id;
      void visit(int q) {
        if (map[q] < 0 && part[q] == v) {
          map[q] = id;
          area.add(q);
        }
      }

      for (var i = 0; i < area.length; i++) {
        final q = area[i], x = q % w;
        if (x > 0) visit(q - 1);
        if (x < w - 1) visit(q + 1);
        if (q >= w) visit(q - w);
        if (q < w * (h - 1)) visit(q + w);
      }
      colors.add(spot.color);
      spots.add([s]);
      areas.add(area);
    }

    // Winzige Ecken ohne Buchstaben gehören zum nächsten Feld ihrer Farbe.
    for (var start = 0; start < w * h; start++) {
      final v = part[start];
      if (map[start] != -1 || v < 0) continue;
      final corner = [start];
      map[start] = -2;
      void visit(int q) {
        if (map[q] == -1 && part[q] == v) {
          map[q] = -2;
          corner.add(q);
        }
      }

      for (var i = 0; i < corner.length; i++) {
        final q = corner[i], x = q % w;
        if (x > 0) visit(q - 1);
        if (x < w - 1) visit(q + 1);
        if (q >= w) visit(q - w);
        if (q < w * (h - 1)) visit(q + w);
      }
      final color = picture.parts[v].color;
      // Einzelne Punkte sind nur Farbränder und zählen als Linie.
      final speck = corner.length < (color == null ? 12 : 4);
      // Augen, Wolken und andere feste Teile bleiben, wie sie sind.
      if (color == null && !speck) continue;
      final id = speck
          ? null
          : _nearestOf(
              map, w, h, start % w, start ~/ w, (id) => colors[id] == color);
      if (id == null) {
        for (final q in corner) {
          map[q] = -1;
          part[q] = -1;
        }
        continue;
      }
      for (final q in corner) {
        map[q] = id;
        areas[id].add(q);
      }
    }

    // Unter die Linien ausdehnen, damit kein weißer Saum bleibt. Augen,
    // Wolken und andere feste Teile bleiben frei.
    bool fixed(int q) =>
        q >= 0 &&
        q < w * h &&
        part[q] >= 0 &&
        picture.parts[part[q]].color == null;
    bool free(int q) =>
        map[q] < 0 &&
        !fixed(q) &&
        !fixed(q - 1) &&
        !fixed(q + 1) &&
        !fixed(q - w) &&
        !fixed(q + w);
    var edge = [for (final a in areas) ...a];
    for (var step = 0; step < _spread; step++) {
      final next = <int>[];
      for (final q in edge) {
        final id = map[q], x = q % w;
        void visit(int n) {
          if (free(n)) {
            map[n] = id;
            areas[id].add(n);
            next.add(n);
          }
        }

        if (x > 0) visit(q - 1);
        if (x < w - 1) visit(q + 1);
        if (q >= w) visit(q - w);
        if (q < w * (h - 1)) visit(q + w);
      }
      edge = next;
    }

    final fields = await Future.wait([
      for (var id = 0; id < areas.length; id++)
        _field(colors[id], data.palette[colors[id]]!, spots[id], areas[id], w),
    ]);
    return ColoringFields._(fields, map, w, h);
  }

  /// Sucht in wachsenden Quadraten um ([cx], [cy]) nach einem Feld.
  static int? _nearestOf(
      Int16List map, int w, int h, int cx, int cy, bool Function(int id) test) {
    int? at(int x, int y) {
      if (x < 0 || y < 0 || x >= w || y >= h) return null;
      final id = map[y * w + x];
      return id >= 0 && test(id) ? id : null;
    }

    for (var r = 1; r < 120; r++) {
      for (var d = -r; d <= r; d++) {
        final id = at(cx + d, cy - r) ??
            at(cx + d, cy + r) ??
            at(cx - r, cy + d) ??
            at(cx + r, cy + d);
        if (id != null) return id;
      }
    }
    return null;
  }

  static Future<ColoringField> _field(
      String color, int argb, List<int> spots, List<int> area, int w) async {
    var x0 = w, y0 = 1 << 30, x1 = 0, y1 = 0;
    for (final q in area) {
      final x = q % w, y = q ~/ w;
      x0 = min(x0, x);
      x1 = max(x1, x);
      y0 = min(y0, y);
      y1 = max(y1, y);
    }
    final bw = x1 - x0 + 1, bh = y1 - y0 + 1;
    final pixels = Uint8List(bw * bh * 4);
    for (final q in area) {
      final i = ((q ~/ w - y0) * bw + q % w - x0) * 4;
      pixels[i] = argb >> 16 & 255;
      pixels[i + 1] = argb >> 8 & 255;
      pixels[i + 2] = argb & 255;
      pixels[i + 3] = 255;
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
        pixels, bw, bh, ui.PixelFormat.rgba8888, done.complete);
    return ColoringField._(
      color,
      spots,
      Rect.fromLTWH(x0 / _k, y0 / _k, bw / _k, bh / _k),
      await done.future,
    );
  }
}
