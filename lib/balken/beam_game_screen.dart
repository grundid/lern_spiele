import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound_service.dart';
import '../bewegung/body.dart';
import '../bewegung/motion_game.dart';
import 'beam_game.dart';
import 'beam_progress.dart';
import 'belt_painter.dart';

/// Eine Runde Balkenhüpfen: Das Kind sieht sich auf einem Band stehen, vom
/// unteren Bildrand kommen Balken auf seine Füße zu.
class BeamGameScreen extends MotionGameScreen {
  const BeamGameScreen({
    super.key,
    required super.round,
    required this.progress,
    required super.sound,
    required super.source,
  });

  @override
  final BeamProgress progress;

  @override
  State<BeamGameScreen> createState() => _BeamGameScreenState();
}

/// Wo das Kind im Kamerabild steht, mit der Bildhöhe als Einheit.
class _Place {
  const _Place(this.x, this.floor, this.height, this.leg, this.aspect);

  final double x;

  /// Boden unter den Füßen, von unten gemessen.
  final double floor;
  final double height;
  final double leg;
  final double aspect;
}

class _BeamGameScreenState extends MotionGameState<BeamGameScreen>
    with SingleTickerProviderStateMixin {
  // Aufteilung des Bildschirms, in Anteilen der Höhe.
  static const _floorAt = 0.72;
  static const _floorMax = 0.8;
  static const _childHeight = 0.42;
  static const _childMax = 0.5;

  /// So viel später zeigt selbst ein sofort gemeldetes Bild die Bewegung.
  static const _cameraLag = 0.04;

  BeamTier get _tier => widget.progress.tier;
  late BeamGame _game = BeamGame(_tier, round);
  JumpDetector _jump = JumpDetector();
  late final Ticker _ticker = createTicker(_tick);

  /// Spielzeit; steht, solange das Kind nicht zu sehen ist.
  final ValueNotifier<double> _clock = ValueNotifier(0);
  double _elapsed = 0;
  double _offset = double.infinity;
  bool _paused = true;
  _Place? _place;
  Size? _placedOn;
  Beam? _ticked;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Gradient get background => beamBackground;

  @override
  double get headroom => 0.4;

  @override
  bool get showSkeleton => stage != MotionStage.playing;

  @override
  bool get messageOnTop => true;

  _Place? _find(BodyFrame f) {
    final nose = f.at(Joint.nose), hip = f.hip, torso = f.torso, leg = f.leg;
    final l = f.at(Joint.leftAnkle), r = f.at(Joint.rightAnkle);
    if (nose == null || hip == null || torso == null || leg == null) {
      return null;
    }
    if (l == null || r == null) return null;
    // Der Knöchel liegt etwas über dem Boden, die Nase unter dem Scheitel.
    final floor = min(l.dy, r.dy) - leg * 0.12;
    return _Place(hip.dx, floor, nose.dy + torso * 0.35 - floor, leg, f.aspect);
  }

  /// Kleinste Bildhöhe in Pixeln, bei der das Kamerabild die Breite füllt.
  double _cover(double aspect) => max(screen.height, screen.width / aspect);

  @override
  String? placeProblem(BodyFrame f) {
    _jump.feed(f);
    final p = _find(f);
    if (p == null) return null;
    if (p.height * _cover(p.aspect) > screen.height * _childMax) {
      return 'Geh etwas weiter zurück';
    }
    if (p.height < 0.12) return 'Komm etwas näher';
    if (_jump.rise.abs() > 0.05) return 'Bleib ruhig stehen';
    _place = p;
    _placedOn = screen;
    return null;
  }

  @override
  void onStart(double time) {
    _game.resume(_clock.value);
    _paused = false;
  }

  @override
  void onAgain() {
    _game = BeamGame(_tier, round);
    _jump = JumpDetector();
    _clock.value = 0;
    _paused = true;
    _ticked = null;
  }

  @override
  void onPlay(BodyFrame f) {
    if (_placedOn != screen) {
      // Gerät gedreht: neu hinstellen, die Runde geht danach weiter.
      _paused = true;
      _jump = JumpDetector();
      placeAgain();
      return;
    }
    _jump.feed(f);
    // Wann das Bild entstand, umgerechnet in Spielzeit.
    _offset = min(_offset, _elapsed - f.time);
    final lag = (_elapsed - f.time - _offset).clamp(0.0, 0.4) + _cameraLag;
    _game.rise(_clock.value - lag, _jump.rise);

    if (missing(f.time)) {
      _paused = true;
    } else if (_paused) {
      _paused = false;
      _game.resume(_clock.value);
    }
    final p = _place, hip = f.hip;
    if (p != null && hip != null && (hip.dx - p.x).abs() > p.leg * 0.75) {
      show('Zurück auf das Band!', happy: false, time: f.time);
    }
  }

  void _tick(Duration elapsed) {
    final now = elapsed.inMicroseconds / 1e6, step = now - _elapsed;
    _elapsed = now;
    if (stage != MotionStage.playing) {
      _paused = true;
      return;
    }
    if (_paused) return;
    _clock.value += min(step, 0.1);

    final next = _game.beams.where((b) => b.cleared == null).firstOrNull;
    // Ein Klick kündigt den Absprung an.
    if (next != null &&
        next != _ticked &&
        _clock.value > next.at - _tier.window - 0.15) {
      _ticked = next;
      widget.sound.play(Sfx.tick);
    }
    final result = _game.update(_clock.value);
    if (result != null) setState(() => _onResult(result));
  }

  void _onResult(BeamResult result) {
    final good = result == BeamResult.cleared;
    show(result.tip, happy: good, time: frame?.time ?? 0);
    widget.sound.play(good ? Sfx.star : Sfx.wrong);
    if (_game.over) {
      finish(_game.results.where((c) => c).length);
      return;
    }
    widget.sound
        .say(good ? '${_game.results.length}' : result.tip, interrupt: true);
  }

  @override
  String resultText(int good, int total) => good == total
      ? 'Alle $total Balken übersprungen!'
      : good == 0
          ? 'Du hast $total Balken geschafft!'
          : '$good von $total Balken übersprungen!';

  /// Beim Spielen steht das Kind in der Mitte, darunter ist Platz für das
  /// Band.
  @override
  Widget buildCamera(Widget camera) {
    final p = _place;
    final full = Offset.zero & screen;
    var rect = full;
    final aspect = frame?.aspect;
    if (aspect != null) {
      final fitted =
          applyBoxFit(BoxFit.contain, Size(aspect, 1), screen).destination;
      rect = Alignment.center.inscribe(fitted, full);
    }
    if (p != null && _onBelt) {
      final h = _scale(p), w = h * p.aspect;
      // Zur Mitte rücken, aber am Rand keine Lücke lassen.
      final left = (screen.width / 2 - p.x * h).clamp(screen.width - w, 0.0);
      rect = Rect.fromLTWH(left, _feet(p, h) - (1 - p.floor) * h, w, h);
    }
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        AnimatedPositioned.fromRect(
          duration: Duration(milliseconds: _onBelt ? 700 : 0),
          curve: Curves.easeInOut,
          rect: rect,
          child: camera,
        ),
      ],
    );
  }

  bool get _onBelt =>
      stage == MotionStage.countdown || stage == MotionStage.playing;

  /// Bildhöhe in Pixeln, bei der das Kind die richtige Größe hat.
  double _scale(_Place p) {
    final cover = _cover(p.aspect);
    return (screen.height * _childHeight / p.height).clamp(cover, cover * 2.5);
  }

  /// Wo die Füße stehen (Pixel), bei Bildhöhe [h]: etwas tiefer, wenn das
  /// Kamerabild sonst unten oder oben eine Lücke ließe.
  double _feet(_Place p, double h) => min(
        (screen.height - p.floor * h)
            .clamp(screen.height * _floorAt, screen.height * _floorMax),
        (1 - p.floor) * h,
      );

  @override
  Widget? buildScene() {
    final p = _place;
    if (p == null || !_onBelt) return null;
    final h = _scale(p);
    final left =
        (screen.width / 2 - p.x * h).clamp(screen.width - h * p.aspect, 0.0);
    return CustomPaint(
      painter: BeltPainter(
        view: BeltView(
          center: left + p.x * h,
          feet: _feet(p, h),
          leg: p.leg * h,
        ),
        tier: _tier,
        beams: stage == MotionStage.playing ? _game.beams : const [],
        time: () => _clock.value,
        repaint: _clock,
      ),
    );
  }

  @override
  Widget buildPlaying(double unit) => buildScore(
        unit,
        _game.results,
        // Hochkant ist über dem Kopf nur wenig Platz.
        flat: screen.height > screen.width,
      );
}
