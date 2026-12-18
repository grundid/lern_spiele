import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'bot_model.dart';
import 'bot_painter.dart';

// ===================================================================
// Szene: alles, was der Painter für ein Bild braucht
// ===================================================================

/// Müll, der gerade in die Düse gesaugt wird.
class FlyingTrash {
  const FlyingTrash(this.cell, this.kind, this.pieces);

  final Cell cell;
  final TrashKind kind;

  /// Pro Müllteil (siehe [trashSpots]): 0 = liegt noch,
  /// 1 = in der Düse verschwunden.
  final List<double> pieces;
}

/// Wo die Müllteile auf einem Feld liegen (Gitter-Versatz zur Mitte).
/// Das erste ist das Hauptstück, die anderen sind Krümel.
const trashSpots = [
  Offset(-0.24, 0.24),
  Offset(0.26, -0.18),
  Offset(0.3, 0.02),
];

/// Ablauf beim Saugen zu einem Zeitpunkt.
class _SuckPlan {
  const _SuckPlan(this.reach, this.spot, this.pieces, {this.sucking = false});

  /// Wie weit das Rohr ausgestreckt ist.
  final double reach;

  /// Wo die Düse gerade ist (Gitter-Versatz zur Feldmitte).
  final Offset spot;

  /// Fortschritt pro Teil.
  final List<double> pieces;

  /// Saugt gerade (Roboter brummt).
  final bool sucking;
}

/// Rohr ausstrecken, Teil für Teil anfahren und einsaugen, zurückziehen.
_SuckPlan _suckPlan(double t, List<Offset> spots) {
  const reachIn = 0.14;
  const reachOut = 0.12;
  const move = 0.35;
  final n = spots.length;
  final pieces = List<double>.filled(n, 0);
  if (t < reachIn) return _SuckPlan(_ease(t / reachIn), spots.first, pieces);
  if (t > 1 - reachOut) {
    pieces.fillRange(0, n, 1);
    return _SuckPlan(
        1 - _ease((t - (1 - reachOut)) / reachOut), spots.last, pieces);
  }
  final m = (t - reachIn) / (1 - reachIn - reachOut) * n;
  final i = min(n - 1, m.floor());
  final f = m - i;
  for (var j = 0; j < i; j++) {
    pieces[j] = 1;
  }
  if (i > 0 && f < move) {
    return _SuckPlan(
        1, Offset.lerp(spots[i - 1], spots[i], _ease(f / move))!, pieces);
  }
  final start = i > 0 ? move : 0.0;
  pieces[i] = ((f - start) / (1 - start)).clamp(0.0, 1.0);
  return _SuckPlan(1, spots[i], pieces, sucking: true);
}

class BotScene {
  const BotScene({
    required this.board,
    required this.trash,
    required this.cleaned,
    required this.bot,
    this.flying,
    this.bursts = const {},
    this.time = 0,
    this.bloom,
    this.bloomFrom = (0, 0),
  });

  /// Eine ruhige Szene mit dem Roboter am Start (für Vorschaubilder).
  factory BotScene.still(BotBoard board) {
    final bot = BotVisual()
      ..x = board.startX.toDouble()
      ..y = board.startY.toDouble()
      ..z = board.heightAt(board.startX, board.startY).toDouble()
      ..angle = board.startDir.index.toDouble()
      ..depth = (board.startX + board.startY).toDouble();
    return BotScene(
      board: board,
      trash: board.trash,
      cleaned: const {},
      bot: bot,
    );
  }

  final BotBoard board;

  /// Müll, der ruhig auf dem Feld liegt.
  final Map<Cell, TrashKind> trash;

  /// Felder, die schon sauber gemacht wurden.
  final Set<Cell> cleaned;
  final BotVisual bot;
  final FlyingTrash? flying;

  /// Glitzern nach dem Saubermachen: Feld → Fortschritt 0–1.
  final Map<Cell, double> bursts;

  /// Laufende Zeit in Sekunden (für Wackeln und Glitzern).
  final double time;

  /// Sekunden seit dem Level-Abschluss (Blumen wachsen), sonst null.
  final double? bloom;

  /// Von diesem Feld aus breiten sich die Blumen aus.
  final Cell bloomFrom;
}

// ===================================================================
// Steuerung der Animationen
// ===================================================================

/// Art einer Animation.
enum _AnimKind {
  /// Ein Befehl.
  step,

  /// Feier nach dem Level.
  cheer,

  /// Zurück zum Start hüpfen.
  back,
}

class _Anim {
  _Anim(this.step, this.start, this.duration, {this.kind = _AnimKind.step});

  /// Der Befehl (nur bei [_AnimKind.step]).
  final BotStep? step;
  final _AnimKind kind;
  final double start;
  final double duration;
  final done = Completer<void>();
}

/// Lässt den Roboter Befehle ausführen und animiert sie.
///
/// [perform] liefert ein Future, das fertig ist, wenn die Animation
/// durchgelaufen ist.
class BotStageController extends ChangeNotifier {
  BotStageController({required TickerProvider vsync, required BotBoard board})
      : _board = board {
    world = BotWorld(board);
    _trash.addAll(board.trash);
    _ticker = vsync.createTicker(_tick)..start();
  }

  late final Ticker _ticker;
  BotBoard _board;
  late BotWorld world;

  final Map<Cell, TrashKind> _trash = {};
  final Set<Cell> _cleaned = {};
  final Map<Cell, double> _burstStart = {};
  final _random = Random();

  /// Tempo der Animationen (2 = doppelt so schnell).
  double speed = 1;

  double _now = 0;
  _Anim? _anim;
  double _wheel = 0;
  double _gauge = 0;
  double _nextBlink = 1.5;
  BotMood _mood = BotMood.normal;

  /// Wann das Feld geschafft war (Feier läuft), sonst null.
  double? _celebrateStart;
  double _moodUntil = 0;

  BotBoard get board => _board;
  bool get busy => _anim != null;

  /// Stellt alles auf den Anfang zurück (bricht eine Animation ab).
  void reset([BotBoard? board]) {
    if (board != null) _board = board;
    _finishAnim();
    _restore();
    notifyListeners();
  }

  /// Alles wie am Anfang: Roboter am Start, Müll wieder da.
  void _restore() {
    world = BotWorld(_board);
    _trash
      ..clear()
      ..addAll(_board.trash);
    _cleaned.clear();
    _burstStart.clear();
    _gauge = 0;
    _mood = BotMood.normal;
    _celebrateStart = null;
  }

  /// Steht alles so wie am Anfang?
  bool get atStart =>
      _anim == null &&
      _celebrateStart == null &&
      _cleaned.isEmpty &&
      world.pose == BotPose(_board.startX, _board.startY, _board.startDir) &&
      world.trash.length == _board.trash.length;

  /// Der Roboter hüpft in einem Bogen zurück zum Start, danach liegt der
  /// Müll wieder da. Das Future ist fertig, wenn er angekommen ist.
  Future<void> returnToStart() {
    _finishAnim();
    if (atStart) return Future.value();
    _celebrateStart = null;
    _mood = BotMood.normal;
    final anim = _Anim(null, _now, 0.9, kind: _AnimKind.back);
    _anim = anim;
    return anim.done.future;
  }

  /// Ob gerade gefeiert wird (bis zum nächsten [reset]).
  bool get celebrating => _celebrateStart != null;

  /// Führt einen Befehl aus und wartet, bis die Animation fertig ist.
  Future<BotStep> perform(BotCommand command) async {
    _finishAnim();
    final step = world.apply(command);
    final anim = _Anim(step, _now, _duration(step.kind) / speed);
    _anim = anim;
    await anim.done.future;
    return step;
  }

  /// Level geschafft: Der Roboter dreht sich zum Spieler und winkt mit
  /// dem Saugrohr, auf der Wiese wachsen Blumen. Das Future ist fertig,
  /// wenn alles gewachsen ist; das Winken geht weiter bis [reset].
  Future<void> cheer() {
    _finishAnim();
    _celebrateStart = _now;
    final anim = _Anim(null, _now, 2.6, kind: _AnimKind.cheer);
    _anim = anim;
    return anim.done.future;
  }

  static double _duration(StepKind kind) => switch (kind) {
        StepKind.move => 0.6,
        StepKind.jump => 0.75,
        StepKind.bump => 0.7,
        StepKind.hop => 0.6,
        StepKind.turn => 0.6,
        StepKind.suck => 1.3,
        StepKind.suckEmpty => 1.0,
      };

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1e6;
    final anim = _anim;
    if (anim != null && _now - anim.start >= anim.duration) {
      _finishAnim();
    }
    if (_now > _nextBlink + 0.18) {
      _nextBlink = _now + 2 + _random.nextDouble() * 3;
    }
    _burstStart.removeWhere((_, start) => _now - start > 1.2);
    notifyListeners();
  }

  /// Schließt die laufende Animation ab und übernimmt ihr Ergebnis.
  void _finishAnim() {
    final anim = _anim;
    if (anim == null) return;
    _anim = null;
    if (anim.kind == _AnimKind.back) _restore();
    final step = anim.step;
    if (step != null) {
      switch (step.kind) {
        case StepKind.move:
          _wheel += 7;
        case StepKind.jump:
          _wheel += 4;
        case StepKind.turn:
          _wheel += 2;
        case StepKind.suck:
          final cell = (step.from.x, step.from.y);
          _trash.remove(cell);
          _cleaned.add(cell);
          _burstStart[cell] = _now;
          _gauge = _gaugeAfter(1);
          _setMood(BotMood.happy, 0.9);
        case StepKind.bump:
        case StepKind.hop:
        case StepKind.suckEmpty:
          break;
      }
    }
    anim.done.complete();
  }

  double _gaugeAfter(double part) {
    final total = _board.trash.length;
    if (total == 0) return 0;
    return min(1, _gauge + part / total);
  }

  void _setMood(BotMood mood, double seconds) {
    _mood = mood;
    _moodUntil = _now + seconds;
  }

  /// Das aktuelle Bild.
  BotScene get scene {
    final v = _visual();
    FlyingTrash? flying;
    final anim = _anim;
    final step = anim?.step;
    var trash = _trash;
    if (anim != null && step != null && step.kind == StepKind.suck) {
      final plan = _suckPlan(_progress(anim), trashSpots);
      final cell = (step.from.x, step.from.y);
      flying = FlyingTrash(cell, step.trash!, plan.pieces);
      trash = Map.of(_trash)..remove(cell);
    }
    return BotScene(
      board: _board,
      trash: trash,
      cleaned: _cleaned,
      bot: v,
      flying: flying,
      bursts: {
        for (final e in _burstStart.entries) e.key: (_now - e.value) / 1.2,
      },
      time: _now,
      bloom: _celebrateStart == null ? null : _now - _celebrateStart!,
      bloomFrom: (world.pose.x, world.pose.y),
    );
  }

  double _progress(_Anim anim) =>
      ((_now - anim.start) / anim.duration).clamp(0.0, 1.0);

  BotVisual _visual() {
    final anim = _anim;
    final step = anim?.step;
    final pose = step?.from ?? world.pose;
    final h0 = _board.heightAt(pose.x, pose.y).toDouble();

    final v = BotVisual()
      ..x = pose.x.toDouble()
      ..y = pose.y.toDouble()
      ..z = h0
      ..angle = pose.dir.index.toDouble()
      ..wheel = _wheel
      ..gauge = _gauge
      ..depth = (pose.x + pose.y).toDouble()
      ..antenna = sin(_now * 2.6) * 0.35
      ..squashY = 1 + sin(_now * 2.2) * 0.012;

    // Blinzeln.
    final b = _now - _nextBlink;
    if (b >= 0 && b < 0.18) v.blink = sin(b / 0.18 * pi);

    v.mood = _now < _moodUntil ? _mood : BotMood.normal;

    final party = _celebrateStart;
    if (party != null) {
      _celebrate(v, _now - party);
      return v;
    }
    if (anim != null && anim.kind == _AnimKind.back) {
      _goBack(v, _progress(anim), pose);
      return v;
    }
    if (anim == null || step == null) return v;
    final t = _progress(anim);

    final to = step.to;
    final h1 = _board.heightAt(to.x, to.y).toDouble();
    switch (step.kind) {
      case StepKind.move:
        final e = _ease(t);
        v
          ..x = _lerp(pose.x, to.x, e)
          ..y = _lerp(pose.y, to.y, e)
          ..strideAmp = sin(pi * t)
          ..stride = t * 3 * pi
          ..wheel = _wheel + e * 7
          ..lean = 0.12 * sin(pi * t)
          ..antenna = -sin(pi * t) * 0.9
          ..depth = max(pose.x + pose.y, to.x + to.y) + 0.5;
      case StepKind.jump:
        _jump(v, t, pose, to, h0, h1);
      case StepKind.hop:
        _hop(v, t);
        if (t > 0.5) v.mood = BotMood.oops;
      case StepKind.bump:
        // Ein Stück vor, merkt es geht nicht, und zurück.
        final d = 0.24 * sin(pi * min(1, t / 0.6));
        v
          ..x = pose.x + pose.dir.dx * d
          ..y = pose.y + pose.dir.dy * d
          ..lean = t < 0.3 ? 0.1 : -0.06 * sin(pi * t)
          ..wheel = _wheel + d * 6
          ..depth = pose.x + pose.y + 0.5;
        if (t > 0.25) {
          v
            ..mood = BotMood.oops
            ..headTilt = sin(t * 6 * pi) * 0.12 * (1 - t);
        }
      case StepKind.turn:
        var diff = (to.dir.index - pose.dir.index) % 4;
        if (diff == 3) diff = -1;
        final e = _ease(t);
        v
          ..angle = pose.dir.index + diff * e
          ..wheel = _wheel + e * 2
          // Beim Drehen auf den Rollen kurz ausholen, die Antenne schwingt
          // hinterher.
          ..strideAmp = 0.35 * sin(pi * t)
          ..stride = t * 2 * pi
          ..antenna = diff * sin(pi * t) * 0.9
          ..squashY = 1 - 0.03 * sin(pi * t);
      case StepKind.suck:
      case StepKind.suckEmpty:
        final full = step.kind == StepKind.suck;
        // Die Düse fährt nacheinander zu den Müllteilen. Ohne Müll saugt
        // er nur vor sich auf dem Feld.
        final spots =
            full ? trashSpots : [Offset(pose.dir.dx * 0.3, pose.dir.dy * 0.3)];
        final plan = _suckPlan(t, spots);
        v
          ..reach = plan.reach
          ..reachSpot = plan.spot;
        if (plan.sucking) {
          v
            ..vibrate = sin(_now * 70) * 0.7
            ..antenna = sin(_now * 40) * 0.4;
        }
        if (full) {
          final done = plan.pieces.fold(0.0, (a, b) => a + b);
          v.gauge = _gauge + (_gaugeAfter(1) - _gauge) * done / spots.length;
        } else if (t > 0.6) {
          v.headTilt = sin(t * 5 * pi) * 0.08;
        }
    }
    return v;
  }

  void _jump(
      BotVisual v, double t, BotPose from, BotPose to, double h0, double h1) {
    const crouch = 0.18;
    const land = 0.84;
    if (t < crouch) {
      final k = sin(pi * t / crouch);
      v
        ..squashY = 1 - 0.2 * k
        ..squashX = 1 + 0.12 * k;
      return;
    }
    if (t < land) {
      final s = (t - crouch) / (land - crouch);
      final e = _ease(s);
      v
        ..x = _lerp(from.x, to.x, e)
        ..y = _lerp(from.y, to.y, e)
        ..z = h0 + (h1 - h0) * e + 1.3 * 4 * s * (1 - s)
        ..squashY = 1 + 0.1 * sin(pi * s)
        ..squashX = 1 - 0.05 * sin(pi * s)
        ..lean = 0.1 * (1 - s)
        ..antenna = -0.8 * cos(pi * s)
        ..wheel = _wheel + s * 4
        ..strideAmp = 0.5
        ..stride = pi / 2
        ..depth = max(from.x + from.y, to.x + to.y) + 0.5;
      return;
    }
    final k = sin(pi * (t - land) / (1 - land));
    v
      ..x = to.x.toDouble()
      ..y = to.y.toDouble()
      ..z = h1
      ..squashY = 1 - 0.18 * k
      ..squashX = 1 + 0.1 * k
      ..wheel = _wheel + 4
      ..depth = (to.x + to.y) + 0.5;
  }

  void _hop(BotVisual v, double t) {
    final k = sin(pi * t);
    if (t < 0.15 || t > 0.85) {
      final s = t < 0.15 ? t / 0.15 : (1 - t) / 0.15;
      v
        ..squashY = 1 - 0.15 * sin(pi * s)
        ..squashX = 1 + 0.08 * sin(pi * s);
    } else {
      final s = (t - 0.15) / 0.7;
      v.z += 0.9 * 4 * s * (1 - s);
    }
    v.antenna = -k * 0.7;
  }

  /// Zurück zum Start: in einem hohen Bogen über das Feld hüpfen und
  /// dabei in die Startrichtung drehen.
  void _goBack(BotVisual v, double t, BotPose from) {
    final b = _board;
    final h0 = b.heightAt(from.x, from.y).toDouble();
    final h1 = b.heightAt(b.startX, b.startY).toDouble();
    final dist = sqrt(pow(b.startX - from.x, 2) + pow(b.startY - from.y, 2));
    var diff = (b.startDir.index - from.dir.index) % 4;
    if (diff == 3) diff = -1;
    final e = _ease(t);
    final squat = t < 0.12
        ? sin(pi * t / 0.12)
        : (t > 0.88 ? sin(pi * (t - 0.88) / 0.12) : 0.0);
    v
      ..x = _lerp(from.x, b.startX, e)
      ..y = _lerp(from.y, b.startY, e)
      ..z = h0 + (h1 - h0) * e + (0.8 + dist * 0.25) * sin(pi * t)
      ..angle = from.dir.index + diff * e
      ..squashY = 1 - 0.15 * squat
      ..squashX = 1 + 0.08 * squat
      ..wheel = _wheel + e * 6
      ..strideAmp = 0.5
      ..stride = pi / 2
      ..antenna = -0.8 * cos(pi * t)
      ..depth = max(from.x + from.y, b.startX + b.startY) + 0.5;
  }

  /// Feier nach dem Level: zum Spieler drehen (Blick nach vorn, zwischen
  /// se und sw), Rohr heben und winken, dabei fröhlich wippen.
  void _celebrate(BotVisual v, double e) {
    final base = world.pose.dir.index.toDouble();
    var diff = (0.5 - base) % 4;
    if (diff > 2) diff -= 4;
    final turn = _ease((e / 0.6).clamp(0.0, 1.0));
    final wave = _ease(((e - 0.45) / 0.45).clamp(0.0, 1.0));
    final bounce = max(0.0, sin((e - 0.6) * 2 * pi * 1.1));
    v
      ..angle = base + diff * turn
      ..wheel = _wheel + turn * 2
      ..strideAmp = 0.35 * sin(pi * turn)
      ..stride = turn * 2 * pi
      ..wave = wave
      ..wavePhase = (e - 0.45) * 2 * pi * 1.3
      ..z += e > 0.6 ? 0.18 * bounce : 0
      ..squashY = e > 0.6 ? 1 - 0.05 * (1 - bounce) : v.squashY
      ..antenna = sin(e * 9) * 0.6
      ..mood = BotMood.happy;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

double _lerp(int a, int b, double t) => a + (b - a) * t;

double _ease(double t) => t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2;

// ===================================================================
// Painter: Blöcke, Müll und Roboter in isometrischer Ansicht
// ===================================================================

/// Breite eines Roboters im Verhältnis zur Feldbreite.
const _botScale = 1 / 118;

/// Höhe einer Stufe im Verhältnis zur Feldbreite.
const _stepH = 0.3;

/// Rechnet Gitter- in Bildschirmkoordinaten um.
class _Iso {
  _Iso(this.origin, this.tile);

  final Offset origin;
  final double tile;

  Offset at(double x, double y, double z) =>
      origin + Offset((x - y) * 0.5, (x + y) * 0.25 - z * _stepH) * tile;
}

const _grass = Color(0xFF9CCC65);
const _grassDirty = Color(0xFFB5AE6A);
const _grassClean = Color(0xFFB8E986);
const _soilLeft = Color(0xFFA1795F);
const _soilRight = Color(0xFF7F5C47);
const _soilLine = Color(0xFF5E4232);
const _turfLeft = Color(0xFF7CB342);
const _turfRight = Color(0xFF689F38);

class BotStagePainter extends CustomPainter {
  BotStagePainter(this.sceneOf, {super.repaint});

  final BotScene Function() sceneOf;

  @override
  void paint(Canvas canvas, Size size) {
    final scene = sceneOf();
    final board = scene.board;
    if (board.heights.isEmpty) return;
    final iso = _fit(board, size);

    // Schatten unter dem Brett.
    final shadow = Paint()
      ..color = const Color(0x33203040)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, iso.tile * 0.06);
    for (final cell in board.heights.keys) {
      final (x, y) = cell;
      canvas.drawPath(
        _poly([
          for (final c in _corners) iso.at(x + c.dx, y + c.dy, -0.25),
        ]),
        shadow,
      );
    }

    final cells = board.heights.keys.toList()
      ..sort((a, b) {
        final d = (a.$1 + a.$2).compareTo(b.$1 + b.$2);
        return d != 0 ? d : a.$1.compareTo(b.$1);
      });
    var botDrawn = false;
    for (final cell in cells) {
      if (!botDrawn && cell.$1 + cell.$2 > scene.bot.depth) {
        _paintBot(canvas, iso, scene);
        botDrawn = true;
      }
      _paintBlock(canvas, iso, scene, cell);
    }
    if (!botDrawn) _paintBot(canvas, iso, scene);

    for (final e in scene.bursts.entries) {
      final (x, y) = e.key;
      final h = board.heightAt(x, y).toDouble();
      _burst(canvas, iso.at(x.toDouble(), y.toDouble(), h), iso.tile, e.value);
    }
  }

  static const _corners = [
    Offset(-0.5, -0.5),
    Offset(0.5, -0.5),
    Offset(0.5, 0.5),
    Offset(-0.5, 0.5),
  ];

  _Iso _fit(BotBoard board, Size size) {
    var minX = double.infinity, maxX = -double.infinity;
    var minY = double.infinity, maxY = -double.infinity;
    final unit = _Iso(Offset.zero, 1);
    void add(Offset p) {
      minX = min(minX, p.dx);
      maxX = max(maxX, p.dx);
      minY = min(minY, p.dy);
      maxY = max(maxY, p.dy);
    }

    board.heights.forEach((cell, h) {
      final (x, y) = cell;
      for (final c in _corners) {
        add(unit.at(x + c.dx, y + c.dy, h.toDouble()));
        add(unit.at(x + c.dx, y + c.dy, 0));
      }
      // Platz für den Roboter (und seine Sprünge) über dem Feld.
      add(unit.at(x.toDouble(), y.toDouble(), h + 0.6) +
          const Offset(0, -botHeight * _botScale));
    });
    final w = maxX - minX;
    final h = maxY - minY;
    final tile = min(size.width / w, size.height / h) * 0.94;
    final origin = Offset(
      size.width / 2 - (minX + w / 2) * tile,
      size.height / 2 - (minY + h / 2) * tile,
    );
    return _Iso(origin, tile);
  }

  Path _poly(List<Offset> points) => Path()..addPolygon(points, true);

  void _paintBlock(Canvas canvas, _Iso iso, BotScene scene, Cell cell) {
    final (xi, yi) = cell;
    final x = xi.toDouble();
    final y = yi.toDouble();
    final h = scene.board.heightAt(xi, yi).toDouble();
    final t = iso.tile;
    final line = Paint()
      ..color = _soilLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = t * 0.012
      ..strokeJoin = StrokeJoin.round;

    // Seiten: links (+y) und rechts (+x).
    final left = [
      iso.at(x - 0.5, y + 0.5, h),
      iso.at(x + 0.5, y + 0.5, h),
      iso.at(x + 0.5, y + 0.5, 0),
      iso.at(x - 0.5, y + 0.5, 0),
    ];
    final right = [
      iso.at(x + 0.5, y - 0.5, h),
      iso.at(x + 0.5, y + 0.5, h),
      iso.at(x + 0.5, y + 0.5, 0),
      iso.at(x + 0.5, y - 0.5, 0),
    ];
    canvas.drawPath(_poly(left), Paint()..color = _soilLeft);
    canvas.drawPath(_poly(right), Paint()..color = _soilRight);

    // Steinchen in der Erde.
    final pebble = Paint()..color = const Color(0x33000000);
    for (var k = 0; k < h; k++) {
      final r = Random(xi * 31 + yi * 17 + k);
      for (var i = 0; i < 2; i++) {
        final s = 0.15 + r.nextDouble() * 0.7;
        final zz = k + 0.25 + r.nextDouble() * 0.45;
        canvas.drawOval(
          Rect.fromCenter(
              center: iso.at(x - 0.5 + s, y + 0.5, zz),
              width: t * 0.05,
              height: t * 0.03),
          pebble,
        );
        canvas.drawOval(
          Rect.fromCenter(
              center: iso.at(x + 0.5, y - 0.5 + (1 - s), zz),
              width: t * 0.05,
              height: t * 0.03),
          pebble,
        );
      }
    }
    // Stufen-Linien.
    for (var k = 1; k < h; k++) {
      final z = k.toDouble();
      canvas.drawLine(
          iso.at(x - 0.5, y + 0.5, z), iso.at(x + 0.5, y + 0.5, z), line);
      canvas.drawLine(
          iso.at(x + 0.5, y + 0.5, z), iso.at(x + 0.5, y - 0.5, z), line);
    }
    // Grasrand oben an den Seiten.
    const lip = 0.28;
    canvas.drawPath(
      _poly([
        iso.at(x - 0.5, y + 0.5, h),
        iso.at(x + 0.5, y + 0.5, h),
        iso.at(x + 0.5, y + 0.5, h - lip),
        iso.at(x - 0.5, y + 0.5, h - lip * 0.7),
      ]),
      Paint()..color = _turfLeft,
    );
    canvas.drawPath(
      _poly([
        iso.at(x + 0.5, y - 0.5, h),
        iso.at(x + 0.5, y + 0.5, h),
        iso.at(x + 0.5, y + 0.5, h - lip),
        iso.at(x + 0.5, y - 0.5, h - lip * 0.7),
      ]),
      Paint()..color = _turfRight,
    );
    canvas.drawPath(_poly(left), line);
    canvas.drawPath(_poly(right), line);

    // Oberseite.
    final cleaned = scene.cleaned.contains(cell);
    final dirty = scene.trash.containsKey(cell) || scene.flying?.cell == cell;
    final topColor = cleaned ? _grassClean : (dirty ? _grassDirty : _grass);
    final top = _poly([
      for (final c in _corners) iso.at(x + c.dx, y + c.dy, h),
    ]);
    canvas.drawPath(top, Paint()..color = topColor);
    final inner = _poly([
      for (final c in _corners) iso.at(x + c.dx * 0.8, y + c.dy * 0.8, h),
    ]);
    canvas.drawPath(
      inner,
      Paint()..color = Color.lerp(topColor, const Color(0xFFFFFFFF), 0.14)!,
    );
    // Grashalme.
    final blade = Paint()
      ..color = Color.lerp(topColor, const Color(0xFF33691E), 0.35)!
      ..strokeWidth = t * 0.012
      ..strokeCap = StrokeCap.round;
    final r = Random(xi * 7 + yi * 13);
    for (var i = 0; i < 5; i++) {
      final p = iso.at(
          x - 0.4 + r.nextDouble() * 0.8, y - 0.4 + r.nextDouble() * 0.8, h);
      canvas.drawLine(p, p + Offset(-t * 0.012, -t * 0.03), blade);
      canvas.drawLine(p, p + Offset(t * 0.014, -t * 0.026), blade);
    }
    canvas.drawPath(top, line);

    if (dirty) {
      // Schmutzflecken.
      final stain = Paint()..color = const Color(0x557A5A3A);
      for (final s in const [Offset(-0.12, 0.08), Offset(0.15, -0.05)]) {
        final p = iso.at(x + s.dx, y + s.dy, h);
        canvas.drawOval(
            Rect.fromCenter(center: p, width: t * 0.3, height: t * 0.13),
            stain);
      }
    }
    if (cleaned) {
      _flower(canvas, iso.at(x - 0.3, y + 0.28, h), t, scene.time + xi + yi);
    }
    final bloom = scene.bloom;
    if (bloom != null) _bloomFlowers(canvas, iso, scene, cell, h, bloom);

    final kind = scene.trash[cell];
    if (kind != null) {
      _paintTrash(canvas, iso, cell, h, kind, null);
    }
  }

  void _paintTrash(Canvas canvas, _Iso iso, Cell cell, double h, TrashKind kind,
      List<double>? pieces,
      {Offset? target}) {
    final (xi, yi) = cell;
    final t = iso.tile;
    for (var i = 0; i < trashSpots.length; i++) {
      final s = trashSpots[i];
      var p = iso.at(xi + s.dx, yi + s.dy, h);
      var scale = 1.0;
      var rot = 0.0;
      final f = pieces == null ? 0.0 : pieces[i];
      if (target != null && f > 0) {
        // Das Teil hebt ab und wirbelt in die Düse.
        final e = f * f;
        final swirl = Offset(sin(f * 9), cos(f * 9)) * t * 0.05 * (1 - f);
        p = Offset.lerp(p, target, e)! + swirl;
        scale = 1 - 0.9 * f;
        rot = f * 8;
        if (f >= 1) continue;
      }
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(rot);
      canvas.scale(scale);
      if (i == 0) {
        _trashItem(canvas, kind, t * 0.27);
      } else {
        _crumb(canvas, t * 0.06, i);
      }
      canvas.restore();
    }
  }

  void _paintBot(Canvas canvas, _Iso iso, BotScene scene) {
    final v = scene.bot;
    final t = iso.tile;
    // Schatten auf dem Feld darunter.
    final gx = v.x.round();
    final gy = v.y.round();
    final ground = scene.board.heightAt(gx, gy).toDouble();
    final air = max(0.0, v.z - ground);
    final shadowAt = iso.at(v.x, v.y, ground);
    final shrink = 1 / (1 + air * 0.6);
    canvas.drawOval(
      Rect.fromCenter(
          center: shadowAt, width: t * 0.46 * shrink, height: t * 0.2 * shrink),
      Paint()..color = Color.fromRGBO(30, 40, 20, 0.28 * shrink),
    );

    final feet = iso.at(v.x, v.y, v.z);
    if (v.reach > 0) {
      // Ziel der Düse in Roboter-Einheiten (er steht in der Feldmitte).
      final sp = v.reachSpot;
      v.reachTarget =
          Offset((sp.dx - sp.dy) * 0.5, (sp.dx + sp.dy) * 0.25) / _botScale;
    }
    final tip = paintBot(canvas, v, feet, t * _botScale);

    final flying = scene.flying;
    if (flying != null) {
      final (fx, fy) = flying.cell;
      final h = scene.board.heightAt(fx, fy).toDouble();
      _paintTrash(canvas, iso, flying.cell, h, flying.kind, flying.pieces,
          target: tip);
      if (flying.pieces.any((f) => f > 0 && f < 1)) {
        _suctionLines(canvas, tip, t, scene.time);
      }
    }
  }

  @override
  bool shouldRepaint(covariant BotStagePainter oldDelegate) => true;
}

// -------------------------------------------------------------------
// Müll, Blumen und Glitzer
// -------------------------------------------------------------------

final Paint _trashLine = Paint()
  ..color = const Color(0xFF2B2B2B)
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

/// Zeichnet ein Müllteil, Mittelpunkt bei (0, 0), etwa [s] groß.
void _trashItem(Canvas canvas, TrashKind kind, double s) {
  final line = Paint()
    ..color = _trashLine.color
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..strokeWidth = s * 0.07;
  switch (kind) {
    case TrashKind.can:
      // Liegende Getränkedose.
      canvas.save();
      canvas.rotate(-0.35);
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: s * 0.9, height: s * 0.5),
        Radius.circular(s * 0.08),
      );
      canvas.drawRRect(body, Paint()..color = const Color(0xFFE53935));
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: s * 0.9, height: s * 0.14),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawRRect(body, line);
      final end = Rect.fromCenter(
          center: Offset(s * 0.45, 0), width: s * 0.2, height: s * 0.5);
      canvas.drawOval(end, Paint()..color = const Color(0xFFCFD8DC));
      canvas.drawOval(end, line);
      canvas.restore();
    case TrashKind.paper:
      // Zerknülltes Papier.
      final path = Path();
      const n = 9;
      for (var i = 0; i < n; i++) {
        final a = i / n * 2 * pi;
        final r = s * (i.isEven ? 0.42 : 0.32);
        final p = Offset(cos(a) * r, sin(a) * r * 0.8);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = const Color(0xFFF5F5F0));
      canvas.drawPath(path, line);
      final crease = Paint()
        ..color = const Color(0xFF9E9E9E)
        ..strokeWidth = s * 0.05
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          Offset(-s * 0.15, -s * 0.1), Offset(s * 0.1, s * 0.05), crease);
      canvas.drawLine(
          Offset(s * 0.1, s * 0.05), Offset(-s * 0.02, s * 0.2), crease);
    case TrashKind.banana:
      // Bananenschale mit drei Lappen.
      final peel = Paint()..color = const Color(0xFFFFD54F);
      for (final a in const [-2.4, -0.7, 0.9]) {
        final dir = Offset(cos(a), sin(a) * 0.6);
        final tip = dir * s * 0.5;
        final side = Offset(-dir.dy, dir.dx) * s * 0.13;
        final lobe = Path()
          ..moveTo(-side.dx, -side.dy)
          ..quadraticBezierTo(tip.dx * 0.6 - side.dx * 2,
              tip.dy * 0.6 - side.dy * 2, tip.dx, tip.dy)
          ..quadraticBezierTo(tip.dx * 0.6 + side.dx * 2,
              tip.dy * 0.6 + side.dy * 2, side.dx, side.dy)
          ..close();
        canvas.drawPath(lobe, peel);
        canvas.drawPath(lobe, line);
      }
      canvas.drawCircle(
          Offset.zero, s * 0.1, Paint()..color = const Color(0xFF795548));
    case TrashKind.bottle:
      // Liegende Plastikflasche.
      canvas.save();
      canvas.rotate(0.3);
      final bottle = Path()
        ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTRB(-s * 0.45, -s * 0.2, s * 0.22, s * 0.2),
          Radius.circular(s * 0.12),
        ))
        ..addRect(Rect.fromLTRB(s * 0.18, -s * 0.09, s * 0.42, s * 0.09));
      canvas.drawPath(bottle, Paint()..color = const Color(0xCC81D4FA));
      canvas.drawRect(Rect.fromLTRB(-s * 0.3, -s * 0.2, -s * 0.05, s * 0.2),
          Paint()..color = const Color(0xFF29B6F6));
      canvas.drawPath(bottle, line);
      canvas.drawRect(Rect.fromLTRB(s * 0.4, -s * 0.11, s * 0.5, s * 0.11),
          Paint()..color = const Color(0xFF1E88E5));
      canvas.restore();
  }
}

void _crumb(Canvas canvas, double s, int i) {
  final colors = [const Color(0xFFBDBDBD), const Color(0xFF8D6E63)];
  canvas.drawPath(
    Path()
      ..moveTo(-s * 0.6, -s * 0.2)
      ..lineTo(s * 0.4, -s * 0.5)
      ..lineTo(s * 0.6, s * 0.3)
      ..lineTo(-s * 0.3, s * 0.5)
      ..close(),
    Paint()..color = colors[i % 2],
  );
}

void _flower(Canvas canvas, Offset p, double t, double time) {
  final sway = sin(time * 2) * t * 0.006;
  final stem = Paint()
    ..color = const Color(0xFF558B2F)
    ..strokeWidth = t * 0.014
    ..strokeCap = StrokeCap.round;
  final head = p + Offset(sway, -t * 0.08);
  canvas.drawLine(p, head, stem);
  final petal = Paint()..color = const Color(0xFFFFFFFF);
  for (var i = 0; i < 5; i++) {
    final a = i / 5 * 2 * pi;
    canvas.drawCircle(
        head + Offset(cos(a), sin(a) * 0.8) * t * 0.022, t * 0.018, petal);
  }
  canvas.drawCircle(head, t * 0.016, Paint()..color = const Color(0xFFFFC107));
}

const _bloomColors = [
  Color(0xFFFFFFFF),
  Color(0xFFFFEB3B),
  Color(0xFFFF80AB),
  Color(0xFFBA68C8),
  Color(0xFFFF7043),
  Color(0xFF64B5F6),
];

/// Blumen, die nach dem Level vom Roboter aus über die Wiese wachsen.
void _bloomFlowers(
    Canvas canvas, _Iso iso, BotScene scene, Cell cell, double h, double e) {
  final (xi, yi) = cell;
  final (ox, oy) = scene.bloomFrom;
  final dist = sqrt(pow(xi - ox, 2) + pow(yi - oy, 2));
  final t = iso.tile;
  final r = Random(xi * 977 + yi * 131 + 7);
  final count = 4 + r.nextInt(3);
  for (var i = 0; i < count; i++) {
    final gx = -0.36 + r.nextDouble() * 0.72;
    final gy = -0.36 + r.nextDouble() * 0.72;
    final color = _bloomColors[r.nextInt(_bloomColors.length)];
    final size = 1.25 + r.nextDouble() * 0.55;
    final delay = 0.35 + dist * 0.14 + r.nextDouble() * 0.35;
    final g = ((e - delay) / 0.55).clamp(0.0, 1.0);
    if (g <= 0) continue;
    _growingFlower(canvas, iso.at(xi + gx, yi + gy, h), t * size, g, color,
        scene.time + i + xi);
  }
}

/// Eine Blume, die wächst ([g] 0–1) und dabei kurz aufploppt.
void _growingFlower(
    Canvas canvas, Offset p, double t, double g, Color color, double time) {
  final stemG = (g / 0.6).clamp(0.0, 1.0);
  final headG = ((g - 0.4) / 0.6).clamp(0.0, 1.0);
  // Ease-out-back: wird kurz etwas größer und federt zurück.
  const c1 = 1.7;
  final pop = headG == 0
      ? 0.0
      : 1 + (c1 + 1) * pow(headG - 1, 3) + c1 * pow(headG - 1, 2);
  final sway = sin(time * 2) * t * 0.006 * g;
  final head = p + Offset(sway, -t * 0.085 * stemG);
  canvas.drawLine(
    p,
    head,
    Paint()
      ..color = const Color(0xFF558B2F)
      ..strokeWidth = t * 0.013
      ..strokeCap = StrokeCap.round,
  );
  // Ein Blatt am Stiel.
  canvas.drawOval(
    Rect.fromCenter(
        center: p + Offset(t * 0.014, -t * 0.03 * stemG),
        width: t * 0.03 * stemG,
        height: t * 0.014 * stemG),
    Paint()..color = const Color(0xFF7CB342),
  );
  if (pop <= 0) return;
  final petal = Paint()..color = color;
  for (var i = 0; i < 5; i++) {
    final a = i / 5 * 2 * pi + time * 0.1;
    canvas.drawCircle(head + Offset(cos(a), sin(a) * 0.8) * t * 0.021 * pop,
        t * 0.017 * pop, petal);
  }
  canvas.drawCircle(
      head,
      t * 0.014 * pop,
      Paint()
        ..color = color == const Color(0xFFFFEB3B)
            ? const Color(0xFFFF8F00)
            : const Color(0xFFFFC107));
}

void _burst(Canvas canvas, Offset center, double t, double progress) {
  final fade = 1 - progress;
  final paint = Paint()
    ..color = Color.fromRGBO(255, 250, 200, fade.clamp(0, 1));
  for (var i = 0; i < 7; i++) {
    final a = i / 7 * 2 * pi + 0.3;
    final r = t * (0.12 + 0.35 * progress);
    final p =
        center + Offset(cos(a) * r, sin(a) * r * 0.5 - t * 0.25 * progress);
    _star(canvas, p, t * 0.05 * (1 - progress * 0.5), paint);
  }
}

void _star(Canvas canvas, Offset c, double r, Paint paint) {
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(path, paint);
}

void _suctionLines(Canvas canvas, Offset tip, double t, double time) {
  final paint = Paint()
    ..color = const Color(0x99FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = t * 0.012
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 3; i++) {
    final phase = (time * 2.5 + i / 3) % 1;
    final r = t * (0.14 - 0.1 * phase);
    canvas.drawArc(Rect.fromCircle(center: tip, radius: r), pi * 0.15 + i,
        pi * 0.7, false, paint);
  }
}

// ===================================================================
// Widgets
// ===================================================================

/// Zeigt das Spielfeld mit dem Roboter und spielt die Animationen ab.
class BotStage extends StatelessWidget {
  const BotStage({super.key, required this.controller});

  final BotStageController controller;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: BotStagePainter(() => controller.scene, repaint: controller),
      child: const SizedBox.expand(),
    );
  }
}

/// Unbewegtes Bild eines Spielfelds (z. B. für die Karte im Hauptmenü).
class BotStill extends StatelessWidget {
  const BotStill({super.key, required this.board});

  final BotBoard board;

  @override
  Widget build(BuildContext context) {
    final scene = BotScene.still(board);
    return CustomPaint(
      painter: BotStagePainter(() => scene),
      child: const SizedBox.expand(),
    );
  }
}
