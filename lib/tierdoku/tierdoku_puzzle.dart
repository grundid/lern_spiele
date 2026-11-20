import 'dart:math';

/// Ein TierDoku-Rätsel: ein quadratisches Feld, aufgeteilt in farbige
/// Bereiche. In jede Zeile, jede Spalte und jeden Bereich gehört genau ein
/// Tier, und Tiere dürfen sich nicht berühren – auch nicht diagonal.
class TierDokuPuzzle {
  TierDokuPuzzle(this.size, this.regions, this.solution);

  /// Aus gespeicherter Form: eine Zeichenkette pro Zeile, ein Buchstabe
  /// (A, B, …) pro Zelle als Farbbereich.
  factory TierDokuPuzzle.parse(List<String> rows, List<int> solution) =>
      TierDokuPuzzle(
        rows.length,
        [for (final r in rows) r.codeUnits.map((u) => u - 65).toList()],
        solution,
      );

  final int size;

  /// regions[row][col] = Nummer des Farbbereichs (0 … size-1).
  final List<List<int>> regions;

  /// solution[row] = Spalte des Tiers in dieser Zeile.
  final List<int> solution;

  bool isAnimal(int row, int col) => solution[row] == col;

  /// Ob zwei Zellen sich gegenseitig ausschließen (gleiche Zeile, Spalte,
  /// gleicher Bereich oder benachbart).
  bool conflicts(int r1, int c1, int r2, int c2) {
    if (r1 == r2 && c1 == c2) return false;
    return r1 == r2 ||
        c1 == c2 ||
        regions[r1][c1] == regions[r2][c2] ||
        ((r1 - r2).abs() <= 1 && (c1 - c2).abs() <= 1);
  }

  /// Erzeugt ein Rätsel mit genau einer Lösung, das sich allein durch
  /// logisches Schließen lösen lässt. Gleicher [seed] → gleiches Rätsel.
  static TierDokuPuzzle generate(int size, int seed) {
    final rng = Random(seed);
    for (var attempt = 0; attempt < 200000; attempt++) {
      final solution = _randomSolution(size, rng);
      final regions = _growRegions(size, solution, rng);
      if (!_balanced(size, regions)) continue;
      if (countSolutions(size, regions, limit: 2) != 1) continue;
      final puzzle = TierDokuPuzzle(size, regions, solution);
      if (!isLogicallySolvable(puzzle)) continue;
      return puzzle;
    }
    throw StateError('Kein Rätsel für $size×$size (Seed $seed) gefunden');
  }

  /// Zufällige gültige Lösung: eine Spalte pro Zeile, alle verschieden,
  /// benachbarte Zeilen mindestens 2 Spalten auseinander.
  static List<int> _randomSolution(int size, Random rng) {
    final cols = <int>[];
    final used = List.filled(size, false);
    bool place(int row) {
      if (row == size) return true;
      final order = List.generate(size, (i) => i)..shuffle(rng);
      for (final c in order) {
        if (used[c]) continue;
        if (row > 0 && (cols[row - 1] - c).abs() <= 1) continue;
        used[c] = true;
        cols.add(c);
        if (place(row + 1)) return true;
        cols.removeLast();
        used[c] = false;
      }
      return false;
    }

    place(0);
    return cols;
  }

  /// Bereiche wachsen von den Tier-Zellen aus zufällig, bis das Feld voll
  /// ist. Jeder Bereich enthält damit genau ein Tier der Lösung.
  static List<List<int>> _growRegions(
    int size,
    List<int> solution,
    Random rng,
  ) {
    final regions = List.generate(size, (_) => List.filled(size, -1));
    for (var r = 0; r < size; r++) {
      regions[r][solution[r]] = r;
    }
    var left = size * size - size;
    const steps = [(0, 1), (1, 0), (0, -1), (-1, 0)];
    final sizes = List.filled(size, 1);
    // Wie stark ein Bereich „wachsen will“: einige bleiben klein, andere
    // werden groß. Ungleiche Bereiche machen die Lösung eindeutiger.
    final appetite = List.generate(size, (_) => 0.4 + rng.nextDouble() * 1.6);
    while (left > 0) {
      final frontiers = List.generate(size, (_) => <(int, int)>[]);
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          final region = regions[r][c];
          if (region == -1) continue;
          for (final (dr, dc) in steps) {
            final nr = r + dr;
            final nc = c + dc;
            if (nr >= 0 &&
                nr < size &&
                nc >= 0 &&
                nc < size &&
                regions[nr][nc] == -1) {
              frontiers[region].add((nr, nc));
            }
          }
        }
      }
      var total = 0.0;
      final weights = List.generate(size, (g) {
        if (frontiers[g].isEmpty) return 0.0;
        return appetite[g];
      });
      for (final w in weights) {
        total += w;
      }
      var pick = rng.nextDouble() * total;
      var region = 0;
      for (var g = 0; g < size; g++) {
        if (weights[g] == 0) continue;
        region = g;
        pick -= weights[g];
        if (pick <= 0) break;
      }
      final frontier = frontiers[region];
      final (r, c) = frontier[rng.nextInt(frontier.length)];
      regions[r][c] = region;
      sizes[region]++;
      left--;
    }
    return regions;
  }

  /// Keine Riesen- und kaum Mini-Bereiche: höchstens ein Bereich aus einem
  /// einzigen Feld und keiner größer als das 2,2-Fache des Durchschnitts.
  static bool _balanced(int size, List<List<int>> regions) {
    final sizes = List.filled(size, 0);
    for (final row in regions) {
      for (final g in row) {
        sizes[g]++;
      }
    }
    return sizes.where((s) => s == 1).length <= 1 &&
        sizes.every((s) => s <= size * 2.2);
  }

  /// Zählt die Lösungen (bricht bei [limit] ab).
  static int countSolutions(int size, List<List<int>> regions,
      {int limit = 2}) {
    final colUsed = List.filled(size, false);
    final regionUsed = List.filled(size, false);
    var count = 0;
    void search(int row, int prevCol) {
      if (count >= limit) return;
      if (row == size) {
        count++;
        return;
      }
      for (var c = 0; c < size; c++) {
        final reg = regions[row][c];
        if (colUsed[c] || regionUsed[reg]) continue;
        if (row > 0 && (prevCol - c).abs() <= 1) continue;
        colUsed[c] = true;
        regionUsed[reg] = true;
        search(row + 1, c);
        colUsed[c] = false;
        regionUsed[reg] = false;
      }
    }

    search(0, -10);
    return count;
  }

  /// Löst das Rätsel nur mit Schlussregeln, die auch ein Kind anwenden kann:
  /// - Hat eine Zeile/Spalte/ein Bereich nur noch ein freies Feld, steht
  ///   dort das Tier.
  /// - Liegen alle freien Felder eines Bereichs in einer Zeile (Spalte),
  ///   kann in dieser Zeile (Spalte) sonst kein Tier stehen – und umgekehrt.
  /// - Würde ein Tier auf einem Feld einer anderen Zeile/Spalte/einem
  ///   anderen Bereich alle freien Felder nehmen, steht dort kein Tier.
  static bool isLogicallySolvable(TierDokuPuzzle p) {
    final n = p.size;
    final open = List.generate(n, (_) => List.filled(n, true));
    final placed = <(int, int)>[];

    List<List<(int, int)>> units() => [
          for (var r = 0; r < n; r++) [for (var c = 0; c < n; c++) (r, c)],
          for (var c = 0; c < n; c++) [for (var r = 0; r < n; r++) (r, c)],
          for (var g = 0; g < n; g++)
            [
              for (var r = 0; r < n; r++)
                for (var c = 0; c < n; c++)
                  if (p.regions[r][c] == g) (r, c),
            ],
        ];
    final allUnits = units();

    bool hasAnimal(List<(int, int)> unit) =>
        unit.any((cell) => placed.contains(cell));
    List<(int, int)> candidates(List<(int, int)> unit) => [
          for (final (r, c) in unit)
            if (open[r][c]) (r, c)
        ];

    void place(int r, int c) {
      placed.add((r, c));
      for (var rr = 0; rr < n; rr++) {
        for (var cc = 0; cc < n; cc++) {
          if (p.conflicts(r, c, rr, cc)) open[rr][cc] = false;
        }
      }
      open[r][c] = false;
    }

    while (placed.length < n) {
      var progress = false;

      // 1) Nur ein freies Feld übrig.
      for (final unit in allUnits) {
        if (hasAnimal(unit)) continue;
        final cand = candidates(unit);
        if (cand.isEmpty) return false;
        if (cand.length == 1) {
          final (r, c) = cand.single;
          if (!p.isAnimal(r, c)) return false;
          place(r, c);
          progress = true;
        }
      }
      if (progress) continue;

      // 2) Alle freien Felder einer Einheit liegen in einer anderen Einheit.
      for (final unit in allUnits) {
        if (hasAnimal(unit)) continue;
        final cand = candidates(unit).toSet();
        for (final other in allUnits) {
          if (identical(other, unit) || hasAnimal(other)) continue;
          if (cand.every(other.contains)) {
            for (final (r, c) in other) {
              if (open[r][c] && !cand.contains((r, c))) {
                open[r][c] = false;
                progress = true;
              }
            }
          }
        }
      }
      if (progress) continue;

      // 3) Ein Tier hier würde eine andere Einheit leer räumen.
      for (var r = 0; r < n && !progress; r++) {
        for (var c = 0; c < n && !progress; c++) {
          if (!open[r][c]) continue;
          for (final unit in allUnits) {
            if (hasAnimal(unit) || unit.contains((r, c))) continue;
            final remaining = candidates(unit)
                .where((cell) => !p.conflicts(r, c, cell.$1, cell.$2));
            if (remaining.isEmpty) {
              open[r][c] = false;
              progress = true;
              break;
            }
          }
        }
      }
      if (!progress) return false;
    }
    return true;
  }
}
