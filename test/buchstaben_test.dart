import 'dart:math';

import 'package:ein_mal_eins/buchstaben/letter_game.dart';
import 'package:ein_mal_eins/buchstaben/letter_levels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ein Level pro Buchstabe A–Z, Ä, Ö, Ü', () {
    expect(letterLevels.length, 29);
    expect(letterLevels.first.upper, 'A');
    expect(letterLevels.last.lower, 'ü');
    for (final l in letterLevels) {
      expect(l.upper, l.lower.toUpperCase());
      expect(letterNames[l.lower], l.name);
    }
  });

  test('jedes Feld enthält genau 6 große und 6 kleine Zielbuchstaben', () {
    for (final level in letterLevels) {
      for (var seed = 0; seed < 20; seed++) {
        final g = LetterGame(level, random: Random(seed));
        expect(g.grid.length, 64);
        expect(g.grid.where((c) => c == level.upper).length, 6);
        expect(g.grid.where((c) => c == level.lower).length, 6);
        for (final c in g.grid) {
          expect(alphabet.contains(c.toLowerCase()), isTrue, reason: c);
        }
      }
    }
  });

  test('großes I und kleines l stehen nie im selben Feld', () {
    for (final lower in ['i', 'l']) {
      final level = letterLevels.firstWhere((l) => l.lower == lower);
      for (var seed = 0; seed < 50; seed++) {
        final g = LetterGame(level, random: Random(seed));
        expect(g.grid.contains(lower == 'i' ? 'l' : 'I'), isFalse);
      }
    }
  });

  test('ähnliche Buchstaben kommen gehäuft vor', () {
    final level = letterLevels.firstWhere((l) => l.lower == 'b');
    var similar = 0;
    for (var seed = 0; seed < 20; seed++) {
      final g = LetterGame(level, random: Random(seed));
      similar += g.grid.where((c) => 'dpqhPRDE'.contains(c)).length;
    }
    // Ohne Häufung wären es ca. 52/56 · 8/58 ≈ 7 % der Ablenkung.
    expect(similar / (20 * 52), greaterThan(0.3));
  });

  test('Antippen: richtig, falsch, doppelt, fertig, Sterne', () {
    final g = LetterGame(letterLevels[0], random: Random(1));
    final targets = [
      for (var i = 0; i < 64; i++)
        if (g.isTarget(i)) i
    ];
    final other = List.generate(64, (i) => i).firstWhere((i) => !g.isTarget(i));
    expect(g.tap(other), LetterTap.wrong);
    expect(g.tap(other), LetterTap.wrong);
    expect(g.mistakes, 2);
    final first = targets.first;
    expect(g.tap(first), g.isUpper(first) ? LetterTap.upper : LetterTap.lower);
    expect(g.tap(first), LetterTap.already);
    for (final t in targets.skip(1)) {
      g.tap(t);
    }
    expect(g.isFinished, isTrue);
    expect(g.upperFound, 6);
    expect(g.lowerFound, 6);
    expect(g.stars, 2);
    expect(g.tap(other), LetterTap.already);
  });
}
