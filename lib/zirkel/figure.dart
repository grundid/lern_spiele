import 'dart:math';

import 'package:flutter/material.dart';

import 'exercises.dart';

/// Haltung der Figur. Einheit ist ungefähr die Körpergröße, der Boden liegt
/// bei y = 0, oben ist positiv. Von der Seite schaut die Figur nach rechts;
/// `a` ist die nahe, `b` die ferne Seite (von vorn: links und rechts).
/// Ellbogen und Knie ergeben sich aus der Länge der Arme und Beine.
class Pose {
  const Pose({
    required this.hip,
    required this.neck,
    required this.head,
    required this.handA,
    required this.handB,
    required this.footA,
    required this.footB,
  });

  final Offset hip, neck, head, handA, handB, footA, footB;

  static Pose lerp(Pose a, Pose b, double t) {
    Offset mix(Offset x, Offset y) => Offset.lerp(x, y, t)!;
    return Pose(
      hip: mix(a.hip, b.hip),
      neck: mix(a.neck, b.neck),
      head: mix(a.head, b.head),
      handA: mix(a.handA, b.handA),
      handB: mix(a.handB, b.handB),
      footA: mix(a.footA, b.footA),
      footB: mix(a.footB, b.footB),
    );
  }

  /// Dieselbe Haltung mit vertauschten Seiten.
  Pose get swapped => Pose(
        hip: hip,
        neck: neck,
        head: head,
        handA: handB,
        handB: handA,
        footA: footB,
        footB: footA,
      );

  /// Von vorn gespiegelt.
  Pose get mirrored {
    Offset m(Offset o) => Offset(-o.dx, o.dy);
    return Pose(
      hip: m(hip),
      neck: m(neck),
      head: m(head),
      handA: m(handB),
      handB: m(handA),
      footA: m(footB),
      footB: m(footA),
    );
  }
}

/// Der Bewegungsablauf einer Übung.
class _Move {
  const _Move(
    this.period,
    this.keys, {
    this.front = false,
    this.twist = false,
    this.width = 0.9,
    this.height = 1.2,
    this.mat = false,
    this.still = 0,
  });

  /// Dauer eines Durchlaufs in Millisekunden.
  final int period;

  /// Zeitpunkte (0 bis 1) und Haltungen; danach geht es zur ersten zurück.
  final List<(double, Pose)> keys;
  final bool front;

  /// Von vorn mit gestreckten Armen, die sich beim Beugen mitdrehen; die
  /// Hände der Haltung zählen dann nicht.
  final bool twist;

  /// Platz, den die Bewegung braucht.
  final double width, height;
  final bool mat;

  /// Zeitpunkt für das stehende Bild.
  final double still;

  Pose at(double t) {
    for (var i = 0; i < keys.length; i++) {
      final (start, pose) = keys[i];
      final (end, next) = i + 1 < keys.length ? keys[i + 1] : (1.0, keys[0].$2);
      if (t <= end) {
        return Pose.lerp(
            pose,
            next,
            Curves.easeInOut
                .transform(((t - start) / (end - start)).clamp(0, 1)));
      }
    }
    return keys[0].$2;
  }
}

_Move _moveOf(Exercise e) => switch (e) {
      Exercise.jack => _jack,
      Exercise.squat => _squat,
      Exercise.pushup => _pushup,
      Exercise.knees => _knees,
      Exercise.windmill => _windmill,
      Exercise.lunge => _lunge,
      Exercise.bug => _bug,
      Exercise.bridge => _bridge,
      Exercise.frog => _frog,
      Exercise.flamingo => _flamingo,
    };

const _jackMid = Pose(
  hip: Offset(0, .54),
  neck: Offset(0, .85),
  head: Offset(0, .98),
  handA: Offset(-.38, .84),
  handB: Offset(.38, .84),
  footA: Offset(-.15, .10),
  footB: Offset(.15, .10),
);
const _jack = _Move(1400, front: true, width: .95, height: 1.25, still: .5, [
  (
    0,
    Pose(
      hip: Offset(0, .49),
      neck: Offset(0, .80),
      head: Offset(0, .93),
      handA: Offset(-.16, .51),
      handB: Offset(.16, .51),
      footA: Offset(-.06, .03),
      footB: Offset(.06, .03),
    )
  ),
  (.25, _jackMid),
  (
    .5,
    Pose(
      hip: Offset(0, .45),
      neck: Offset(0, .76),
      head: Offset(0, .89),
      handA: Offset(-.13, 1.08),
      handB: Offset(.13, 1.08),
      footA: Offset(-.25, .03),
      footB: Offset(.25, .03),
    )
  ),
  (.75, _jackMid),
]);

const _stand = Pose(
  hip: Offset(0, .49),
  neck: Offset(0, .80),
  head: Offset(.01, .93),
  handA: Offset(.03, .52),
  handB: Offset(.06, .52),
  footA: Offset(-.01, .03),
  footB: Offset(.03, .03),
);
const _squatLow = Pose(
  hip: Offset(-.19, .25),
  neck: Offset(-.03, .515),
  head: Offset(.04, .63),
  handA: Offset(.26, .52),
  handB: Offset(.28, .54),
  footA: Offset(-.01, .03),
  footB: Offset(.03, .03),
);
const _squat = _Move(
    2800,
    still: .5,
    [(0, _stand), (.12, _stand), (.45, _squatLow), (.6, _squatLow)]);

const _pushup = _Move(2600, width: 1.3, height: .72, mat: true, [
  (
    0,
    Pose(
      hip: Offset(.037, .229),
      neck: Offset(.33, .33),
      head: Offset(.45, .37),
      handA: Offset(.33, .03),
      handB: Offset(.37, .03),
      footA: Offset(-.40, .08),
      footB: Offset(-.40, .08),
    )
  ),
  (
    .45,
    Pose(
      hip: Offset(.061, .11),
      neck: Offset(.371, .13),
      head: Offset(.50, .15),
      handA: Offset(.33, .03),
      handB: Offset(.37, .03),
      footA: Offset(-.40, .08),
      footB: Offset(-.40, .08),
    )
  ),
]);

const _kneeUp = Pose(
  hip: Offset(0, .50),
  neck: Offset(.02, .81),
  head: Offset(.04, .94),
  handA: Offset(-.10, .60),
  handB: Offset(.20, .70),
  footA: Offset(.17, .25),
  footB: Offset(0, .03),
);
const _kneeMid = Pose(
  hip: Offset(0, .52),
  neck: Offset(.02, .83),
  head: Offset(.04, .96),
  handA: Offset(.09, .60),
  handB: Offset(.09, .60),
  footA: Offset(.02, .10),
  footB: Offset(.02, .10),
);
final _knees = _Move(800, [
  (0, _kneeUp),
  (.25, _kneeMid),
  (.5, _kneeUp.swapped),
  (.75, _kneeMid),
]);

const _windmillUp = Pose(
  hip: Offset(0, .45),
  neck: Offset(0, .76),
  head: Offset(0, .89),
  handA: Offset(-.385, .755),
  handB: Offset(.385, .755),
  footA: Offset(-.24, .03),
  footB: Offset(.24, .03),
);
// Links im Bild ist die rechte Hand; sie geht zum linken Fuß.
const _windmillDown = Pose(
  hip: Offset(-.03, .45),
  neck: Offset(.17, .42),
  head: Offset(.295, .38),
  handA: Offset(.25, .06),
  handB: Offset(.15, .75),
  footA: Offset(-.24, .03),
  footB: Offset(.24, .03),
);
final _windmill = _Move(4800, front: true, twist: true, width: 1, still: .25, [
  (0, _windmillUp),
  (.2, _windmillDown),
  (.3, _windmillDown),
  (.5, _windmillUp),
  (.7, _windmillDown.mirrored),
  (.8, _windmillDown.mirrored),
]);

const _lungeStand = Pose(
  hip: Offset(0, .49),
  neck: Offset(0, .80),
  head: Offset(.01, .93),
  handA: Offset(.06, .54),
  handB: Offset(.09, .54),
  footA: Offset(-.01, .03),
  footB: Offset(.02, .03),
);
const _lungeLow = Pose(
  hip: Offset(0, .27),
  neck: Offset(0, .58),
  head: Offset(.01, .71),
  handA: Offset(.06, .32),
  handB: Offset(.09, .32),
  footA: Offset(.25, .03),
  footB: Offset(-.30, .08),
);
final _lunge = _Move(4800, width: 1, still: .25, [
  (0, _lungeStand),
  (.2, _lungeLow),
  (.3, _lungeLow),
  (.5, _lungeStand),
  (.7, _lungeLow.swapped),
  (.8, _lungeLow.swapped),
]);

const _bugMid = Pose(
  hip: Offset(.05, .08),
  neck: Offset(-.26, .08),
  head: Offset(-.39, .10),
  handA: Offset(-.25, .38),
  handB: Offset(-.22, .38),
  footA: Offset(.29, .32),
  footB: Offset(.31, .33),
);
const _bugOut = Pose(
  hip: Offset(.05, .08),
  neck: Offset(-.26, .08),
  head: Offset(-.39, .10),
  handA: Offset(-.52, .27),
  handB: Offset(-.22, .38),
  footA: Offset(.29, .32),
  footB: Offset(.50, .13),
);
final _bug = _Move(4800, width: 1.25, height: .72, mat: true, still: .25, [
  (0, _bugMid),
  (.2, _bugOut),
  (.3, _bugOut),
  (.5, _bugMid),
  (.7, _bugOut.swapped),
  (.8, _bugOut.swapped),
]);

const _bridgeUp = Pose(
  hip: Offset(-.043, .27),
  neck: Offset(-.28, .08),
  head: Offset(-.41, .09),
  handA: Offset(0, .04),
  handB: Offset(.02, .04),
  footA: Offset(.24, .03),
  footB: Offset(.27, .03),
);
const _bridge = _Move(2800, width: 1.15, height: .72, mat: true, still: .5, [
  (
    0,
    Pose(
      hip: Offset(.03, .08),
      neck: Offset(-.28, .08),
      head: Offset(-.41, .09),
      handA: Offset(0, .04),
      handB: Offset(.02, .04),
      footA: Offset(.24, .03),
      footB: Offset(.27, .03),
    )
  ),
  (.4, _bridgeUp),
  (.65, _bridgeUp),
]);

const _frogLow = Pose(
  hip: Offset(-.14, .15),
  neck: Offset(.07, .37),
  head: Offset(.16, .46),
  handA: Offset(.14, .09),
  handB: Offset(.17, .09),
  footA: Offset(-.01, .03),
  footB: Offset(.03, .03),
);
const _frog = _Move(2200, height: 1.32, still: .5, [
  (0, _frogLow),
  (.3, _frogLow),
  (
    .55,
    Pose(
      hip: Offset(0, .64),
      neck: Offset(.02, .95),
      head: Offset(.03, 1.08),
      handA: Offset(.10, 1.23),
      handB: Offset(.13, 1.23),
      footA: Offset(-.05, .20),
      footB: Offset(-.01, .20),
    )
  ),
  (.8, _frogLow),
]);

const _flamingoA = Pose(
  hip: Offset(-.02, .49),
  neck: Offset(-.01, .80),
  head: Offset(0, .93),
  handA: Offset(-.38, .84),
  handB: Offset(.37, .78),
  footA: Offset(-.05, .03),
  footB: Offset(-.01, .27),
);
const _flamingoB = Pose(
  hip: Offset(-.02, .49),
  neck: Offset(-.03, .80),
  head: Offset(-.03, .93),
  handA: Offset(-.39, .76),
  handB: Offset(.35, .87),
  footA: Offset(-.05, .03),
  footB: Offset(-.01, .28),
);
final _flamingo = _Move(7200, front: true, [
  (0, _flamingoA),
  (.15, _flamingoB),
  (.3, _flamingoA),
  (.42, _flamingoB),
  (.5, _flamingoA.mirrored),
  (.65, _flamingoB.mirrored),
  (.8, _flamingoA.mirrored),
  (.92, _flamingoB.mirrored),
]);

/// Ein Kind macht die Übung vor. Mit [animate] false steht es still.
class ExerciseFigure extends StatefulWidget {
  const ExerciseFigure(this.exercise, {super.key, this.animate = true});

  final Exercise exercise;
  final bool animate;

  @override
  State<ExerciseFigure> createState() => _ExerciseFigureState();
}

class _ExerciseFigureState extends State<ExerciseFigure>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(ExerciseFigure old) {
    super.didUpdateWidget(old);
    if (old.exercise != widget.exercise || old.animate != widget.animate) {
      _run();
    }
  }

  void _run() {
    final move = _moveOf(widget.exercise);
    _time.duration = Duration(milliseconds: move.period);
    if (widget.animate) {
      _time.repeat();
    } else {
      _time.value = move.still;
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Semantics(
          image: true,
          label: widget.exercise.label,
          child: CustomPaint(
            size: Size.infinite,
            painter: FigurePainter(widget.exercise, _time),
          ),
        ),
      );
}

class FigurePainter extends CustomPainter {
  FigurePainter(this.exercise, this.time) : super(repaint: time);

  final Exercise exercise;
  final Animation<double> time;

  static const _leg = .23, _arm = .15;

  static const _skin = Color(0xFFFFD9B3), _skinFar = Color(0xFFE0B48A);
  static const _shirt = Color(0xFF29B6F6), _shirtFar = Color(0xFF1C8CC4);
  static const _trousers = Color(0xFF3949AB), _trousersFar = Color(0xFF283580);
  static const _shoe = Color(0xFFFF7043), _shoeFar = Color(0xFFC8502B);
  static const _dark = Color(0xFF4E342E);

  @override
  void paint(Canvas canvas, Size size) {
    final move = _moveOf(exercise);
    final pose = move.at(time.value);
    final scale = min(size.width / move.width, size.height / move.height);
    canvas.save();
    // Boden etwas über dem unteren Rand der Bewegungsfläche.
    canvas.translate(
        size.width / 2, size.height / 2 + (move.height / 2 - .06) * scale);
    canvas.scale(scale);
    _ground(canvas, move, pose);
    move.front ? _front(canvas, pose, move.twist) : _side(canvas, pose);
    canvas.restore();
  }

  /// y zeigt auf der Leinwand nach unten.
  static Offset _c(Offset o) => Offset(o.dx, -o.dy);

  static void _line(Canvas canvas, Offset a, Offset b, Color color, double w) =>
      canvas.drawLine(
        _c(a),
        _c(b),
        Paint()
          ..color = color
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );

  void _ground(Canvas canvas, _Move move, Pose p) {
    if (move.mat) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: const Offset(0, .02),
              width: move.width * .94,
              height: .04),
          const Radius.circular(.02),
        ),
        Paint()..color = const Color(0xFF26A69A),
      );
      return;
    }
    final lift = min(p.footA.dy, p.footB.dy) - .03;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset((p.footA.dx + p.footB.dx) / 2, .015),
        width: (p.footA.dx - p.footB.dx).abs() + .3 - lift * .6,
        height: .05,
      ),
      Paint()..color = const Color(0x33000000),
    );
  }

  /// Knie oder Ellbogen zwischen [from] und [to]; [side] wählt eine der
  /// beiden Möglichkeiten. Liefert auch das erreichbare Ende.
  static (Offset, Offset) _bend(
      Offset from, Offset to, double length, double side) {
    var d = to - from;
    final reach = 2 * length * .999;
    if (d.distance > reach) d = d * (reach / d.distance);
    final middle = from + d / 2;
    final out = sqrt(max(0, length * length - d.distanceSquared / 4));
    final normal = Offset(-d.dy, d.dx) / max(d.distance, 1e-6);
    return (middle + normal * (out * side), from + d);
  }

  void _drawArm(Canvas canvas, Offset shoulder, Offset hand, double side,
      {bool far = false}) {
    final (elbow, end) = _bend(shoulder, hand, _arm, side);
    final skin = far ? _skinFar : _skin;
    _line(canvas, shoulder, elbow, skin, .058);
    _line(canvas, elbow, end, skin, .052);
    _line(canvas, shoulder, Offset.lerp(shoulder, elbow, .55)!,
        far ? _shirtFar : _shirt, .075);
    canvas.drawCircle(_c(end), .034, Paint()..color = skin);
  }

  void _drawLeg(Canvas canvas, Offset hip, Offset foot, double side,
      {bool far = false, double? toeX}) {
    final (knee, end) = _bend(hip, foot, _leg, side);
    final color = far ? _trousersFar : _trousers;
    _line(canvas, hip, knee, color, .095);
    _line(canvas, knee, end, color, .078);
    final shin = (end - knee) / _leg;
    // Der Fuß steht quer zum Unterschenkel, auf dem Boden aber flach.
    final toe = toeX != null
        ? Offset(toeX, 0)
        : end.dy < .05 && shin.dy < -.3
            ? const Offset(.065, 0)
            : Offset(-shin.dy, shin.dx) * .055;
    _line(canvas, end, end + toe, far ? _shoeFar : _shoe, .062);
  }

  void _side(Canvas canvas, Pose p) {
    // Knie beugen nach vorn, Ellbogen nach hinten.
    _drawArm(canvas, p.neck, p.handB, -1, far: true);
    _drawLeg(canvas, p.hip, p.footB, 1, far: true);
    _drawLeg(canvas, p.hip, p.footA, 1);
    final up = (p.neck - p.hip) / (p.neck - p.hip).distance;
    _line(canvas, p.hip + up * .03, p.neck - up * .03, _shirt, .15);
    _line(canvas, p.hip, p.hip + up * .015, _trousers, .13);

    final headUp = (p.head - p.neck) / (p.head - p.neck).distance;
    final ahead = Offset(headUp.dy, -headUp.dx);
    _line(canvas, p.neck, p.head, _skinFar, .06);
    _drawHead(canvas, p.head, headUp, ahead);
    _drawArm(canvas, p.neck, p.handA, -1);
  }

  void _drawHead(Canvas canvas, Offset at, Offset up, Offset ahead) {
    canvas.drawCircle(
        _c(at - ahead * .022 + up * .018), .092, Paint()..color = _dark);
    final skin = Paint()..color = _skin;
    canvas.drawCircle(_c(at + ahead * .012 - up * .008), .082, skin);
    canvas.drawCircle(_c(at + ahead * .094 - up * .012), .016, skin);
    canvas.drawCircle(
        _c(at + ahead * .052 + up * .012), .012, Paint()..color = _dark);
    // Von der Seite sieht man nur den vorderen Mundwinkel lächeln.
    final mouth = [
      at + ahead * .034 - up * .026,
      at + ahead * .05 - up * .056,
      at + ahead * .076 - up * .038,
    ];
    final [start, low, end] = [for (final m in mouth) _c(m)];
    canvas.drawPath(
      Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(low.dx, low.dy, end.dx, end.dy),
      Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = .01,
    );
  }

  void _front(Canvas canvas, Pose p, bool twist) {
    for (final (s, foot) in [(-1.0, p.footA), (1.0, p.footB)]) {
      _drawLeg(canvas, p.hip + Offset(s * .05, 0), foot, s, toeX: s * .035);
    }
    final neck = p.head - p.neck;
    final tilt = atan2(neck.dx, neck.dy);
    // Bei der Windmühle drehen sich Schultern und Arme als eine gerade Linie
    // mit, statt dass die Hände den kürzesten Weg nehmen.
    final turned = twist ? tilt * .91 : 0.0;
    final across = Offset(cos(turned), sin(turned));
    final spread = across * .385;
    final down = Offset(across.dy, -across.dx);
    // Rumpf zwischen Hüfte und Schultern mit runden Ecken.
    final corners = [
      p.hip + const Offset(-.045, .02),
      p.neck - across * .045 + down * .02,
      p.neck + across * .045 + down * .02,
      p.hip + const Offset(.045, .02),
    ];
    canvas.drawPath(
      Path()..addPolygon([for (final c in corners) _c(c)], true),
      Paint()..color = _shirt,
    );
    for (var i = 0; i < 4; i++) {
      _line(canvas, corners[i], corners[(i + 1) % 4], _shirt, .11);
    }
    for (final (s, hand) in [
      (-1.0, twist ? p.neck - spread : p.handA),
      (1.0, twist ? p.neck + spread : p.handB),
    ]) {
      // Hängende Arme beugen nach außen, erhobene auch.
      final shoulder = p.neck + across * (s * .085) + down * .015;
      _drawArm(canvas, shoulder, hand, hand.dy < shoulder.dy ? s : -s);
    }
    final paint = Paint()..color = _dark;
    // Der Kopf neigt sich mit dem Hals.
    canvas.save();
    canvas.translate(p.head.dx, -p.head.dy);
    canvas.rotate(tilt);
    // Beim Vorbeugen dreht sich das Gesicht zum Boden: Augen und Mund
    // wandern um den Kopf herum, bis man ihn von der Seite sieht.
    final turn = twist ? tilt * .72 : 0.0;
    final side = sin(turn);
    canvas.drawCircle(Offset(-.022 * side, -.018), .095, paint);
    final skin = Paint()..color = _skin;
    canvas.drawCircle(Offset(.012 * side, .01), .084, skin);
    if (side.abs() > .5) {
      canvas.drawCircle(Offset(.094 * side, .014), .016, skin);
    }
    for (final eye in const [-.37, .37]) {
      if (cos(eye + turn) > .1) {
        canvas.drawCircle(Offset(.082 * sin(eye + turn), 0), .011, paint);
      }
    }
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(.066 * side, .022),
        width: .066 * max(.45, cos(turn)),
        height: .056,
      ),
      .2,
      pi - .4,
      false,
      Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = .01,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(FigurePainter old) =>
      old.exercise != exercise || old.time != time;
}

/// Bild für die Karte im Hauptmenü.
class CircuitArt extends StatelessWidget {
  const CircuitArt({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFDCEDC8), Color(0xFF81C784)],
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Row(children: [
                Expanded(child: ExerciseFigure(Exercise.jack, animate: false)),
                Expanded(child: ExerciseFigure(Exercise.squat, animate: false)),
              ]),
            ),
            Expanded(
              child: Row(children: [
                Expanded(
                    child: ExerciseFigure(Exercise.pushup, animate: false)),
                Expanded(child: ExerciseFigure(Exercise.lunge, animate: false)),
              ]),
            ),
          ],
        ),
      );
}
