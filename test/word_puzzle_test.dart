import 'dart:math';

import 'package:ein_mal_eins/wordsearch/word_game.dart';
import 'package:ein_mal_eins/wordsearch/word_levels.dart';
import 'package:ein_mal_eins/wordsearch/word_puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Level erfüllen die Vorgaben (10–20 Felder, mind. 10 Wörter)', () {
    for (final level in wordLevels) {
      expect(level.size, inInclusiveRange(10, 20), reason: level.theme);
      expect(level.words.length, greaterThanOrEqualTo(10), reason: level.theme);
      expect(level.words.toSet().length, level.words.length,
          reason: '${level.theme}: doppelte Wörter');
      for (final w in level.words) {
        expect(w.length, lessThanOrEqualTo(level.size), reason: w);
        expect(w.contains('ß'), isFalse, reason: w);
        expect(w.contains(' '), isFalse, reason: w);
      }
    }
    expect(wordLevels.map((l) => l.number),
        List.generate(wordLevels.length, (i) => i + 1));
  });

  test('Alle Wörter liegen korrekt im Feld', () {
    for (final level in wordLevels) {
      for (var seed = 0; seed < 40; seed++) {
        final p = WordPuzzle.generate(level, Random(seed));
        expect(p.grid.length, level.size);
        expect(p.placements.map((e) => e.word), level.words);
        for (final row in p.grid) {
          expect(row.length, level.size);
          expect(row.every((c) => c.length == 1), isTrue);
        }
        for (final pl in p.placements) {
          final dir = (pl.dRow, pl.dCol);
          expect(
            level.diagonal
                ? [(0, 1), (1, 0), (1, 1), (-1, 1)].contains(dir)
                : [(0, 1), (1, 0)].contains(dir),
            isTrue,
            reason: '${pl.word} liegt in Richtung $dir',
          );
          final text = pl.cells.map((c) => p.grid[c.row][c.col]).join();
          expect(text, pl.letters);
        }
      }
    }
  });

  test('Markieren findet Wörter vorwärts und rückwärts', () {
    final level = wordLevels.first;
    final p = WordPuzzle.generate(level, Random(3));
    final hund = p.placements.firstWhere((e) => e.word == 'Hund');
    final forward = WordPuzzle.line(hund.start, hund.end);
    expect(p.match(forward, {})?.word, 'Hund');
    final backward = WordPuzzle.line(hund.end, hund.start);
    expect(p.match(backward, {})?.word, 'Hund');
    // Schon gefunden → zählt nicht noch einmal.
    expect(p.match(forward, {'Hund'}), isNull);
    // Zu kurz markiert → kein Treffer.
    expect(p.match(forward.sublist(0, 3), {}), isNull);
  });

  test('Linien nur gerade oder diagonal', () {
    const a = (row: 2, col: 2);
    expect(WordPuzzle.line(a, (row: 2, col: 5)), hasLength(4));
    expect(WordPuzzle.line(a, (row: 5, col: 5)), hasLength(4));
    expect(WordPuzzle.line(a, (row: 0, col: 4)), hasLength(3));
    expect(WordPuzzle.line(a, (row: 3, col: 5)), [a]);
  });

  test('Tipp erst nach einer Minute Suche ohne Erfolg', () {
    final game = WordGame(wordLevels.first, random: Random(3));
    expect(game.hintAvailable, isFalse);
    expect(game.hint(), isNull);
    game.tick(const Duration(seconds: 59));
    expect(game.hintAvailable, isFalse);
    game.tick(const Duration(seconds: 1));
    expect(game.hintAvailable, isTrue);

    // Ein Tipp startet die Wartezeit neu.
    expect(game.hint(), isNotNull);
    expect(game.hintsUsed, 1);
    expect(game.hintAvailable, isFalse);

    // Ein gefundenes Wort ebenfalls.
    game.tick(const Duration(seconds: 50));
    final hund = game.puzzle.placements.firstWhere((p) => p.word == 'Hund');
    game.startSelection(hund.start);
    game.updateSelection(hund.end);
    expect(game.finishSelection()?.placement.word, 'Hund');
    game.tick(const Duration(seconds: 30));
    expect(game.hintAvailable, isFalse);
    game.tick(const Duration(seconds: 30));
    expect(game.hintAvailable, isTrue);
  });
}
