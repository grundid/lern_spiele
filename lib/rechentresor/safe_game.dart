import 'dart:math';

import 'safe_levels.dart';

/// Ergebnis, wenn das Zahlenrad stehen bleibt.
enum SafeTry { ignored, correct, roundDone, finished }

/// Spiellogik des Rechentresors (ohne Oberfläche).
///
/// Die Zahlen stehen untereinander. Spalte für Spalte, bei den Einern
/// beginnend, dreht man das Rad auf die Summe der Spalte samt Übertrag.
/// Die Einerziffer kommt ins Ergebnis, die Zehnerziffer als Übertrag in die
/// nächste Spalte; in der letzten Spalte kommen beide ins Ergebnis.
class SafeGame {
  SafeGame({required this.level, Random? rng}) : _rng = rng ?? Random() {
    _startRound();
  }

  final SafeLevel level;
  final Random _rng;

  int round = 0;
  bool finished = false;

  /// Die Zahlen der Aufgabe, von oben nach unten.
  List<int> numbers = const [];

  /// Aktive Spalte (0 = Einer). Ist sie gleich [columns], ist die Runde fertig.
  int column = 0;

  /// Bereits ausgerechnete Überträge (Index = Spalte, in die sie gehen).
  late List<int?> carries;

  /// Bereits ausgerechnete Ergebnisziffern (eine Stelle mehr als [columns]).
  late List<int?> result;

  int get columns => columnCount(numbers);
  int get sum => numbers.fold(0, (a, b) => a + b);
  bool get roundDone => column >= columns;

  /// Größte Zahl auf dem Rad: 19 bei zwei, 29 bei drei Zahlen.
  int get wheelMax => numbers.length * 10 - 1;

  /// Ziffer der Zahl [row] in Spalte [col] (null, wenn sie fehlt).
  int? digit(int row, int col) => digitAt(numbers[row], col);

  /// Summe, die in der aktiven Spalte eingestellt werden muss.
  int get expected {
    var s = carries[column] ?? 0;
    for (final n in numbers) {
      s += digitAt(n, column) ?? 0;
    }
    return s;
  }

  /// Fehler werden nicht gezählt: Wer alle Tresore knackt, bekommt alle
  /// drei Sterne.
  int get stars => 3;

  void _startRound() {
    numbers = level.taskFor(_rng);
    column = 0;
    carries = List.filled(columns, null);
    result = List.filled(columns + 1, null);
  }

  /// Das Rad der aktiven Spalte ist auf [value] stehen geblieben.
  SafeTry settle(int value) {
    if (finished || roundDone) return SafeTry.ignored;
    final want = expected;
    // Eine falsche Zahl zählt nicht als Fehler: Das Kind dreht einfach
    // weiter, bis es klickt.
    if (value != want) return SafeTry.ignored;
    result[column] = want % 10;
    if (column + 1 < columns) {
      carries[column + 1] = want ~/ 10;
    } else if (want >= 10) {
      result[column + 1] = want ~/ 10;
    }
    column++;
    if (!roundDone) return SafeTry.correct;
    if (round + 1 >= level.rounds) {
      finished = true;
      return SafeTry.finished;
    }
    return SafeTry.roundDone;
  }

  /// Nach [SafeTry.roundDone]: nächste Aufgabe.
  void nextRound() {
    round++;
    _startRound();
  }
}
