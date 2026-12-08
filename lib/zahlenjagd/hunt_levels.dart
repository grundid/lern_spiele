import 'dart:math';

/// Größte Zahl, die in der Zahlenjagd addiert wird.
const huntMaxAddend = 19;

/// Ein Level der Zahlenjagd: Von 0 aus springt man mit den vorgegebenen
/// Zahlen über die Hundertertafel, bis man die Zielzahl erreicht.
class HuntLevel {
  const HuntLevel({
    required this.number,
    required this.badge,
    required this.min,
    required this.max,
    this.targets = const [],
    this.rounds = 3,
    this.tip,
  }) : assert(min <= max && max <= huntMaxAddend);

  final int number;

  /// Kurzbeschreibung auf der Karte, z. B. „+2“ oder „+1 … 9“.
  final String badge;

  /// Kleinste und größte Zahl, die addiert wird. Bei [min] == [max] ist es
  /// immer dieselbe Zahl („immer +3“).
  final int min;
  final int max;

  /// Feste Zielzahlen, eine pro Runde. Leer: Zielzahlen werden gewürfelt.
  final List<int> targets;

  /// Anzahl der Runden (bei festen Zielzahlen deren Anzahl).
  final int rounds;

  /// Hilfe für das Feld, z. B. wie man +10 auf der Tafel findet.
  final String? tip;

  /// Zeit pro Aufgabe: in den Übungsleveln 10, im Masterlevel 5 Sekunden.
  int get secondsPerTask => isMaster ? 5 : 10;

  bool get fixedStep => min == max;
  bool get isMaster => targets.isEmpty;
  int get roundCount => isMaster ? rounds : targets.length;

  /// Zielzahl der Runde [round] (für den Masterlevel gewürfelt).
  int targetFor(int round, Random rng) =>
      isMaster ? 40 + rng.nextInt(61) : targets[round];

  /// Zahlen, die zusammen genau [target] ergeben, jede zwischen [min] und
  /// [max].
  List<int> addendsFor(int target, Random rng) {
    if (fixedStep) {
      assert(target % min == 0);
      return List.filled(target ~/ min, min);
    }
    final result = <int>[];
    var rest = target;
    while (rest > 0) {
      if (rest <= max) {
        result.add(rest);
        break;
      }
      // Nur Zahlen, nach denen der Rest 0 oder mindestens [min] ist.
      final options = [
        for (var a = min; a <= max; a++)
          if (rest - a >= min) a,
      ];
      final a = options[rng.nextInt(options.length)];
      result.add(a);
      rest -= a;
    }
    return result;
  }
}

const huntLevels = [
  HuntLevel(number: 1, badge: '+2', min: 2, max: 2, targets: [10, 16, 20]),
  HuntLevel(number: 2, badge: '+3', min: 3, max: 3, targets: [12, 21, 30]),
  HuntLevel(number: 3, badge: '+4', min: 4, max: 4, targets: [20, 32, 40]),
  HuntLevel(number: 4, badge: '+5', min: 5, max: 5, targets: [20, 35, 50]),
  HuntLevel(
    number: 5,
    badge: '+10',
    min: 10,
    max: 10,
    targets: [40, 70, 100],
    tip: '+10 ist genau eine Reihe nach unten.',
  ),
  HuntLevel(
    number: 6,
    badge: '+9',
    min: 9,
    max: 9,
    targets: [27, 45, 63],
    tip: '+9: eine Reihe nach unten und eins zurück.',
  ),
  HuntLevel(
    number: 7,
    badge: '+11',
    min: 11,
    max: 11,
    targets: [33, 55, 77],
    tip: '+11: eine Reihe nach unten und eins weiter.',
  ),
  HuntLevel(
    number: 8,
    badge: '+1 … 9',
    min: 1,
    max: 9,
    targets: [24, 35, 47],
  ),
  HuntLevel(
    number: 9,
    badge: '+10 … 19',
    min: 10,
    max: 19,
    targets: [45, 62, 80],
    tip: 'Erst eine Reihe nach unten, dann die Einer weiter.',
  ),
  HuntLevel(
    number: 10,
    badge: 'Master',
    min: 1,
    max: huntMaxAddend,
    rounds: 5,
  ),
];
