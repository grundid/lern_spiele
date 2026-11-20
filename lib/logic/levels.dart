import 'math_task.dart';

/// Wie oft jede Aufgabe richtig gelöst werden muss.
const int requiredCorrectPerTask = 3;

/// Ein Reihen-Level: Level n übt die n-er Reihe (n × 1 … n × 10).
class LevelDef {
  const LevelDef({
    required this.number,
    required this.row,
    required this.optionCount,
  });

  final int number;
  final int row;

  /// Anzahl der Ringe (Antwortmöglichkeiten) pro Aufgabe.
  final int optionCount;

  String get title => '${row}er-Reihe';

  /// Die 10 Aufgabenpaare dieses Levels, z. B. für Reihe 3:
  /// 1×3, 2×3, 3×3, 3×4 … 3×10.
  List<String> get pairKeys =>
      [for (var k = 1; k <= 10; k++) MathTask(row, k).pairKey];
}

/// Die ersten 10 Level: das kleine 1×1, jeweils eine Reihe.
/// Bonus-Level (gemischte Reihen) können später ergänzt werden.
final List<LevelDef> levels = [
  for (var n = 1; n <= 10; n++)
    LevelDef(number: n, row: n, optionCount: n <= 2 ? 2 : 3),
];
