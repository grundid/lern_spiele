import 'dart:math';

/// Wie oft in einer Aufgabe ein Übertrag vorkommt.
enum SafeCarry {
  /// Keine Spalte ergibt 10 oder mehr.
  none,

  /// Mindestens eine Spalte hat einen Übertrag.
  some,
}

/// Ein Level des Rechentresors.
class SafeLevel {
  const SafeLevel({
    required this.number,
    required this.example,
    required this.minRows,
    required this.maxRows,
    required this.minDigits,
    required this.maxDigits,
    required this.carry,
    this.rounds = 10,
    this.master = false,
    required this.tip,
  });

  final int number;

  /// Beispielaufgabe für die Levelkarte.
  final List<int> example;

  /// Anzahl der Zahlen, die addiert werden (2 oder 3).
  final int minRows;
  final int maxRows;

  /// Stellenzahl der Zahlen.
  final int minDigits;
  final int maxDigits;

  final SafeCarry carry;
  final int rounds;
  final bool master;
  final String tip;

  /// Erzeugt eine Aufgabe: die Zahlen, die untereinander addiert werden.
  ///
  /// Keine Spalte ergibt 0 (dann gäbe es nichts zu drehen).
  List<int> taskFor(Random rng) {
    while (true) {
      final rows = minRows + rng.nextInt(maxRows - minRows + 1);
      final digits = minDigits + rng.nextInt(maxDigits - minDigits + 1);
      final numbers = carry == SafeCarry.none
          ? _withoutCarry(rows, digits, rng)
          : [
              for (var r = 0; r < rows; r++)
                _randomNumber(
                  // Im Master dürfen die Zahlen verschieden lang sein,
                  // die erste hat immer die volle Länge.
                  master && r > 0 ? 2 + rng.nextInt(digits - 1) : digits,
                  rng,
                ),
            ];
      final carries = columnCarries(numbers);
      final hasCarry = carries.any((c) => c > 0);
      if (carry == SafeCarry.some && !hasCarry) continue;
      if (carry == SafeCarry.none && hasCarry) continue;
      if (columnSums(numbers).contains(0)) continue;
      return numbers;
    }
  }

  static int _randomNumber(int digits, Random rng) {
    var n = 1 + rng.nextInt(9);
    for (var i = 1; i < digits; i++) {
      n = n * 10 + rng.nextInt(10);
    }
    return n;
  }

  /// Zahlen, deren Ziffern in jeder Spalte zusammen höchstens 9 ergeben.
  static List<int> _withoutCarry(int rows, int digits, Random rng) {
    final numbers = List.filled(rows, 0);
    var place = 1;
    for (var col = 0; col < digits; col++) {
      final leading = col == digits - 1;
      var budget = 9;
      for (var r = 0; r < rows; r++) {
        final low = leading ? 1 : 0;
        // Platz für die Mindestziffern der übrigen Zahlen lassen.
        final high = budget - (rows - 1 - r) * low;
        final d = low + rng.nextInt(high - low + 1);
        budget -= d;
        numbers[r] += d * place;
      }
      place *= 10;
    }
    return numbers;
  }
}

/// Ziffer von [n] an der Stelle [col] (0 = Einer) oder null, wenn [n] so
/// viele Stellen nicht hat.
int? digitAt(int n, int col) {
  final s = '$n';
  if (col >= s.length) return null;
  return s.codeUnitAt(s.length - 1 - col) - 48;
}

/// Stellenzahl der längsten Zahl.
int columnCount(List<int> numbers) =>
    numbers.map((n) => '$n'.length).reduce(max);

/// Übertrag, der in jede Spalte hineingeht (Index 0 = Einer, immer 0).
List<int> columnCarries(List<int> numbers) {
  final cols = columnCount(numbers);
  final carries = List.filled(cols, 0);
  for (var c = 0; c < cols; c++) {
    final sum =
        carries[c] + numbers.fold<int>(0, (a, n) => a + (digitAt(n, c) ?? 0));
    if (c + 1 < cols) carries[c + 1] = sum ~/ 10;
  }
  return carries;
}

/// Summe jeder Spalte samt Übertrag – das, was man am Rad einstellt.
List<int> columnSums(List<int> numbers) {
  final carries = columnCarries(numbers);
  return [
    for (var c = 0; c < carries.length; c++)
      carries[c] + numbers.fold<int>(0, (a, n) => a + (digitAt(n, c) ?? 0)),
  ];
}

const safeLevels = [
  SafeLevel(
    number: 1,
    example: [24, 35],
    minRows: 2,
    maxRows: 2,
    minDigits: 2,
    maxDigits: 2,
    carry: SafeCarry.none,
    tip: 'Fang ganz rechts bei den Einern an.',
  ),
  SafeLevel(
    number: 2,
    example: [38, 47],
    minRows: 2,
    maxRows: 2,
    minDigits: 2,
    maxDigits: 2,
    carry: SafeCarry.some,
    tip: 'Ist die Summe 10 oder mehr, wandert die Zehnerziffer als '
        'Übertrag in die nächste Spalte.',
  ),
  SafeLevel(
    number: 3,
    example: [324, 152],
    minRows: 2,
    maxRows: 2,
    minDigits: 3,
    maxDigits: 3,
    carry: SafeCarry.none,
    tip: 'Einer, Zehner, Hunderter – Spalte für Spalte.',
  ),
  SafeLevel(
    number: 4,
    example: [478, 356],
    minRows: 2,
    maxRows: 2,
    minDigits: 3,
    maxDigits: 3,
    carry: SafeCarry.some,
    tip: 'Vergiss den kleinen Übertrag nicht!',
  ),
  SafeLevel(
    number: 5,
    example: [2658, 1474],
    minRows: 2,
    maxRows: 2,
    minDigits: 4,
    maxDigits: 4,
    carry: SafeCarry.some,
    tip: 'Jetzt mit Tausendern.',
  ),
  SafeLevel(
    number: 6,
    example: [23, 41, 35],
    minRows: 3,
    maxRows: 3,
    minDigits: 2,
    maxDigits: 2,
    carry: SafeCarry.some,
    tip: 'Drei Zahlen: Rechne alle Ziffern der Spalte zusammen.',
  ),
  SafeLevel(
    number: 7,
    example: [247, 315, 128],
    minRows: 3,
    maxRows: 3,
    minDigits: 3,
    maxDigits: 3,
    carry: SafeCarry.some,
    tip: 'Der Übertrag kann jetzt auch 2 sein.',
  ),
  SafeLevel(
    number: 8,
    example: [1342, 2516, 3128],
    minRows: 3,
    maxRows: 3,
    minDigits: 4,
    maxDigits: 4,
    carry: SafeCarry.some,
    tip: 'Drei Zahlen mit Tausendern – du schaffst das!',
  ),
  SafeLevel(
    number: 9,
    example: [],
    minRows: 2,
    maxRows: 3,
    minDigits: 3,
    maxDigits: 4,
    carry: SafeCarry.some,
    rounds: 20,
    master: true,
    tip: 'Zufällige Aufgaben mit zwei oder drei Zahlen.',
  ),
];
