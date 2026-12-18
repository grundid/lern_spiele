import 'dart:math';
import 'dart:ui';

/// Gesichtsausdruck des Roboters.
enum BotMood { normal, happy, oops }

/// Wie der Roboter in diesem Moment aussieht (wird pro Bild berechnet).
class BotVisual {
  /// Position auf dem Gitter (Kommazahlen während der Fahrt).
  double x = 0;
  double y = 0;

  /// Höhe der Füße in Stufen.
  double z = 1;

  /// Blickrichtung als Kommazahl: 0 = se, 1 = sw, 2 = nw, 3 = ne.
  double angle = 0;

  /// Schritt-Phase der Beine (Bogenmaß) und wie stark sie ausholen (0–1).
  double stride = 0;
  double strideAmp = 0;

  /// Drehwinkel der Rollen.
  double wheel = 0;

  /// Neigung nach vorn (Bogenmaß).
  double lean = 0;

  /// Stauchen und Strecken beim Springen.
  double squashX = 1;
  double squashY = 1;

  /// Wie weit das Saugrohr zum Ziel ausgestreckt ist (0 = in Ruhe).
  double reach = 0;

  /// Wohin die Düse soll: Versatz zur Feldmitte in Gitter-Einheiten
  /// (setzt die Steuerung).
  Offset reachSpot = Offset.zero;

  /// Dasselbe Ziel auf dem Bildschirm in Roboter-Einheiten relativ zu den
  /// Füßen (rechnet der Bühnen-Painter aus [reachSpot] aus).
  Offset? reachTarget;

  /// Zittern beim Saugen (in Roboter-Einheiten).
  double vibrate = 0;

  /// Füllstand des Staubbehälters (0–1).
  double gauge = 0;

  /// Augen: 0 = offen, 1 = zu.
  double blink = 0;

  /// Auslenkung der Antenne (−1 bis 1).
  double antenna = 0;

  /// Kopfneigung (Bogenmaß).
  double headTilt = 0;

  BotMood mood = BotMood.normal;

  /// Winken mit dem Saugrohr (0 = nicht, 1 = ganz erhoben) und die Phase
  /// des Hin-und-her-Schwenkens.
  double wave = 0;
  double wavePhase = 0;

  /// Zeichenreihenfolge auf dem Brett (x + y, siehe Bühnen-Painter).
  double depth = 0;
}

const _ink = Color(0xFF22313F);
const _body = Color(0xFF26A69A);
const _bodyDark = Color(0xFF1F9083);
const _bodyLight = Color(0xFF8ED8CF);
const _head = Color(0xFFF4F7FB);
const _visor = Color(0xFF1D2B3A);
const _eye = Color(0xFF5CE1F0);
const _tank = Color(0xFFFF8F3D);
const _tankLight = Color(0xFFFFB877);
const _hose = Color(0xFF8796A3);
const _hoseRib = Color(0xFF5D6B78);
const _metal = Color(0xFFB0BEC5);
const _boot = Color(0xFFFFFFFF);
const _bootStripe = Color(0xFFFF6E8A);
const _wheelColor = Color(0xFFFFCA28);
const _leg = Color(0xFF607D8B);
const _dust = Color(0xFF8D6E63);
const _antennaBall = Color(0xFFFF5252);

/// Höhe des Roboters in Roboter-Einheiten (Füße bei y = 0, oben negativ).
const botHeight = 118.0;

Paint _fill(Color c) => Paint()..color = c;

final Paint _outline = Paint()
  ..color = _ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = 2.4
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

Paint _stroke(Color c, double width) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _shapeRRect(Canvas c, RRect r, Color color) {
  c.drawRRect(r, _fill(color));
  c.drawRRect(r, _outline);
}

void _shapeCircle(Canvas c, Offset center, double radius, Color color) {
  c.drawCircle(center, radius, _fill(color));
  c.drawCircle(center, radius, _outline);
}

/// Dicke Linie mit Umriss (Arme, Schlauch, Rohr).
void _tube(Canvas c, Path path, double width, Color color) {
  c.drawPath(path, _stroke(_ink, width + 2.4 * 2));
  c.drawPath(path, _stroke(color, width));
}

// -------------------------------------------------------------------
// Der Roboter als kleines 3D-Modell
// -------------------------------------------------------------------

/// Projektion der Roboter-Teile auf den Bildschirm.
///
/// Jedes Teil hat eine Position im Raum: a = nach vorn, b = nach rechts
/// (aus Sicht des Roboters), h = nach oben. [phi] ist die Blickrichtung:
/// 0 = schaut zum Betrachter, π/2 = schaut nach rechts, π = schaut weg.
class _Rig {
  _Rig(this.phi)
      : s = sin(phi),
        c = cos(phi);

  final double phi;
  final double s;
  final double c;

  /// Die Ansicht ist leicht von oben: Näheres liegt etwas tiefer.
  static const tilt = 0.22;

  Offset p(double a, double b, double h) =>
      Offset(a * s - b * c, -h + depth(a, b) * tilt);

  /// Wie weit ein Punkt zum Betrachter hin liegt (größer = weiter vorn).
  double depth(double a, double b) => a * c + b * s;
}

/// Sichtbare Flächen eines Kastens (in Bildschirmkoordinaten).
class _Faces {
  _Faces(this.outline);

  final RRect outline;

  /// Vorderseite (Blickrichtung des Roboters), falls sichtbar.
  Rect? front;

  /// Rückseite, falls sichtbar.
  Rect? back;

  /// Die sichtbare Seitenfläche.
  Rect? side;
}

/// Zeichnet einen abgerundeten Kasten mit Vorder- und Seitenfläche.
_Faces _box(
  Canvas cv,
  _Rig r, {
  double a = 0,
  double b = 0,
  required double w,
  required double d,
  required double top,
  required double bottom,
  double radius = 8,
  required Color color,
  required Color sideColor,
}) {
  var minX = double.infinity;
  var maxX = -double.infinity;
  for (final sa in const [-1.0, 1.0]) {
    for (final sb in const [-1.0, 1.0]) {
      final x = r.p(a + sa * d / 2, b + sb * w / 2, 0).dx;
      minX = min(minX, x);
      maxX = max(maxX, x);
    }
  }
  final dy = r.depth(a, b) * _Rig.tilt;
  final rect = Rect.fromLTRB(minX, -top + dy, maxX, -bottom + dy);
  final rr = RRect.fromRectAndRadius(
      rect, Radius.circular(min(radius, rect.width / 2)));
  cv.drawRRect(rr, _fill(color));

  Rect range(double a1, double b1, double a2, double b2) {
    final x1 = r.p(a1, b1, 0).dx;
    final x2 = r.p(a2, b2, 0).dx;
    return Rect.fromLTRB(min(x1, x2), rect.top, max(x1, x2), rect.bottom);
  }

  final faces = _Faces(rr);
  if (r.s.abs() > 0.02) {
    // Sichtbar ist die rechte Seite, wenn sie zum Betrachter zeigt.
    final sb = r.s > 0 ? 1.0 : -1.0;
    final side = range(a - d / 2, b + sb * w / 2, a + d / 2, b + sb * w / 2);
    cv.save();
    cv.clipRRect(rr);
    cv.drawRect(side, _fill(sideColor));
    cv.restore();
    faces.side = side;
  }
  if (r.c.abs() > 0.02) {
    final fa = r.c > 0 ? 1.0 : -1.0;
    final face = range(a + fa * d / 2, b - w / 2, a + fa * d / 2, b + w / 2);
    if (fa > 0) {
      faces.front = face;
    } else {
      faces.back = face;
    }
  }
  // Kante zwischen Vorder- und Seitenfläche.
  final side = faces.side;
  final face = faces.front ?? faces.back;
  if (side != null && face != null) {
    final x = (side.left - face.right).abs() < (side.right - face.left).abs()
        ? side.left
        : side.right;
    final inset = min(radius, rect.height / 2) * 0.6;
    cv.drawLine(Offset(x, rect.top + inset), Offset(x, rect.bottom - inset),
        _stroke(const Color(0x4022313F), 1.4));
  }
  cv.drawRRect(rr, _outline);
  return faces;
}

/// Zeichnet den Roboter, die Füße bei [feet].
///
/// [scale] rechnet Roboter-Einheiten in Pixel um. Gibt die Bildschirm-
/// position der Saugdüse zurück (dorthin fliegt der Müll).
Offset paintBot(Canvas canvas, BotVisual v, Offset feet, double scale) {
  // se (0) schaut schräg nach rechts vorn, jede Vierteldrehung sind 90°.
  final r = _Rig(pi / 4 - pi / 2 * v.angle);

  // Saugrohr und Griff: in Ruhe vor dem Bauch, beim Saugen am Boden
  // vor dem Roboter.
  var tip3 = _restTip;
  var grip3 = _restGrip;
  var reachLean = 0.0;
  final target = v.reachTarget;
  if (v.reach > 0 && target != null) {
    final k = v.reach;
    // Bildschirmpunkt auf dem Boden zurück in Roboter-Koordinaten
    // (a = nach vorn, b = nach rechts).
    final d = target.dy / _Rig.tilt;
    var a = target.dx * r.s + d * r.c;
    var b = -target.dx * r.c + d * r.s;
    // Das Rohr bleibt vor dem Roboter: Liegt der Müll hinten, saugt er
    // ihn von der vorderen Ecke auf dieser Seite an.
    a = max(a, 20);
    b = b.clamp(-34.0, 34.0);
    final len = sqrt(a * a + b * b);
    if (len > 50) {
      a *= 50 / len;
      b *= 50 / len;
    }
    tip3 = _mix(_restTip, (a, b, 2.0), k);
    grip3 = _mix(_restGrip, (a * 0.55, b * 0.55, 30.0), k);
    // Zur Düse hin neigen (wie sie auf dem Bildschirm liegt).
    final x = a * r.s - b * r.c;
    reachLean = 0.14 * k * (x / 40).clamp(-1.0, 1.0);
  }
  if (v.wave > 0) {
    // Das Rohr seitlich neben den Kopf heben und hin und her schwenken.
    final sway = sin(v.wavePhase);
    final waveGrip = (14.0, 22.0 + 4 * sway, 64.0);
    final waveTip = (8.0, 44.0 + 10 * sway, 106.0 - 6 * sway.abs());
    grip3 = _mix(grip3, waveGrip, v.wave);
    tip3 = _mix(tip3, waveTip, v.wave);
  }
  final lean = v.lean * r.s + reachLean;

  Offset toScreen(Offset local) {
    final p = Offset((local.dx + v.vibrate) * v.squashX, local.dy * v.squashY);
    final q = Offset(
      p.dx * cos(lean) - p.dy * sin(lean),
      p.dx * sin(lean) + p.dy * cos(lean),
    );
    return feet + q * scale;
  }

  canvas.save();
  canvas.translate(feet.dx, feet.dy);
  canvas.scale(scale);
  canvas.rotate(lean);
  canvas.scale(v.squashX, v.squashY);
  canvas.translate(v.vibrate, 0);

  final tip = r.p(tip3.$1, tip3.$2, tip3.$3);

  // Teile mit ihrer Tiefe sammeln und von hinten nach vorn zeichnen.
  final rohrDepth = r.depth(grip3.$1, grip3.$2);
  final parts = <(double, void Function())>[
    (r.depth(-22, 0), () => _tankPart(canvas, r, v)),
    // Die Arme kommen seitlich aus dem Körper und greifen das Rohr vor
    // dem Bauch. Jedes Armstück hat seine eigene Tiefe.
    for (final side in const [-1.0, 1.0])
      ..._armParts(canvas, r, side, grip3, rohrDepth,
          // Beim Winken hält nur die rechte Hand das Rohr, der linke Arm
          // hängt herunter.
          hang: side < 0 ? v.wave : 0),
    (
      rohrDepth,
      () => _nozzlePart(canvas, r, grip3, tip, leftHolds: v.wave < 0.5),
    ),
    ..._hoseParts(canvas, r, grip3),
  ];
  final behind = parts.where((p) => p.$1 < 0).toList()
    ..sort((x, y) => x.$1.compareTo(y.$1));
  final inFront = parts.where((p) => p.$1 >= 0).toList()
    ..sort((x, y) => x.$1.compareTo(y.$1));

  for (final part in behind) {
    part.$2();
  }
  _legs(canvas, r, v);
  _bodyPart(canvas, r, v);
  _headPart(canvas, r, v);
  for (final part in inFront) {
    part.$2();
  }

  canvas.restore();
  return toScreen(tip);
}

typedef _P3 = (double, double, double);

/// Schulter: seitlich am Körper (der ist 42 breit).
const _shoulder = (2.0, 21.0, 56.0);
const _restGrip = (20.0, 0.0, 36.0);
const _restTip = (36.0, 0.0, 12.0);

_P3 _add(_P3 p, _P3 q) => (p.$1 + q.$1, p.$2 + q.$2, p.$3 + q.$3);
_P3 _sub(_P3 p, _P3 q) => (p.$1 - q.$1, p.$2 - q.$2, p.$3 - q.$3);
_P3 _mul(_P3 p, double k) => (p.$1 * k, p.$2 * k, p.$3 * k);
_P3 _mix(_P3 p, _P3 q, double t) => _add(p, _mul(_sub(q, p), t));

void _bodyPart(Canvas c, _Rig r, BotVisual v) {
  final f = _box(c, r,
      w: 42,
      d: 30,
      top: 65,
      bottom: 27,
      radius: 11,
      color: _body,
      sideColor: _bodyDark);
  final front = f.front;
  if (front != null && front.width > 8) {
    final panel = RRect.fromRectAndRadius(
      Rect.fromLTRB(front.center.dx - front.width * 0.3, front.top + 9,
          front.center.dx + front.width * 0.3, front.bottom - 10),
      const Radius.circular(6),
    );
    _shapeRRect(c, panel, _bodyLight);
    final lamp = v.mood == BotMood.happy
        ? const Color(0xFFFFEB3B)
        : const Color(0xFFFFF59D);
    final lampRect = Rect.fromCenter(
        center: panel.center, width: 7.2 * r.c.abs(), height: 7.2);
    c.drawOval(lampRect, _fill(lamp));
    c.drawOval(lampRect, _outline);
  }
}

void _headPart(Canvas c, _Rig r, BotVisual v) {
  c.save();
  c.translate(0, -63);
  c.rotate(v.headTilt);
  c.translate(0, 63);

  // Antenne (Stiel hinter dem Kopf).
  final base = r.p(0, 0, 103);
  final top = base + Offset(v.antenna * 6, -13);
  c.drawPath(
    Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(base.dx, base.dy - 7, top.dx, top.dy),
    _stroke(_ink, 2.6),
  );
  _shapeCircle(c, top, 4.3, _antennaBall);
  c.drawCircle(
      top + const Offset(-1.3, -1.4), 1.3, _fill(const Color(0xAAFFFFFF)));

  final f = _box(c, r,
      w: 48,
      d: 44,
      top: 104,
      bottom: 62,
      radius: 15,
      color: _head,
      sideColor: const Color(0xFFE2E8EF));
  final dy = f.outline.top + 104;

  // Schraube am Ohr.
  final side = f.side;
  if (side != null && side.width > 2) {
    final ear = Rect.fromCenter(
        center: Offset(side.center.dx, -83 + dy),
        width: max(2.5, 10 * r.s.abs()),
        height: 10);
    c.drawOval(ear, _fill(_metal));
    c.drawOval(ear, _outline);
  }

  if (f.front != null && r.c > 0.08) {
    _face(c, r, v, dy, f.outline);
  }
  final back = f.back;
  if (back != null && back.width > 6) {
    final vent = _stroke(_metal, 2.4);
    for (final y in const [-90.0, -84.0, -78.0]) {
      c.drawLine(Offset(back.center.dx - back.width * 0.32, y + dy),
          Offset(back.center.dx + back.width * 0.32, y + dy), vent);
    }
  }
  c.restore();
}

/// Bildschirm-Gesicht auf der Vorderseite des Kopfes.
void _face(Canvas c, _Rig r, BotVisual v, double dy, RRect head) {
  const front = 22.0;
  final x1 = r.p(front, -17, 0).dx;
  final x2 = r.p(front, 17, 0).dx;
  c.save();
  c.clipRRect(head);
  c.drawRRect(
    RRect.fromLTRBR(min(x1, x2), -96 + dy, max(x1, x2), -70 + dy,
        Radius.circular(min(10, (x1 - x2).abs() / 2))),
    _fill(_visor),
  );

  final squeeze = 0.3 + 0.7 * r.c.abs();
  final eyePaint = _fill(_eye);
  final eyeLine = _stroke(_eye, 2.6);
  for (final eb in const [-7.0, 7.0]) {
    final center = Offset(r.p(front, eb, 0).dx, -83 + dy);
    switch (v.mood) {
      case BotMood.happy:
        c.drawArc(
            Rect.fromCenter(center: center, width: 9 * squeeze, height: 8),
            pi,
            pi,
            false,
            eyeLine);
      case BotMood.oops:
        final w = 3.5 * squeeze;
        c.drawLine(center + Offset(-w, -3.5), center + Offset(w, 3.5), eyeLine);
        c.drawLine(center + Offset(w, -3.5), center + Offset(-w, 3.5), eyeLine);
      case BotMood.normal:
        final h = max(1.2, 10 * (1 - v.blink));
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: center, width: 6.5 * squeeze, height: h),
            const Radius.circular(3.2),
          ),
          eyePaint,
        );
        c.drawCircle(center + Offset(1.2 * squeeze, -2.2), min(1.3, h / 4),
            _fill(const Color(0xFFE0FAFF)));
    }
  }
  if (v.mood == BotMood.happy) {
    c.drawArc(
        Rect.fromCenter(
            center: Offset(r.p(front, 0, 0).dx, -77 + dy),
            width: 9 * squeeze,
            height: 5),
        0,
        pi,
        false,
        eyeLine);
  }
  // Wange.
  c.drawOval(
    Rect.fromCenter(
        center: Offset(r.p(front, 12, 0).dx, -73.5 + dy),
        width: 5.2 * squeeze,
        height: 5.2),
    _fill(const Color(0x66FF8A80)),
  );
  c.restore();
}

/// Staubsauger auf dem Rücken, mit Füllstandsanzeige hinten.
void _tankPart(Canvas c, _Rig r, BotVisual v) {
  _box(c, r,
      a: -22,
      w: 12,
      d: 8,
      top: 82,
      bottom: 74,
      radius: 2.5,
      color: _metal,
      sideColor: const Color(0xFF90A4AE));
  final f = _box(c, r,
      a: -22,
      w: 28,
      d: 14,
      top: 76,
      bottom: 30,
      radius: 8,
      color: _tank,
      sideColor: const Color(0xFFE0701F));
  final side = f.side;
  if (side != null && side.width > 4) {
    c.drawRRect(
      RRect.fromLTRBR(
          side.center.dx - side.width * 0.15,
          side.top + 8,
          side.center.dx + side.width * 0.15,
          side.bottom - 8,
          const Radius.circular(2)),
      _fill(_tankLight),
    );
  }
  final back = f.back;
  if (back != null && back.width > 6) {
    final window = RRect.fromLTRBR(
        back.center.dx - back.width * 0.27,
        back.top + 9,
        back.center.dx + back.width * 0.27,
        back.bottom - 8,
        const Radius.circular(4));
    c.drawRRect(window, _fill(const Color(0xFF3B4A57)));
    final fill = v.gauge.clamp(0.0, 1.0) * window.height;
    if (fill > 0) {
      c.save();
      c.clipRRect(window);
      c.drawRect(
          Rect.fromLTRB(
              window.left, window.bottom - fill, window.right, window.bottom),
          _fill(_dust));
      final bubble = _fill(const Color(0xFFBCAAA4));
      c.drawCircle(
          Offset(window.center.dx - window.width * 0.2,
              window.bottom - fill * 0.4),
          1.6,
          bubble);
      c.drawCircle(
          Offset(window.center.dx + window.width * 0.2,
              window.bottom - fill * 0.7),
          1.2,
          bubble);
      c.restore();
    }
    c.drawRRect(window, _outline);
  }
}

/// Ein Arm ([side] −1 = links, 1 = rechts): Schultergelenk, Oberarm
/// (seitlich nach außen) und Unterarm (nach vorn zum Griff), jeweils mit
/// eigener Tiefe.
List<(double, void Function())> _armParts(
    Canvas c, _Rig r, double side, _P3 grip3, double gripDepth,
    {double hang = 0}) {
  final shoulder3 = (_shoulder.$1, side * _shoulder.$2, _shoulder.$3);
  final gripHand = (grip3.$1, grip3.$2 + side * 4, grip3.$3);
  final gripElbow = (
    8 + (gripHand.$1 - _restGrip.$1) * 0.3,
    side * 32 + (gripHand.$2 - side * 4) * 0.3,
    min(44.0, gripHand.$3 + 8),
  );
  // Locker herabhängender Arm seitlich am Körper.
  final hangElbow = (1.0, side * 27, 42.0);
  final hangHand = (3.0, side * 28, 28.0);
  final hand3 = _mix(gripHand, hangHand, hang);
  final elbow3 = _mix(gripElbow, hangElbow, hang);
  final shoulder = r.p(shoulder3.$1, shoulder3.$2, shoulder3.$3);
  final elbow = r.p(elbow3.$1, elbow3.$2, elbow3.$3);
  final hand = r.p(hand3.$1, hand3.$2, hand3.$3);
  double depth(_P3 p) => r.depth(p.$1, p.$2);
  Color shade(double d) => d < 0 ? _bodyDark : _body;

  final upper = (depth(shoulder3) + depth(elbow3)) / 2;
  // Der Unterarm liegt nie über den Händen am Griff.
  final lower = hang >= 0.5
      ? (depth(elbow3) + depth(hand3)) / 2
      : min((depth(elbow3) + depth(hand3)) / 2, gripDepth - 0.01);
  return [
    (
      depth(shoulder3) + 0.5,
      () => _shapeCircle(c, shoulder, 5.5, _metal),
    ),
    (
      upper,
      () {
        _tube(
            c,
            Path()
              ..moveTo(shoulder.dx, shoulder.dy)
              ..lineTo(elbow.dx, elbow.dy),
            6.5,
            shade(upper));
        _shapeCircle(c, elbow, 4.6, shade(upper));
      },
    ),
    (
      lower,
      () => _tube(
          c,
          Path()
            ..moveTo(elbow.dx, elbow.dy)
            ..lineTo(hand.dx, hand.dy),
          6,
          shade(lower)),
    ),
    // Eine Hand, die nicht am Griff ist, gehört zum Arm.
    if (hang >= 0.5) (lower + 0.01, () => _shapeCircle(c, hand, 5.2, _head)),
  ];
}

/// Saugrohr mit den beiden Händen am Griff.
void _nozzlePart(Canvas c, _Rig r, _P3 grip3, Offset tip,
    {bool leftHolds = true}) {
  final grip = r.p(grip3.$1, grip3.$2, grip3.$3);
  _nozzle(c, grip, tip);
  final hands = [
    for (final side in leftHolds ? const [-1.0, 1.0] : const [1.0])
      (
        r.depth(grip3.$1, grip3.$2 + side * 4),
        r.p(grip3.$1, grip3.$2 + side * 4, grip3.$3),
      ),
  ]..sort((x, y) => x.$1.compareTo(y.$1));
  for (final (_, hand) in hands) {
    _shapeCircle(c, hand, 5.2, _head);
  }
}

/// Der Schlauch vom Behälter zur Hand, in Stücke mit eigener Tiefe
/// geteilt (er läuft hinter den Beinen durch nach vorn).
List<(double, void Function())> _hoseParts(Canvas c, _Rig r, _P3 hand) {
  const p0 = (-24.0, -12.0, 40.0);
  const p1 = (-30.0, -28.0, 6.0);
  final p2 = (hand.$1 - 12, hand.$2 - 15, 4.0);
  final p3 = hand;
  const n = 18;
  final pts = <(double, double, double)>[];
  for (var i = 0; i <= n; i++) {
    final t = i / n;
    final u = 1 - t;
    double mix(double a, double b, double c2, double d) =>
        u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c2 + t * t * t * d;
    pts.add((
      mix(p0.$1, p1.$1, p2.$1, p3.$1),
      mix(p0.$2, p1.$2, p2.$2, p3.$2),
      mix(p0.$3, p1.$3, p2.$3, p3.$3),
    ));
  }
  const pieces = 3;
  return [
    for (var k = 0; k < pieces; k++)
      () {
        final seg = pts.sublist(k * n ~/ pieces, (k + 1) * n ~/ pieces + 1);
        final depth =
            seg.fold(0.0, (sum, q) => sum + r.depth(q.$1, q.$2)) / seg.length;
        void draw() {
          final path = Path();
          for (var i = 0; i < seg.length; i++) {
            final q = r.p(seg[i].$1, seg[i].$2, seg[i].$3);
            i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
          }
          _hosePath(c, path);
        }

        return (depth, draw);
      }(),
  ];
}

void _hosePath(Canvas c, Path hose) {
  _tube(c, hose, 6, _hose);
  // Rillen des Schlauchs.
  final rib = _stroke(_hoseRib, 1.6);
  for (final metric in hose.computeMetrics()) {
    for (var d = 2.0; d < metric.length - 1; d += 4.5) {
      final t = metric.getTangentForOffset(d);
      if (t == null) continue;
      final n = Offset(-t.vector.dy, t.vector.dx) * 2.8;
      c.drawLine(t.position - n, t.position + n, rib);
    }
  }
}

void _nozzle(Canvas c, Offset hand, Offset tip) {
  _tube(
    c,
    Path()
      ..moveTo(hand.dx, hand.dy)
      ..lineTo(tip.dx, tip.dy),
    4.5,
    _metal,
  );
  final d = tip - hand;
  final len = d.distance;
  if (len == 0) return;
  final u = d / len;
  final n = Offset(-u.dy, u.dx);
  final mouth = Path()
    ..moveTo(tip.dx - n.dx * 4 - u.dx * 2, tip.dy - n.dy * 4 - u.dy * 2)
    ..lineTo(tip.dx + n.dx * 4 - u.dx * 2, tip.dy + n.dy * 4 - u.dy * 2)
    ..lineTo(tip.dx + n.dx * 8 + u.dx * 4, tip.dy + n.dy * 8 + u.dy * 4)
    ..lineTo(tip.dx - n.dx * 8 + u.dx * 4, tip.dy - n.dy * 8 + u.dy * 4)
    ..close();
  c.drawPath(mouth, _fill(const Color(0xFF78909C)));
  c.drawPath(mouth, _outline);
}

/// Beine mit Rollschuhen, das hintere zuerst.
void _legs(Canvas c, _Rig r, BotVisual v) {
  final legs = [
    for (final i in const [0, 1])
      () {
        final phase = v.stride + i * pi;
        final b = i == 0 ? 9.0 : -9.0;
        final a = sin(phase) * 5 * v.strideAmp;
        final lift = max(0.0, cos(phase)) * 3.5 * v.strideAmp;
        return (r.depth(a, b), a, b, lift);
      }(),
  ]..sort((x, y) => x.$1.compareTo(y.$1));
  for (final (_, a, b, lift) in legs) {
    _box(c, r,
        a: a,
        b: b,
        w: 8,
        d: 8,
        top: 32,
        bottom: 12 + lift,
        radius: 3,
        color: _leg,
        sideColor: const Color(0xFF4A626E));
    _skate(c, r, a + 1, b, lift, v.wheel);
  }
}

/// Rollschuh: Stiefel mit drei Rollen in Fahrtrichtung.
void _skate(Canvas c, _Rig r, double a, double b, double lift, double wheel) {
  final f = _box(c, r,
      a: a,
      b: b,
      w: 10,
      d: 20,
      top: 16 + lift,
      bottom: 6 + lift,
      radius: 4.5,
      color: _boot,
      sideColor: const Color(0xFFE1E7EE));
  final side = f.side;
  if (side != null && side.width > 4) {
    final y = side.center.dy;
    c.drawLine(Offset(side.left + side.width * 0.2, y),
        Offset(side.right - side.width * 0.2, y), _stroke(_bootStripe, 2.4));
  }
  final wheels = [
    for (final wa in const [-7.0, 0.0, 7.0])
      (r.depth(a + wa, b), r.p(a + wa, b, 3 + lift)),
  ]..sort((x, y) => x.$1.compareTo(y.$1));
  final w = max(2.4, 6.4 * r.s.abs());
  for (final (_, center) in wheels) {
    final rect = Rect.fromCenter(center: center, width: w, height: 6.4);
    c.drawOval(rect, _fill(_wheelColor));
    c.drawOval(rect, _outline);
    if (r.s.abs() > 0.4) {
      final spoke = Offset(cos(wheel) * r.s.abs(), sin(wheel)) * 2.2;
      c.drawLine(center - spoke, center + spoke, _stroke(_ink, 1.2));
    }
  }
}
