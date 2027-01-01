import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../buchstaben/letter_levels.dart';

/// Vektorpfad aus M, L, C und Z mit absoluten Koordinaten (y nach unten).
class VectorPath {
  VectorPath(this.ops, this.points);

  /// Liest das Format von tool/ausmalbilder/export_app.py: alles durch
  /// einzelne Leerzeichen getrennt.
  factory VectorPath.parse(String text) {
    final ops = StringBuffer();
    final points = <double>[];
    for (final t in text.split(' ')) {
      switch (t) {
        case 'M' || 'L' || 'C' || 'Z':
          ops.write(t);
        case '':
          break;
        default:
          points.add(double.parse(t));
      }
    }
    return VectorPath(ops.toString(), points);
  }

  factory VectorPath.rect(double x, double y, double w, double h) =>
      VectorPath('MLLLZ', [x, y, x + w, y, x + w, y + h, x, y + h]);

  factory VectorPath.polygon(List<double> points, {bool close = true}) =>
      VectorPath(
          'M${'L' * (points.length ~/ 2 - 1)}${close ? 'Z' : ''}', points);

  final String ops;
  final List<double> points;

  void visit({
    required void Function(double x, double y) moveTo,
    required void Function(double x, double y) lineTo,
    required void Function(
            double x1, double y1, double x2, double y2, double x, double y)
        curveTo,
    required void Function() close,
  }) {
    final p = points;
    var i = 0;
    for (var k = 0; k < ops.length; k++) {
      switch (ops[k]) {
        case 'M':
          moveTo(p[i], p[i + 1]);
          i += 2;
        case 'L':
          lineTo(p[i], p[i + 1]);
          i += 2;
        case 'C':
          curveTo(p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4], p[i + 5]);
          i += 6;
        case 'Z':
          close();
      }
    }
  }

  /// Zum Zeichnen auf dem Bildschirm (einmal gebaut, dann behalten).
  late final Path ui = () {
    final path = Path();
    visit(
      moveTo: path.moveTo,
      lineTo: path.lineTo,
      curveTo: path.cubicTo,
      close: path.close,
    );
    return path;
  }();
}

/// Ein Zeichen der Grundschrift, 1000 Einheiten je Geviert, Grundlinie y = 0.
class Glyph {
  Glyph(this.width, this.path);

  final double width;
  final VectorPath path;

  late final Rect bounds = path.ui.getBounds();
}

/// Die Umrisse eines Schnitts der Grundschrift.
class GlyphFont {
  GlyphFont(this._raw);

  final Map<String, dynamic> _raw;
  final Map<String, Glyph> _glyphs = {};

  Glyph operator [](String char) => _glyphs[char] ??= () {
        final g = _raw[char] as List<dynamic>?;
        if (g == null) throw ArgumentError('Zeichen fehlt: $char');
        return Glyph(
            (g[0] as num).toDouble(), VectorPath.parse(g[1] as String));
      }();

  /// Breite eines Textes bei Schriftgröße 1.
  double widthOf(String text) =>
      text.split('').fold(0.0, (w, c) => w + this[c].width) / 1000;
}

/// Ein Teil eines Bildes. Die Teile liegen von hinten nach vorn übereinander.
class PicturePart {
  PicturePart(
      {this.color, this.fill, this.line = 0, required this.shapes, this.clip});

  /// Name der Malfarbe; `null` bei Augen, Linien und Wolken.
  final String? color;

  /// Feste Füllfarbe, wenn es keine Malfarbe ist; `null` = nur Linie.
  final int? fill;

  /// Strichstärke des Umrisses.
  final double line;

  /// Mehrere Formen bekommen einen gemeinsamen Umriss.
  final List<VectorPath> shapes;
  final VectorPath? clip;
}

/// Platz für einen Buchstaben in einem Feld.
class LetterSpot {
  const LetterSpot(this.x, this.y, this.size, this.color);

  final double x, y, size;
  final String color;
}

/// Ein Ausmalbild zu einem Buchstaben.
class ColoringPicture {
  ColoringPicture({
    required this.letter,
    required this.word,
    required this.parts,
    required this.spots,
  });

  final String letter;
  final String word;
  final List<PicturePart> parts;
  final List<LetterSpot> spots;

  /// Farben des Bildes, die häufigste zuerst.
  late final List<String> colors = () {
    final count = <String, int>{};
    for (final s in spots) {
      count[s.color] = (count[s.color] ?? 0) + 1;
    }
    final names = count.keys.toList();
    final order = {for (final (i, n) in names.indexed) n: i};
    names.sort((a, b) {
      final c = count[b]!.compareTo(count[a]!);
      return c != 0 ? c : order[a]!.compareTo(order[b]!);
    });
    return names;
  }();

  /// Der wievielte Buchstabe seiner Farbe ist [spots]`[i]`?
  late final List<int> spotNumbers = () {
    final count = <String, int>{};
    return [
      for (final s in spots)
        count.update(s.color, (n) => n + 1, ifAbsent: () => 0),
    ];
  }();

  /// Gibt es Felder, die weiß bleiben (z. B. Wolken)?
  late final bool hasWhite =
      parts.any((p) => p.fill == 0xFFFFFFFF && p.line > 0);
}

/// Alle Bilder und Schriften für die Ausmalblätter
/// (erzeugt mit tool/ausmalbilder/export_app.py).
class ColoringData {
  ColoringData._({
    required this.width,
    required this.height,
    required this.palette,
    required this.pictures,
    required this.font,
    required this.dots,
  });

  factory ColoringData.fromJson(Map<String, dynamic> json) {
    int hex(String s) {
      var h = s.substring(1);
      if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
      return 0xFF000000 | int.parse(h, radix: 16);
    }

    final palette = (json['palette'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, hex(v as String)));
    final raw = json['bilder'] as Map<String, dynamic>;
    return ColoringData._(
      width: (json['breite'] as num).toDouble(),
      height: (json['hoehe'] as num).toDouble(),
      palette: palette,
      font: GlyphFont(json['schrift'] as Map<String, dynamic>),
      dots: GlyphFont(json['punkte'] as Map<String, dynamic>),
      pictures: {
        for (final level in letterLevels)
          level.upper: () {
            final b = raw[level.upper] as Map<String, dynamic>;
            return ColoringPicture(
              letter: level.upper,
              word: b['wort'] as String,
              parts: [
                for (final t
                    in (b['teile'] as List).cast<Map<String, dynamic>>())
                  () {
                    final f = t['f'] as String?;
                    final fixed = f == null || f.startsWith('#');
                    return PicturePart(
                      color: fixed ? null : f,
                      fill: f != null && fixed ? hex(f) : null,
                      line: (t['l'] as num).toDouble(),
                      shapes: [
                        for (final d in (t['d'] as List).cast<String>())
                          VectorPath.parse(d),
                      ],
                      clip: t['c'] == null
                          ? null
                          : VectorPath.parse(t['c'] as String),
                    );
                  }(),
              ],
              spots: [
                for (final s in (b['felder'] as List).cast<List<dynamic>>())
                  LetterSpot(
                    (s[0] as num).toDouble(),
                    (s[1] as num).toDouble(),
                    (s[2] as num).toDouble(),
                    s[3] as String,
                  ),
              ],
            );
          }(),
      },
    );
  }

  static Future<ColoringData>? _loading;

  /// Schon geladene Daten, damit die Auswahl beim nächsten Mal sofort da ist.
  static ColoringData? loaded;

  static Future<ColoringData> load() => _loading ??= rootBundle
      .loadString('assets/ausmalbilder.json', cache: false)
      .then((s) => loaded =
          ColoringData.fromJson(jsonDecode(s) as Map<String, dynamic>));

  /// Bildgröße; alle Bilder sind gleich groß.
  final double width, height;
  final Map<String, int> palette;

  /// Bilder nach Großbuchstabe, in der Reihenfolge des Alphabets.
  final Map<String, ColoringPicture> pictures;
  final GlyphFont font;
  final GlyphFont dots;
}

/// Diese Buchstaben sehen groß und klein (fast) gleich aus. Einzeln in einem Feld
/// sind sie nicht zu unterscheiden, deshalb teilen sich beide eine Farbe.
const sameUpperLower = 'CIJKLOPSUVWXYZÖÜ';

/// Damit füllen wir auf, solange noch zu wenige Buchstaben geübt sind.
const starterLetters = ['A', 'E', 'L', 'M', 'O', 'N', 'T', 'S', 'R', 'D'];

/// Was für [letter] in den Feldern steht: „A“ und „a“ mit eigener Farbe oder
/// „Oo“ mit einer gemeinsamen.
List<String> signsOf(String letter) => sameUpperLower.contains(letter)
    ? ['$letter${letter.toLowerCase()}']
    : [letter, letter.toLowerCase()];

/// Wählt die Buchstaben, die neben [letter] ins Bild kommen, bis [signs]
/// Farben belegt sind: zuerst geübte ([practised]), dann [starterLetters].
/// Ähnliche Buchstaben (b/d, A/Ä) kommen nur vor, wenn es sonst nicht reicht.
List<String> pickHelpers(
  String letter,
  Set<String> practised, {
  required int signs,
  Random? random,
}) {
  final similar = {
    ...?lookAlikes[letter]?.split(''),
    ...?lookAlikes[letter.toLowerCase()]?.toUpperCase().split(''),
  };
  List<String> sorted(Iterable<String> letters) {
    final all = letters.where((l) => l != letter).toList();
    if (random != null) all.shuffle(random);
    return [
      ...all.where((l) => !similar.contains(l)),
      ...all.where(similar.contains),
    ];
  }

  final helpers = <String>[];
  var count = signsOf(letter).length;
  for (final l in [
    ...sorted(letterLevels.map((l) => l.upper).where(practised.contains)),
    ...sorted(starterLetters.where((l) => !practised.contains(l))),
  ]) {
    if (count >= signs) break;
    // Großes I und kleines l sehen gleich aus: nie beide auf ein Blatt.
    final used = {letter, ...helpers};
    if (l == 'I' && used.contains('L') || l == 'L' && used.contains('I')) {
      continue;
    }
    helpers.add(l);
    count += signsOf(l).length;
  }
  return helpers;
}

/// Der Buchstabe an der Stelle [spot]; bei „Oo“ abwechselnd groß und klein.
String spotLetter(
    ColoringPicture picture, Map<String, String> signs, int spot) {
  final sign = signs[picture.spots[spot].color]!;
  return sign[picture.spotNumbers[spot] % sign.length];
}

/// So wird ein Zeichen vorgelesen: „großes Emm“, „kleines Emm“ oder, wenn
/// beide gleich aussehen, einfach „O“.
String spokenSign(String sign) {
  final name = letterNames[sign[0].toLowerCase()]!;
  if (sameUpperLower.contains(sign[0].toUpperCase())) return name;
  return sign == sign.toUpperCase() ? 'großes $name' : 'kleines $name';
}

/// Ordnet den Farben des Bildes ihre Zeichen zu; die häufigste Farbe bekommt
/// den Buchstaben des Blattes.
Map<String, String> assignSigns(ColoringPicture picture, List<String> helpers) {
  final signs = [picture.letter, ...helpers].expand(signsOf).toList();
  assert(signs.length >= picture.colors.length);
  return {
    for (final (i, color) in picture.colors.indexed) color: signs[i],
  };
}
