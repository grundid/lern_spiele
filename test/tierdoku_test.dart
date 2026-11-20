import 'package:ein_mal_eins/tierdoku/tierdoku_game.dart';
import 'package:ein_mal_eins/tierdoku/tierdoku_levels.dart';
import 'package:ein_mal_eins/tierdoku/tierdoku_puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  _gameTests();
  test('Alle Level: eindeutig, logisch lösbar, Regeln erfüllt', () {
    for (final level in tierDokuLevels) {
      final p = level.puzzle;
      final n = level.size;
      expect(p.size, n);
      // Jede Spalte genau einmal, Nachbarzeilen nicht berührend.
      expect(p.solution.toSet().length, n);
      for (var r = 1; r < n; r++) {
        expect((p.solution[r] - p.solution[r - 1]).abs(), greaterThan(1));
      }
      // Jeder Bereich enthält genau ein Tier und ist zusammenhängend.
      final regionsWithAnimal = {
        for (var r = 0; r < n; r++) p.regions[r][p.solution[r]],
      };
      expect(regionsWithAnimal.length, n);
      for (var g = 0; g < n; g++) {
        expect(_connected(p, g), isTrue, reason: 'Level ${level.number}');
      }
      expect(TierDokuPuzzle.countSolutions(n, p.regions), 1);
      expect(TierDokuPuzzle.isLogicallySolvable(p), isTrue);
      // Die Lösung passt zu den Regeln.
      for (var r = 0; r < n; r++) {
        for (var r2 = r + 1; r2 < n; r2++) {
          expect(p.conflicts(r, p.solution[r], r2, p.solution[r2]), isFalse);
        }
      }
    }
  });

  test('Größen steigen von 5×5 bis 8×8', () {
    final sizes = tierDokuLevels.map((l) => l.size).toList();
    expect(sizes.first, 5);
    expect(sizes.last, 8);
    for (var i = 1; i < sizes.length; i++) {
      expect(sizes[i], greaterThanOrEqualTo(sizes[i - 1]));
    }
  });

  test('Gleicher Seed ergibt dasselbe Rätsel', () {
    final a = TierDokuPuzzle.generate(6, 42);
    final b = TierDokuPuzzle.generate(6, 42);
    expect(a.regions, b.regions);
    expect(a.solution, b.solution);
  });
}

void _gameTests() {
  test('Spiel: Kreuz, Tier, Fehler, Sieg', () {
    final p = tierDokuLevels.first.puzzle;
    final game = TierDokuGame(p, autoCross: false);
    final n = p.size;
    // Ein falsches Feld finden.
    final wrongCol = (p.solution[0] + 1) % n;
    expect(game.tap(0, wrongCol), TapResult.crossed);
    expect(game.clear(0, wrongCol), TapResult.cleared);
    expect(game.tap(0, wrongCol), TapResult.crossed);
    expect(game.tap(0, wrongCol), TapResult.mistake);
    expect(game.hearts, 2);
    expect(game.marks[0][wrongCol], CellMark.empty);

    for (var r = 0; r < n; r++) {
      expect(game.tap(r, p.solution[r]), TapResult.crossed);
      final res = game.tap(r, p.solution[r]);
      expect(res, r == n - 1 ? TapResult.solved : TapResult.placed);
    }
    expect(game.isSolved, isTrue);
    expect(game.stars, 2);
    expect(game.tap(0, 0), TapResult.ignored);
  });

  test('Spiel: drei Fehler beenden das Rätsel', () {
    final p = tierDokuLevels.first.puzzle;
    final game = TierDokuGame(p);
    final wrongCol = (p.solution[0] + 1) % p.size;
    for (var i = 0; i < 3; i++) {
      game.tap(0, wrongCol);
      final res = game.tap(0, wrongCol);
      expect(res, i < 2 ? TapResult.mistake : TapResult.failed);
    }
    expect(game.isFailed, isTrue);
  });

  test('Hilfe-Kreuze: Felder neben einem Tier sind gesperrt', () {
    final p = tierDokuLevels.first.puzzle;
    final game = TierDokuGame(p);
    final c = p.solution[0];
    game.tap(0, c);
    game.tap(0, c);
    expect(game.showsCross(1, c), isTrue);
    expect(game.tap(1, c), TapResult.ignored);
    game.setAutoCross(false);
    expect(game.showsCross(1, c), isFalse);
  });
}

bool _connected(TierDokuPuzzle p, int g) {
  final n = p.size;
  final cells = [
    for (var r = 0; r < n; r++)
      for (var c = 0; c < n; c++)
        if (p.regions[r][c] == g) (r, c),
  ];
  final seen = {cells.first};
  final queue = [cells.first];
  while (queue.isNotEmpty) {
    final (r, c) = queue.removeLast();
    for (final (dr, dc) in [(0, 1), (1, 0), (0, -1), (-1, 0)]) {
      final next = (r + dr, c + dc);
      if (cells.contains(next) && seen.add(next)) queue.add(next);
    }
  }
  return seen.length == cells.length;
}
