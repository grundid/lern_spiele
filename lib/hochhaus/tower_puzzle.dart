/// Hochhausstadt: Regeln und Löser. Reines Dart, auch für den Generator.
library;

/// Von welcher Seite man in die Stadt schaut.
enum TowerSide { top, right, bottom, left }

/// Wie viele Hochhäuser man sieht, wenn man vom Anfang der Liste schaut.
int visibleTowers(List<int> heights) {
  var highest = 0;
  var count = 0;
  for (final h in heights) {
    if (h > highest) {
      highest = h;
      count++;
    }
  }
  return count;
}

/// Ein Rätsel: Randzahlen (0 = kein Hinweis) und vorgegebene Häuser.
class TowerPuzzle {
  const TowerPuzzle(
    this.size, {
    required this.top,
    required this.right,
    required this.bottom,
    required this.left,
    this.givens = const {},
  });

  final int size;

  /// Von links nach rechts.
  final List<int> top;
  final List<int> bottom;

  /// Von oben nach unten.
  final List<int> left;
  final List<int> right;

  /// Vorgegebene Höhen, Schlüssel = Zeile * size + Spalte.
  final Map<int, int> givens;

  List<int> clues(TowerSide side) => switch (side) {
        TowerSide.top => top,
        TowerSide.right => right,
        TowerSide.bottom => bottom,
        TowerSide.left => left,
      };

  /// Die Felder einer Reihe, von der Seite [side] aus gesehen.
  List<int> line(TowerSide side, int i) => [
        for (var k = 0; k < size; k++)
          switch (side) {
            TowerSide.top => k * size + i,
            TowerSide.bottom => (size - 1 - k) * size + i,
            TowerSide.left => i * size + k,
            TowerSide.right => i * size + size - 1 - k,
          },
      ];

  /// Löst das Rätsel nur mit Logik, Reihe für Reihe und ohne zu raten.
  /// Liefert null, wenn das nicht reicht. Gelingt es, ist die Lösung
  /// zugleich die einzige.
  TowerSolution? solve() {
    final n = size;
    final all = (1 << n) - 1;
    final masks = [
      for (var i = 0; i < n * n; i++)
        givens[i] == null ? all : 1 << (givens[i]! - 1),
    ];
    final perms = _permutations(n);
    var rounds = 0;
    while (true) {
      rounds++;
      final before = List.of(masks);
      for (var i = 0; i < n; i++) {
        for (final (front, back) in [
          (TowerSide.left, TowerSide.right),
          (TowerSide.top, TowerSide.bottom),
        ]) {
          final cells = line(front, i);
          final a = clues(front)[i];
          final b = clues(back)[i];
          final possible = List.filled(n, 0);
          perm:
          for (final p in perms) {
            for (var k = 0; k < n; k++) {
              if (before[cells[k]] & (1 << (p[k] - 1)) == 0) continue perm;
            }
            if (a != 0 && visibleTowers(p) != a) continue;
            if (b != 0 && visibleTowers(p.reversed.toList()) != b) continue;
            for (var k = 0; k < n; k++) {
              possible[k] |= 1 << (p[k] - 1);
            }
          }
          for (var k = 0; k < n; k++) {
            masks[cells[k]] &= possible[k];
          }
        }
      }
      if (masks.contains(0)) return null;
      if (masks.every((m) => m & (m - 1) == 0)) {
        return TowerSolution([for (final m in masks) m.bitLength], rounds);
      }
      var changed = false;
      for (var i = 0; i < masks.length; i++) {
        if (masks[i] != before[i]) changed = true;
      }
      if (!changed) return null;
    }
  }
}

class TowerSolution {
  const TowerSolution(this.heights, this.rounds);

  final List<int> heights;

  /// So viele Runden Nachdenken braucht der Löser (Maß für die
  /// Schwierigkeit).
  final int rounds;
}

final Map<int, List<List<int>>> _permCache = {};

List<List<int>> _permutations(int n) => _permCache.putIfAbsent(n, () {
      final out = <List<int>>[];
      void go(List<int> head) {
        if (head.length == n) {
          out.add(head);
          return;
        }
        for (var v = 1; v <= n; v++) {
          if (!head.contains(v)) go([...head, v]);
        }
      }

      go([]);
      return out;
    });
