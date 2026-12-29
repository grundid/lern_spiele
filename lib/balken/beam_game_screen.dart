import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../bewegung/body.dart';
import '../bewegung/floor_game.dart';
import '../bewegung/jump.dart';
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

class _BeamGameScreenState extends FloorGameState<BeamGameScreen> {
  BeamTier get _tier => widget.progress.tier;
  late BeamGame _game = BeamGame(_tier, round);
  Beam? _ticked;

  @override
  Gradient get background => beamBackground;

  @override
  void onResume() => _game.resume(clock.value);

  @override
  void onAgain() {
    super.onAgain();
    _game = BeamGame(_tier, round);
    _ticked = null;
  }

  @override
  void onBody(BodyFrame f, double at, Landing? landing) {
    _game.rise(at, jump.rise);
    final p = place, hip = f.hip;
    if (p != null && hip != null && (hip.dx - p.x).abs() > p.leg * 0.75) {
      show('Zurück auf das Band!', happy: false, time: f.time);
    }
  }

  @override
  void onTick() {
    final next = _game.beams.where((b) => b.cleared == null).firstOrNull;
    // Ein Klick kündigt den Absprung an.
    if (next != null &&
        next != _ticked &&
        clock.value > next.at - _tier.window - 0.15) {
      _ticked = next;
      widget.sound.play(Sfx.tick);
    }
    final result = _game.update(clock.value);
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

  @override
  Widget buildFloor(FloorView view) => CustomPaint(
        painter: BeltPainter(
          view: view,
          tier: _tier,
          beams: stage == MotionStage.playing ? _game.beams : const [],
          time: () => clock.value,
          repaint: clock,
        ),
      );

  @override
  Widget buildPlaying(double unit) => buildScore(
        unit,
        _game.results,
        // Hochkant ist über dem Kopf nur wenig Platz.
        flat: screen.height > screen.width,
      );
}
