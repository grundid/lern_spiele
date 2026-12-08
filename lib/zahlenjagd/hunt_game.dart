import 'dart:math';

import 'hunt_levels.dart';

/// Ergebnis eines Tipps auf die Hundertertafel.
enum HuntTap { ignored, wrong, correct, roundDone, finished, timeUp }

/// Spiellogik der Zahlenjagd (ohne Oberfläche).
///
/// Jede Runde beginnt bei 0. Angezeigt wird eine Zahl, die man zur aktuellen
/// Zahl addiert; das Ergebnis tippt man auf der Hundertertafel an. Die Zahlen
/// einer Runde ergeben zusammen genau die Zielzahl.
class HuntGame {
  HuntGame({required this.level, Random? rng}) : _rng = rng ?? Random() {
    _startRound();
  }

  /// Nach so vielen Fehlern bei einer Aufgabe wird das richtige Feld gezeigt.
  static const hintAfter = 2;

  final HuntLevel level;
  final Random _rng;

  int round = 0;
  int target = 0;
  int position = 0;
  int errors = 0;
  int wrongThisStep = 0;
  bool finished = false;

  /// Die Zeit für eine Aufgabe ist abgelaufen: Level verloren.
  bool lost = false;

  /// Zahlen dieser Runde und wie viele davon schon geschafft sind.
  List<int> addends = const [];
  int step = 0;

  /// Besuchte Zahlen dieser Runde, beginnend mit 0.
  final List<int> path = [0];

  int get addend => addends[step];
  int get expected => position + addend;
  bool get showHint => wrongThisStep >= hintAfter;

  int get stars => errors == 0
      ? 3
      : errors <= 2
          ? 2
          : 1;

  void _startRound() {
    target = level.targetFor(round, _rng);
    addends = level.addendsFor(target, _rng);
    step = 0;
    position = 0;
    wrongThisStep = 0;
    path
      ..clear()
      ..add(0);
  }

  /// Das Kind tippt auf [number] (1–100).
  HuntTap tap(int number) {
    if (finished || lost || step >= addends.length) return HuntTap.ignored;
    if (number != expected) {
      errors++;
      wrongThisStep++;
      return HuntTap.wrong;
    }
    return _advance();
  }

  /// Die Zeit für die Aufgabe ist abgelaufen: Das Level ist verloren.
  HuntTap timeUp() {
    if (finished || lost) return HuntTap.ignored;
    lost = true;
    return HuntTap.timeUp;
  }

  HuntTap _advance() {
    final number = expected;
    position = number;
    path.add(number);
    step++;
    wrongThisStep = 0;
    if (step < addends.length) return HuntTap.correct;
    if (round + 1 >= level.roundCount) {
      finished = true;
      return HuntTap.finished;
    }
    return HuntTap.roundDone;
  }

  /// Nach [HuntTap.roundDone]: nächste Zielzahl.
  void nextRound() {
    round++;
    _startRound();
  }
}
