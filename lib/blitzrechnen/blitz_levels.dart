import '../logic/math_task.dart';

/// Ein Level von Blitzrechnen: alle 100 Aufgaben des kleinen oder großen
/// Einmaleins mit einer festen Zeit pro Aufgabe.
class BlitzLevel {
  const BlitzLevel({
    required this.number,
    required this.big,
    required this.seconds,
    this.master = false,
  });

  /// Fortlaufende Nummer über beide Abschnitte (für den Fortschritt).
  final int number;

  /// Großes Einmaleins (11–20 × 1–10) statt kleinem (1–10 × 1–10).
  final bool big;

  /// Zeit pro Aufgabe in Sekunden.
  final int seconds;
  final bool master;

  /// Nummer innerhalb des Abschnitts (1–5, dann Master).
  int get numberInSection =>
      number - blitzLevels.indexWhere((l) => l.big == big);

  String get title => master ? 'Master' : 'Level $numberInSection';

  String get section => big ? 'Großes Einmaleins' : 'Kleines Einmaleins';

  /// Alle 100 Aufgaben des Abschnitts.
  List<MathTask> get tasks => [
        for (var a = big ? 11 : 1; a <= (big ? 20 : 10); a++)
          for (var b = 1; b <= 10; b++) MathTask(a, b),
      ];
}

const blitzLevels = [
  BlitzLevel(number: 1, big: false, seconds: 10),
  BlitzLevel(number: 2, big: false, seconds: 8),
  BlitzLevel(number: 3, big: false, seconds: 6),
  BlitzLevel(number: 4, big: false, seconds: 5),
  BlitzLevel(number: 5, big: false, seconds: 4),
  BlitzLevel(number: 6, big: false, seconds: 3, master: true),
  BlitzLevel(number: 7, big: true, seconds: 15),
  BlitzLevel(number: 8, big: true, seconds: 12),
  BlitzLevel(number: 9, big: true, seconds: 10),
  BlitzLevel(number: 10, big: true, seconds: 8),
  BlitzLevel(number: 11, big: true, seconds: 6),
  BlitzLevel(number: 12, big: true, seconds: 5, master: true),
];
