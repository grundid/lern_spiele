// Erzeugt die Rätsel der Hochhausstadt.
//
// Aufruf aus dem Projektordner:  dart run tool/generate_hochhaus.dart
// Alle Rätsel sind allein mit Logik lösbar und haben genau eine Lösung.
import 'dart:io';
import 'dart:math';

import 'package:ein_mal_eins/hochhaus/tower_puzzle.dart';

final rng = Random(2026);

/// Zufälliger Stadtplan: jede Höhe einmal pro Zeile und Spalte.
List<int> randomCity(int n) {
  final g = List.filled(n * n, 0);
  bool fill(int i) {
    if (i == n * n) return true;
    final r = i ~/ n, c = i % n;
    final values = [for (var v = 1; v <= n; v++) v]..shuffle(rng);
    for (final v in values) {
      var ok = true;
      for (var k = 0; k < c; k++) {
        if (g[r * n + k] == v) ok = false;
      }
      for (var k = 0; k < r; k++) {
        if (g[k * n + c] == v) ok = false;
      }
      if (!ok) continue;
      g[i] = v;
      if (fill(i + 1)) return true;
    }
    g[i] = 0;
    return false;
  }

  fill(0);
  return g;
}

/// [clues] flach: oben, rechts, unten, links.
TowerPuzzle build(int n, List<int> clues, Map<int, int> givens) => TowerPuzzle(
      n,
      top: clues.sublist(0, n),
      right: clues.sublist(n, 2 * n),
      bottom: clues.sublist(2 * n, 3 * n),
      left: clues.sublist(3 * n),
      givens: givens,
    );

/// Ein Rätsel mit genau [target] Randzahlen und [given] Häusern.
TowerPuzzle? make(int n, int target, int given) {
  final city = randomCity(n);
  final empty = build(n, List.filled(4 * n, 0), const {});
  final clues = [
    for (final side in TowerSide.values)
      for (var i = 0; i < n; i++)
        visibleTowers([for (final c in empty.line(side, i)) city[c]]),
  ];
  final cells = [for (var i = 0; i < n * n; i++) i]..shuffle(rng);
  final givens = {for (final c in cells.take(given)) c: city[c]};
  if (build(n, clues, givens).solve() == null) return null;
  var left = 4 * n;
  for (final i in [for (var i = 0; i < 4 * n; i++) i]..shuffle(rng)) {
    if (left == target) break;
    final old = clues[i];
    clues[i] = 0;
    if (build(n, clues, givens).solve() == null) {
      clues[i] = old;
    } else {
      left--;
    }
  }
  return left == target ? build(n, clues, givens) : null;
}

void main() {
  // Größe, Randzahlen, vorgegebene Häuser – vom Leichten zum Schweren.
  const specs = [
    (3, 12, 0), (3, 9, 0), (3, 7, 0), (3, 5, 0), (3, 4, 0), //
    (4, 16, 0), (4, 14, 0), (4, 12, 0), (4, 11, 0), (4, 10, 0), //
    (4, 9, 0), (4, 8, 0), (4, 8, 0), (4, 7, 0), (4, 6, 0),
    (5, 20, 1), (5, 18, 1), (5, 17, 0), (5, 16, 0), (5, 15, 0), //
    (5, 14, 0), (5, 13, 0), (5, 12, 0), (5, 11, 0), (5, 10, 0),
    (6, 22, 3), (6, 20, 2), (6, 18, 2), (6, 16, 1), (6, 15, 0),
  ];
  final out = StringBuffer('''
// Erzeugt von tool/generate_hochhaus.dart – nicht von Hand ändern.
import 'tower_puzzle.dart';

const towerPuzzles = [
''');
  final seen = <String>{};
  // Denkrunden vom ersten bis zum letzten Level einer Größe.
  const rounds = {3: (1, 3), 4: (3, 6), 5: (4, 9), 6: (6, 11)};
  for (final (index, (n, target, given)) in specs.indexed) {
    final first = specs.indexWhere((s) => s.$1 == n);
    final count = specs.where((s) => s.$1 == n).length;
    final (lo, hi) = rounds[n]!;
    final want = lo + (hi - lo) * (index - first) / (count - 1);
    TowerPuzzle? p;
    var best = double.infinity;
    var tries = 0;
    var found = 0;
    // Aus 40 Kandidaten den mit der passendsten Schwierigkeit nehmen.
    while (found < 40) {
      if (++tries > 200000) throw StateError('Nichts gefunden: $n/$target');
      final c = make(n, target, given);
      if (c == null) continue;
      found++;
      final solution = c.solve()!;
      final off = (solution.rounds - want).abs();
      if (off < best && !seen.contains('${solution.heights}')) {
        best = off;
        p = c;
      }
    }
    seen.add('${p!.solve()!.heights}');
    stderr.writeln(
        '$n×$n: $target Randzahlen, $given Häuser, ${p.solve()!.rounds} Runden');
    out.writeln('  TowerPuzzle($n, top: ${p.top}, right: ${p.right}, '
        'bottom: ${p.bottom}, left: ${p.left}, givens: ${p.givens}),');
  }
  out.writeln('];');
  File('lib/hochhaus/tower_puzzles.dart').writeAsStringSync(out.toString());
}
