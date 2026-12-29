import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/wordsearch/word_game.dart';
import 'package:ein_mal_eins/wordsearch/word_game_screen.dart';
import 'package:ein_mal_eins/wordsearch/word_level_screen.dart';
import 'package:ein_mal_eins/wordsearch/word_levels.dart';
import 'package:ein_mal_eins/wordsearch/word_progress.dart';
import 'package:ein_mal_eins/wordsearch/word_puzzle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Farbe des Wortes in der Liste.
Color? chipColor(WidgetTester tester, String word) {
  final box = tester.widget<AnimatedContainer>(find.ancestor(
      of: find.text(word), matching: find.byType(AnimatedContainer)));
  return (box.decoration! as BoxDecoration).color;
}

void main() {
  test('Für jedes Wort gibt es eine eigene Farbe', () {
    expect(helpColors.toSet(), hasLength(helpColors.length));
    for (final l in wordLevels) {
      expect(l.words.length, lessThanOrEqualTo(helpColors.length));
    }
  });

  test('Hilfen werden einzeln und je Profil gespeichert', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await WordProgress.load(prefix: 'p1_');
    expect(a.colorWords || a.markStarts, isFalse);
    a.completeLevel(1, 2);
    a.markStarts = true;
    final again = await WordProgress.load(prefix: 'p1_');
    expect(again.markStarts, isTrue);
    expect(again.colorWords, isFalse);
    expect(again.starsFor(1), 2);
    again.colorWords = true;
    again.markStarts = false;
    final third = await WordProgress.load(prefix: 'p1_');
    expect((third.colorWords, third.markStarts), (true, false));
    final other = await WordProgress.load(prefix: 'p2_');
    expect(other.colorWords || other.markStarts, isFalse);
  });

  testWidgets('Schalter in der Übersicht, passt auf alle Geräte',
      (tester) async {
    addTearDown(tester.view.reset);
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1640, 2360), 2.0),
      (const Size(1206, 2622), 3.0),
      (const Size(2622, 1206), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      final progress = WordProgress.inMemory();
      final sound = SoundService.disabled();
      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(),
        home: WordLevelScreen(progress: progress, sound: sound),
      ));
      await tester.tap(find.text('Farbige Wörter'));
      await tester.pump();
      expect((progress.colorWords, progress.markStarts), (true, false));
      await tester.tap(find.text('Anfangsbuchstaben zeigen'));
      await tester.pump();
      expect((progress.colorWords, progress.markStarts), (true, true));
      expect(tester.takeException(), isNull, reason: '$size');

      for (final level in [wordLevels.first, wordLevels.last]) {
        await tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          home: WordGameScreen(level: level, progress: progress, sound: sound),
        ));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: '$size');
        for (final (i, w) in level.words.indexed) {
          expect(chipColor(tester, w), helpColors[i]);
        }
      }
    }
  });

  testWidgets('Ohne Hilfe haben offene Wörter keine Farbe', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: WordGameScreen(
        level: wordLevels.first,
        progress: WordProgress.inMemory(),
        sound: SoundService.disabled(),
      ),
    ));
    expect({for (final w in wordLevels.first.words) chipColor(tester, w)},
        hasLength(1));
  });

  testWidgets('Gefundene Wörter behalten ihre Farbe', (tester) async {
    tester.view.physicalSize = const Size(1180, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final progress = WordProgress.inMemory()
      ..colorWords = true
      ..markStarts = true;
    final level = wordLevels.first;
    await tester.pumpWidget(MaterialApp(
      home: WordGameScreen(
          level: level, progress: progress, sound: SoundService.disabled()),
    ));
    final grid = find.byWidgetPredicate((w) =>
        w is CustomPaint && '${w.painter.runtimeType}' == '_GridPainter');
    final game =
        (tester.widget<CustomPaint>(grid).painter! as dynamic).game as WordGame;
    final cell = tester.getSize(grid).width / level.size;
    Offset at(Cell c) =>
        tester.getTopLeft(grid) +
        Offset((c.col + 0.5) * cell, (c.row + 0.5) * cell);

    // In anderer Reihenfolge als in der Liste finden.
    for (final i in [3, 0]) {
      final p = game.puzzle.placements[i];
      await tester.tapAt(at(p.start));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(at(p.end));
      await tester.pump(const Duration(milliseconds: 300));
      expect(game.foundWords, contains(p.word));
      expect(chipColor(tester, p.word), helpColors[i]);
    }
    expect(find.textContaining('2 von 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
