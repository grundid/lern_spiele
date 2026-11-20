import 'dart:math';

import 'package:flutter/foundation.dart';

import '../logic/game_session.dart';
import '../logic/math_task.dart';

/// Ein Tor mit Ringen: eine Aufgabe und 2–3 Antworten nebeneinander.
class Gate {
  Gate({required this.task, required this.options, required this.z});

  final MathTask task;
  final List<int> options;

  /// Entfernung vor dem Raumschiff (Welteinheiten).
  double z;

  /// Seitliche Position der Ringe relativ zur Schluchtmitte.
  List<double> get laneOffsets =>
      options.length == 2 ? const [-0.75, 0.75] : const [-0.95, 0.0, 0.95];
}

enum GamePhase { running, paused, finished }

/// Ereignisse, auf die z. B. die Sound-Ausgabe reagiert.
enum GameEvent { correct, wrong, aimChanged, finished }

class AnswerFeedback {
  const AnswerFeedback({required this.correct, required this.text});
  final bool correct;
  final String text;
}

/// Spielzustand und -logik (unabhängig vom Zeichnen).
class CanyonGame extends ChangeNotifier {
  CanyonGame(this.session, {Random? random}) : _rng = random ?? Random();

  final GameSession session;
  final Random _rng;

  /// Fluggeschwindigkeit in Welteinheiten pro Sekunde.
  static const double speed = 10;

  /// Entfernung, in der ein neues Tor auftaucht (≈ 6 s Bedenkzeit).
  static const double spawnDistance = 62;

  /// Abstand Kamera → Raumschiff.
  static const double shipZ = 4;
  static const double maxLateral = 1.3;
  static const double canyonHalfWidth = 1.7;

  static const _praise = [
    'Super!',
    'Klasse!',
    'Richtig!',
    'Toll gemacht!',
    'Spitze!',
    'Genau!',
  ];

  GamePhase phase = GamePhase.running;
  double distance = 0;
  double time = 0;
  double shipLateral = 0;
  double lateralVelocity = 0;

  /// -1 = links, 0 = geradeaus, 1 = rechts.
  int steer = 0;

  Gate? gate;
  AnswerFeedback? feedback;

  /// Wird bei Spielereignissen aufgerufen (Treffer, Fehler, Zielwechsel …).
  void Function(GameEvent event)? onEvent;
  int? _lastAim;
  double _feedbackTimer = 0;
  double _spawnDelay = 1.0;

  /// Verlauf der Schlucht (Kurven) abhängig von der Strecke.
  static double centerX(double d) =>
      1.6 * sin(d * 0.017) + 0.7 * sin(d * 0.043 + 0.8);

  /// Bodenhöhe der Schlucht – die Flughöhe folgt automatisch.
  static double floorY(double d) =>
      1.3 * sin(d * 0.02) + 0.6 * sin(d * 0.055 + 1.3);

  static double flightY(double d) => floorY(d) + 1.1;

  double get shipD => distance + shipZ;
  double get shipWorldX => centerX(shipD) + shipLateral;

  void update(double dt) {
    if (phase != GamePhase.running) return;
    time += dt;
    distance += speed * dt;

    final target = steer * 2.8;
    lateralVelocity += (target - lateralVelocity) * min(1.0, dt * 10);
    shipLateral += lateralVelocity * dt;
    if (shipLateral.abs() > maxLateral) {
      shipLateral = shipLateral.sign * maxLateral;
      lateralVelocity = 0;
    }

    if (_feedbackTimer > 0) {
      _feedbackTimer -= dt;
      if (_feedbackTimer <= 0) feedback = null;
    }

    final g = gate;
    if (g == null) {
      _spawnDelay -= dt;
      if (_spawnDelay <= 0) _spawnGate();
    } else {
      g.z -= speed * dt;
      final aim = aimedLane;
      if (aim != _lastAim) {
        _lastAim = aim;
        onEvent?.call(GameEvent.aimChanged);
      }
      if (g.z <= 0) _passGate(g);
    }
    notifyListeners();
  }

  void pause() {
    if (phase != GamePhase.running) return;
    phase = GamePhase.paused;
    notifyListeners();
  }

  void resume() {
    if (phase != GamePhase.paused) return;
    phase = GamePhase.running;
    notifyListeners();
  }

  void _spawnGate() {
    final task = session.nextTask();
    if (task == null) {
      phase = GamePhase.finished;
      session.onFinished();
      onEvent?.call(GameEvent.finished);
      return;
    }
    gate = Gate(
      task: task,
      options: buildAnswerOptions(task, session.optionCount, _rng),
      z: spawnDistance,
    );
    _lastAim = aimedLane;
  }

  /// Index des Rings, auf den das Raumschiff gerade zielt: der Ring, dessen
  /// Mitte seitlich am nächsten liegt. Genau dieser Ring wird beim
  /// Durchfliegen gewertet und vorher im Bild hervorgehoben.
  int? get aimedLane {
    final g = gate;
    if (g == null) return null;
    final offsets = g.laneOffsets;
    var best = 0;
    for (var i = 1; i < offsets.length; i++) {
      if ((shipLateral - offsets[i]).abs() <
          (shipLateral - offsets[best]).abs()) {
        best = i;
      }
    }
    return best;
  }

  void _passGate(Gate g) {
    // Der anvisierte Ring zählt – Danebenfliegen gibt es nicht.
    final correct = g.options[aimedLane!] == g.task.result;
    session.answer(g.task, correct: correct);
    onEvent?.call(correct ? GameEvent.correct : GameEvent.wrong);
    feedback = AnswerFeedback(
      correct: correct,
      text: correct
          ? _praise[_rng.nextInt(_praise.length)]
          : '${g.task.label} = ${g.task.result}',
    );
    _feedbackTimer = correct ? 1.2 : 2.8;
    gate = null;
    _spawnDelay = correct ? 0.3 : 1.6;
  }
}
