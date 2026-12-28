import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../bewegung/body.dart';
import '../bewegung/motion_game.dart';
import 'jack_art.dart';
import 'jack_counter.dart';
import 'jack_progress.dart';

/// Eine Runde Hampelmänner vor der Kamera.
class JackGameScreen extends MotionGameScreen {
  const JackGameScreen({
    super.key,
    required super.round,
    required this.progress,
    required super.sound,
    required super.source,
  });

  @override
  final JackProgress progress;

  @override
  State<JackGameScreen> createState() => _JackGameScreenState();
}

class _JackGameScreenState extends MotionGameState<JackGameScreen> {
  /// Tipps werden höchstens so oft vorgelesen (Sekunden).
  static const _tipPause = 4.0;

  JackTier get _tier => widget.progress.tier;
  late JackCounter _counter = JackCounter(_tier);
  final List<bool> _jacks = [];
  double _lastTip = -99;

  @override
  Gradient get background => jackBackground;

  @override
  String? placeProblem(BodyFrame f) {
    _counter.feed(f);
    return _counter.closedNow ? null : 'Füße zusammen, Arme runter';
  }

  @override
  void onStart(double time) => _counter = JackCounter(_tier);

  @override
  void onAgain() {
    _jacks.clear();
    _counter = JackCounter(_tier);
  }

  @override
  void onPlay(BodyFrame f) {
    final jack = _counter.feed(f);
    if (jack == null) return;
    final tip = jack.clean ? 'Super!' : jack.flaws.first.tip;
    show(tip, happy: jack.clean, time: f.time);
    if (jack.counts) {
      _jacks.add(jack.clean);
      widget.sound.play(jack.clean ? Sfx.star : Sfx.tick);
    }
    if (_jacks.length >= round) {
      finish(_jacks.where((c) => c).length);
      return;
    }
    // Einen Tipp statt der Zahl, aber nicht bei jedem Sprung.
    if (!jack.clean && f.time - _lastTip > _tipPause) {
      _lastTip = f.time;
      widget.sound.say(tip, interrupt: true);
    } else if (jack.counts) {
      widget.sound.say('${_jacks.length}', interrupt: true);
    }
  }

  @override
  String resultText(int good, int total) => good == total
      ? 'Alle $total waren sauber!'
      : good == 0
          ? 'Du hast $total Hampelmänner gemacht!'
          : '$good von $total waren sauber!';

  @override
  Widget buildPlaying(double unit) => buildScore(unit, _jacks);
}
