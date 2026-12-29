import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../bewegung/body.dart';
import '../bewegung/floor_game.dart';
import '../bewegung/jump.dart';
import '../bewegung/motion_game.dart';
import '../bewegung/move_progress.dart';
import '../bewegung/voice.dart';
import '../duell/duel_link.dart';
import 'puck_game.dart';
import 'puck_painter.dart';
import 'puck_progress.dart';

/// Ein Duell gegen das Kind am anderen Gerät. Jedes sieht nur sich selbst
/// und den Puck, der auf es zukommt.
class PuckGameScreen extends MotionGameScreen {
  PuckGameScreen({
    super.key,
    required this.link,
    required this.me,
    required this.progress,
    required super.sound,
    required super.source,
  }) : super(round: _goal(link.setup['punkte']));

  final DuelLink link;
  final DuelPlayer me;

  @override
  final PuckProgress progress;

  static int _goal(Object? wanted) =>
      PuckProgress.goals.contains(wanted) ? wanted! as int : 5;

  @override
  State<PuckGameScreen> createState() => _PuckGameScreenState();
}

class _PuckGameScreenState extends FloorGameState<PuckGameScreen> {
  /// So weit geht das Feld höchstens und mindestens zu jeder Seite
  /// (Beinlängen).
  static const _halfMax = 1.5;
  static const _halfMin = 0.8;

  /// So viel Platz braucht der Körper neben dem Feld.
  static const _body = 0.5;

  StreamSubscription<DuelMessage>? _messages;

  /// Das wievielte Spiel mit dieser Verbindung; steht in jeder Nachricht,
  /// damit verspätete aus dem vorigen nicht stören.
  int _match = 1;
  late PuckGame _game = _newGame();
  bool _peerReady = false;
  bool _peerHere = true;
  bool _started = false;
  bool _gone = false;
  double _half = _halfMax;
  double _hitAt = -10;
  bool _ticked = false;

  PuckTier get _tier => widget.progress.tier;
  String get _peer => widget.link.peer.name;

  /// Abwechselnd fängt an, wer das Spiel eröffnet hat, und das andere Kind.
  PuckGame _newGame() => PuckGame(
        tier: _tier,
        goal: round,
        serves: _match.isOdd == widget.link.host,
      );

  @override
  void initState() {
    super.initState();
    _messages = widget.link.messages.listen(_onMessage, onDone: _onGone);
  }

  @override
  void dispose() {
    _messages?.cancel();
    widget.link.close();
    super.dispose();
  }

  // Verbindung

  void _send(String type, [DuelMessage more = const {}]) =>
      widget.link.send({'t': type, 'm': _match, ...more});

  void _onMessage(DuelMessage m) {
    if (!mounted || stage == MotionStage.problem) return;
    final match = m['m'];
    if (match is! int) return;
    if (m['t'] == 'again') {
      if (match == _match + 1 && stage == MotionStage.done) _again();
      return;
    }
    if (match != _match) return;
    setState(() {
      switch (m['t']) {
        case 'ready':
          _peerReady = m['v'] == true;
        case 'here':
          _peerHere = m['v'] == true;
        case 'shot':
          final shot = PuckShot.fromOther(m);
          if (shot == null) return;
          _game.receive(shot, clock.value);
          _peerHere = true;
          _ticked = false;
        case 'miss':
          final n = m['n'];
          if (n is! int || n <= _game.points || n > _game.goal) return;
          if (stage == MotionStage.done) return;
          _game.points = n;
          widget.sound.play(Sfx.cheer);
          if (_game.over) {
            _finish();
          } else {
            show('Punkt für dich!', happy: true, time: frame?.time ?? 0);
            widget.sound.say('Punkt für dich! $_score', interrupt: true);
          }
      }
    });
  }

  void _onGone() {
    if (!mounted || stage == MotionStage.problem) return;
    setState(() {
      _gone = true;
      if (stage != MotionStage.done) {
        fail('Die Verbindung zu $_peer ist weg.', Icons.wifi_off_rounded);
      }
    });
  }

  // Ablauf

  String get _score => '${_game.points} zu ${_game.misses}';

  @override
  String? spotProblem(FloorPlace p) {
    final view = viewOf(p);
    double legs(double pixels) => pixels / view.leg - _body;
    if (legs(screen.width / 2) < _halfMin) return 'Geh etwas weiter zurück';
    final room = legs(min(view.center, screen.width - view.center));
    if (room < _halfMin) return 'Stell dich mehr in die Mitte';
    _half = min(_halfMax, room);
    return null;
  }

  @override
  double get sideRoom => 2;

  @override
  void onPlaced(bool placed) {
    if (_started) {
      _send('here', {'v': placed});
      return;
    }
    _send('ready', {'v': placed});
    if (placed && !_peerReady) widget.sound.say(hold!, interrupt: true);
  }

  @override
  String? get hold =>
      _started || _peerReady ? null : 'Super! Jetzt warten wir auf $_peer';

  @override
  void onStart(double time) {
    super.onStart(time);
    final first = !_started;
    _started = true;
    if (first) {
      widget.sound.say(_game.phase == PuckPhase.resting
          ? 'Du fängst an! Spring auf den Puck!'
          : '$_peer fängt an.');
    }
  }

  @override
  void onResume() {
    _game.resume(clock.value);
    _ticked = false;
  }

  @override
  void onHere(bool here) => _send('here', {'v': here});

  @override
  void onBody(BodyFrame f, double at, Landing? landing) {
    final p = place;
    if (landing == null || p == null) return;
    final feet = [
      for (final j in const [Joint.leftAnkle, Joint.rightAnkle])
        if (f.at(j) case final a?) (a.dx - p.x) / p.leg,
      // Sind die Füße verwischt, hilft die Hüfte.
      if (f.hip case final h?) (h.dx - p.x) / p.leg,
    ];
    if (feet.isEmpty) return;
    final shot = _game.land(
      landing,
      at,
      left: (feet.reduce(min) - _tier.reach) / _half,
      right: (feet.reduce(max) + _tier.reach) / _half,
    );
    if (shot == null) {
      widget.sound.play(Sfx.hop);
      return;
    }
    _send('shot', shot.toJson());
    widget.sound.play(_jumpSound(shot));
    show(
      shot.soft
          ? 'Los geht’s!'
          : shot.power > 0.75
              ? 'Wow, was für ein Sprung!'
              : 'Getroffen!',
      happy: true,
      time: f.time,
    );
  }

  /// Je höher der Sprung, desto mehr Wumms.
  static Sfx _jumpSound(PuckShot shot) => shot.soft
      ? Sfx.puckStart
      : shot.power > 0.75
          ? Sfx.puckHigh
          : shot.power > 0.35
              ? Sfx.puckMid
              : Sfx.puckLow;

  @override
  void onTick() {
    final now = clock.value;
    if (_game.hitsWall(now)) widget.sound.play(Sfx.puckWall);
    // Ein Klick kündigt den Absprung an.
    if (!_ticked && _game.phase == PuckPhase.coming && _game.ready(now)) {
      _ticked = true;
      widget.sound.play(Sfx.tick);
    }
    final result = _game.update(now);
    if (result != null) setState(() => _onResult(result, now));
  }

  void _onResult(PuckResult result, double now) {
    show(result.tip, happy: false, time: frame?.time ?? 0);
    if (result == PuckResult.stopped) {
      // Beim zweiten Mal hintereinander buht das Publikum.
      widget.sound.play(_game.stops > 1 ? Sfx.boo : Sfx.aim);
      widget.sound.say(result.tip, interrupt: true);
      return;
    }
    _hitAt = now;
    _send('miss', {'n': _game.misses});
    widget.sound.play(Sfx.puckBack);
    if (_game.over) {
      _finish();
    } else {
      widget.sound.say('$_score. ${result.tip}', interrupt: true);
    }
  }

  void _finish() => finish(_game.points);

  @override
  String get idleText => switch (_game.phase) {
        PuckPhase.resting => 'Spring auf den Puck!',
        PuckPhase.coming => 'Der Puck kommt!',
        PuckPhase.away => _peerHere ? '$_peer ist dran' : '$_peer ist kurz weg',
      };

  // Ende

  @override
  String resultText(int good, int total) => _game.won
      ? 'Du hast $_score gewonnen!'
      : '$_peer hat ${_game.misses} zu ${_game.points} gewonnen.';

  @override
  String doneSpeech() => [
        resultText(_game.points, round),
        if (VoiceEar.instance.works) 'Sag nochmal oder fertig.',
      ].join(' ');

  /// Beide spielen noch einmal; das andere Gerät macht von allein mit.
  void _again() {
    if (_gone) return;
    setState(() {
      _match++;
      restart();
    });
  }

  void _askAgain() {
    if (_gone) return;
    widget.link.send({'t': 'again', 'm': _match + 1});
    _again();
  }

  @override
  void onAgain() {
    super.onAgain();
    _game = _newGame();
    _peerReady = _started = _ticked = false;
    _peerHere = true;
    _hitAt = -10;
  }

  @override
  bool onWish(MotionWish<MoveTier> wish) {
    if (stage != MotionStage.done) return false;
    switch (wish.word) {
      case MotionWord.again || MotionWord.next || MotionWord.yes when !_gone:
        _askAgain();
      case MotionWord.done || MotionWord.no:
        Navigator.of(context).pop();
      default:
        return false;
    }
    return true;
  }

  @override
  Widget buildDone() {
    final next = widget.progress.nextTier;
    return panel([
      Text(_game.won ? 'Gewonnen!' : 'Gut gekämpft!',
          style: MotionGameState.titleStyle),
      buildStars(),
      _scoreRow(1),
      const SizedBox(height: 8),
      Text(
        _gone ? '$_peer hat aufgehört.' : resultText(_game.points, round),
        textAlign: TextAlign.center,
        style: MotionGameState.textStyle,
      ),
      if (!_gone) ...[
        button('Nochmal', _askAgain),
        if (next != null)
          button('Nochmal als ${next.label}', () {
            widget.progress.riseTo(next);
            _askAgain();
          }, main: false),
      ],
      button('Fertig', () => Navigator.of(context).pop(), main: _gone),
      const SizedBox(height: 14),
      VoiceBar<MoveTier>(
        progress: widget.progress,
        active: listening,
        hint: _gone ? 'Sag „Fertig“.' : 'Sag „Nochmal“ oder „Fertig“.',
        onWish: onWish,
      ),
    ]);
  }

  // Anzeige

  @override
  Gradient get background => puckBackground;

  /// Spielstand mit beiden Tieren, [unit] vergrößert ihn.
  Widget _scoreRow(double unit) {
    Widget side(String avatar, int points) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(avatar, style: TextStyle(fontSize: 40 * unit)),
            SizedBox(width: 8 * unit),
            Text(
              '$points',
              style: TextStyle(
                fontSize: 64 * unit,
                height: 1.1,
                fontWeight: FontWeight.w900,
                color: Colors.amber,
              ),
            ),
          ],
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        side(widget.me.avatar, _game.points),
        SizedBox(width: 24 * unit),
        side(widget.link.peer.avatar, _game.misses),
      ],
    );
  }

  @override
  Widget buildPlaying(double unit) => Container(
        padding: EdgeInsets.symmetric(horizontal: unit * 3),
        decoration: BoxDecoration(
          color: Colors.black45,
          borderRadius: BorderRadius.circular(unit * 4),
        ),
        child: _scoreRow(unit * 0.2),
      );

  @override
  Widget buildFloor(FloorView view) => CustomPaint(
        painter: PuckPainter(
          view: view,
          half: _half,
          repaint: clock,
          scene: (near) {
            if (stage != MotionStage.playing) return const PuckScene();
            final now = clock.value;
            return PuckScene(
              puck: _game.spot(now, near: near, back: PuckPainter.back),
              target: _tier.marker && _game.phase == PuckPhase.coming
                  ? _game.targetX
                  : null,
              ready: _game.ready(now),
              hit: (1 - (now - _hitAt) / 0.8).clamp(0.0, 1.0),
            );
          },
        ),
      );
}
