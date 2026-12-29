import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'body.dart';
import 'jump.dart';
import 'motion_game.dart';

/// Wo der Boden auf dem Bildschirm liegt. In der Tiefe zählt z: 1 ist bei
/// den Füßen, kleiner ist näher am Betrachter.
class FloorView {
  const FloorView({
    required this.center,
    required this.feet,
    required this.leg,
  });

  /// Wo das Kind beim Hinstellen stand und Höhe des Bodens unter den Füßen
  /// (Pixel).
  final double center;
  final double feet;

  /// Beinlänge des Kindes auf dem Bildschirm.
  final double leg;

  /// Fluchtpunkt etwa auf Hüfthöhe, dort hängt meistens auch die Kamera.
  double get _horizon => feet - leg * 1.15;

  double y(double z) => _horizon + (feet - _horizon) / z;

  /// Die Stelle, an der der Boden unten aus dem Bild läuft.
  double nearest(double height) =>
      ((feet - _horizon) / (height - _horizon)).clamp(0.2, 0.9);
}

/// Wo das Kind im Kamerabild steht, mit der Bildhöhe als Einheit.
class FloorPlace {
  const FloorPlace(this.x, this.floor, this.height, this.leg, this.aspect);

  final double x;

  /// Boden unter den Füßen, von unten gemessen.
  final double floor;
  final double height;
  final double leg;
  final double aspect;
}

/// Grundlage für Spiele, bei denen etwas über den Boden auf die Füße
/// zukommt: Das Kind steht weiter oben im Bild, davor ist Platz.
abstract class FloorGameState<W extends MotionGameScreen>
    extends MotionGameState<W> with SingleTickerProviderStateMixin {
  // Aufteilung des Bildschirms, in Anteilen der Höhe.
  static const _floorAt = 0.72;
  static const _floorMax = 0.8;
  static const _childHeight = 0.42;
  static const _childMax = 0.5;

  /// So viel später zeigt selbst ein sofort gemeldetes Bild die Bewegung.
  static const _cameraLag = 0.04;

  JumpTracker jump = JumpTracker();
  late final Ticker _ticker = createTicker(_tick);

  /// Spielzeit; steht, solange das Kind nicht zu sehen ist.
  final ValueNotifier<double> clock = ValueNotifier(0);
  double _elapsed = 0;
  double _offset = double.infinity;
  bool _paused = true;
  Size? _placedOn;
  FloorPlace? place;

  // Was jedes Spiel selbst festlegt.

  /// Ein Bild, das zur Spielzeit [at] entstand, und die Landung darin.
  void onBody(BodyFrame f, double at, Landing? landing);

  /// Die Spielzeit ist weitergelaufen.
  void onTick();

  /// Nach einer Pause geht es weiter.
  void onResume();

  /// So viel Platz (Beinlängen) soll links und rechts vom Kind mindestens
  /// zu sehen sein.
  double get sideRoom => 0;

  /// Das Kind ist weg oder wieder da.
  void onHere(bool here) {}

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    clock.dispose();
    super.dispose();
  }

  @override
  double get headroom => 0.4;

  @override
  bool get showSkeleton => stage != MotionStage.playing;

  @override
  bool get messageOnTop => true;

  FloorPlace? _find(BodyFrame f) {
    final nose = f.at(Joint.nose), hip = f.hip, torso = f.torso, leg = f.leg;
    final l = f.at(Joint.leftAnkle), r = f.at(Joint.rightAnkle);
    if (nose == null || hip == null || torso == null || leg == null) {
      return null;
    }
    if (l == null || r == null) return null;
    // Der Knöchel liegt etwas über dem Boden, die Nase unter dem Scheitel.
    final floor = min(l.dy, r.dy) - leg * 0.12;
    return FloorPlace(
        hip.dx, floor, nose.dy + torso * 0.35 - floor, leg, f.aspect);
  }

  /// Kleinste Bildhöhe in Pixeln, bei der das Kamerabild die Breite füllt.
  double _cover(double aspect) => max(screen.height, screen.width / aspect);

  @override
  @mustCallSuper
  String? placeProblem(BodyFrame f) {
    jump.feed(f);
    final p = _find(f);
    if (p == null) return null;
    if (p.height * _cover(p.aspect) > screen.height * _childMax) {
      return 'Geh etwas weiter zurück';
    }
    if (p.height < 0.12) return 'Komm etwas näher';
    if (jump.rise.abs() > 0.05) return 'Bleib ruhig stehen';
    if (spotProblem(p) case final problem?) return problem;
    place = p;
    _placedOn = screen;
    return null;
  }

  /// Passt die Stelle [p] zum Spiel?
  String? spotProblem(FloorPlace p) => null;

  @override
  void onStart(double time) {
    onResume();
    _paused = false;
  }

  @override
  @mustCallSuper
  void onAgain() {
    jump = JumpTracker();
    clock.value = 0;
    _paused = true;
  }

  @override
  void onPlay(BodyFrame f) {
    if (_placedOn != screen) {
      // Gerät gedreht: neu hinstellen, die Runde geht danach weiter.
      _paused = true;
      jump = JumpTracker();
      placeAgain();
      return;
    }
    final landing = jump.feed(f);
    // Wann das Bild entstand, umgerechnet in Spielzeit.
    _offset = min(_offset, _elapsed - f.time);
    final lag = (_elapsed - f.time - _offset).clamp(0.0, 0.4) + _cameraLag;

    if (missing(f.time)) {
      if (!_paused) onHere(false);
      _paused = true;
    } else if (_paused) {
      _paused = false;
      onResume();
      onHere(true);
    }
    onBody(f, clock.value - lag, landing);
  }

  void _tick(Duration elapsed) {
    final now = elapsed.inMicroseconds / 1e6, step = now - _elapsed;
    _elapsed = now;
    if (stage != MotionStage.playing) {
      _paused = true;
      return;
    }
    if (_paused) return;
    clock.value += min(step, 0.1);
    onTick();
  }

  /// Beim Spielen steht das Kind in der Mitte, darunter ist Platz für den
  /// Boden.
  @override
  Widget buildCamera(Widget camera) {
    final p = place;
    final full = Offset.zero & screen;
    var rect = full;
    final aspect = frame?.aspect;
    if (aspect != null) {
      final fitted =
          applyBoxFit(BoxFit.contain, Size(aspect, 1), screen).destination;
      rect = Alignment.center.inscribe(fitted, full);
    }
    if (p != null && onFloor) {
      final h = _scale(p);
      rect = Rect.fromLTWH(
          _left(p, h), _feet(p, h) - (1 - p.floor) * h, h * p.aspect, h);
    }
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        AnimatedPositioned.fromRect(
          duration: Duration(milliseconds: onFloor ? 700 : 0),
          curve: Curves.easeInOut,
          rect: rect,
          child: camera,
        ),
      ],
    );
  }

  bool get onFloor =>
      stage == MotionStage.countdown || stage == MotionStage.playing;

  /// Bildhöhe in Pixeln, bei der das Kind die richtige Größe hat.
  double _scale(FloorPlace p) {
    final cover = _cover(p.aspect);
    var h = screen.height * _childHeight / p.height;
    if (sideRoom > 0) h = min(h, screen.width / (2 * sideRoom * p.leg));
    return h.clamp(cover, cover * 2.5);
  }

  /// Zur Mitte rücken, aber am Rand keine Lücke lassen.
  double _left(FloorPlace p, double h) => (screen.width / 2 - p.x * h)
      .clamp(min(screen.width - h * p.aspect, 0.0), 0.0);

  /// Wo die Füße stehen (Pixel), bei Bildhöhe [h]: etwas tiefer, wenn das
  /// Kamerabild sonst unten oder oben eine Lücke ließe.
  double _feet(FloorPlace p, double h) => min(
        (screen.height - p.floor * h)
            .clamp(screen.height * _floorAt, screen.height * _floorMax),
        (1 - p.floor) * h,
      );

  FloorView viewOf(FloorPlace p) {
    final h = _scale(p);
    return FloorView(
      center: _left(p, h) + p.x * h,
      feet: _feet(p, h),
      leg: p.leg * h,
    );
  }

  /// Das Spielfeld über dem Kamerabild.
  Widget buildFloor(FloorView view);

  @override
  Widget? buildScene() {
    final p = place;
    return p == null || !onFloor ? null : buildFloor(viewOf(p));
  }
}
