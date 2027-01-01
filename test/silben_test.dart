import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/silben/memory_card.dart';
import 'package:ein_mal_eins/silben/syllable_game.dart';
import 'package:ein_mal_eins/silben/syllable_game_screen.dart';
import 'package:ein_mal_eins/silben/syllable_level_screen.dart';
import 'package:ein_mal_eins/silben/syllable_levels.dart';
import 'package:ein_mal_eins/silben/syllable_progress.dart';
import 'package:ein_mal_eins/silben/syllable_screen.dart';
import 'package:ein_mal_eins/silben/word_games.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Karten als Paare von Positionen.
List<(int, int)> pairsOf(SyllableGame g) => [
      for (final s in g.level.syllables)
        (
          g.cards.indexWhere((c) => c.syllable == s),
          g.cards.lastIndexWhere((c) => c.syllable == s),
        ),
    ];

void main() {
  test('100 verschiedene Wörter, höchstens 3 Silben, keine Umlaute', () {
    final words = [for (final s in syllableStages) ...s.words];
    expect(words, hasLength(100));
    expect({for (final w in words) w.text}, hasLength(100));
    for (final w in words) {
      expect(w.syllables.length, inInclusiveRange(2, 3), reason: w.text);
      expect(w.text, isNot(matches(RegExp('[äöüÄÖÜß-]'))));
      expect(w.parts.join(), w.text);
    }
    final emojis = [for (final w in words) w.emoji].nonNulls.toList();
    expect(emojis.toSet(), hasLength(emojis.length));
  });

  test('Das Memory übt jede Silbe genau einmal vor dem Lesen', () {
    final trained = <String>[];
    for (final l in syllableLevels) {
      if (l.task == SyllableTask.memory) {
        expect(l.syllables.length, inInclusiveRange(4, 6));
        trained.addAll(l.syllables);
      } else {
        for (final w in l.stage.words) {
          expect(trained, containsAll(w.syllables.toSet()), reason: w.text);
        }
      }
    }
    expect(trained, hasLength(91));
    expect(trained.toSet(), hasLength(91));
    expect(syllableLevels, hasLength(38));
    expect(syllableStages.last.newSyllables, isEmpty);
  });

  test('ähnlich klingende Silben liegen nicht im selben Memory', () {
    expect(syllableLikeness('do', 'to'), 100);
    expect(syllableLikeness('me', 'ne'), 100);
    expect(syllableLikeness('del', 'gel'), 20);
    expect(syllableLikeness('ma', 'la'), 1);
    expect(syllableLikeness('do', 'ta'), 0);
    for (final l in syllableLevels) {
      for (final a in l.syllables) {
        for (final b in l.syllables) {
          if (a == b) continue;
          // „del, gel, bel“ in Stufe 8 passen nicht ganz getrennt in zwei
          // Level.
          expect(
              syllableLikeness(a, b), lessThan(l.stage.number == 8 ? 21 : 20),
              reason: '$a/$b');
        }
      }
    }
  });

  test('Wörter bauen: falsche Silben klingen nicht ähnlich', () {
    for (final stage in syllableStages) {
      for (var seed = 0; seed < 20; seed++) {
        final g = BuildGame(stage, seed: seed);
        while (true) {
          final own = g.word.syllables;
          final wrong = g.tiles.where((t) => !own.contains(t));
          expect(wrong, hasLength(2));
          for (final w in wrong) {
            for (final s in own) {
              expect(syllableLikeness(w, s), lessThan(20), reason: '$w/$s');
            }
          }
          if (g.round == g.total - 1) break;
          g.next();
        }
      }
    }
  });

  test('Wörter bauen: Reihenfolge, Fehler, doppelte Silben', () {
    for (final stage in syllableStages) {
      final g = BuildGame(stage, seed: 2);
      while (true) {
        final word = g.word;
        expect(g.tiles, hasLength(word.syllables.length + 2));
        for (final s in word.syllables) {
          expect(g.solved, isFalse);
          final i = [for (var i = 0; i < g.tiles.length; i++) i]
              .firstWhere((i) => g.tiles[i] == s && !g.used.contains(i));
          expect(g.tap(i), isTrue);
        }
        expect(g.solved, isTrue);
        if (g.isFinished) break;
        g.next();
      }
      expect(g.done, 10);
      expect(g.stars, 3);
    }
    final g = BuildGame(syllableStages[2], seed: 2);
    final bad = g.tiles.indexWhere((t) => !g.word.syllables.contains(t));
    expect(g.tap(bad), isFalse);
    expect(g.used, isEmpty);
    expect(g.stars, 3);
    g.tap(bad);
    expect(g.stars, 2);
  });

  test('Wörter lesen: vier verschiedene Bilder, eins passt', () {
    for (final stage in syllableStages) {
      final g = ReadGame(stage, seed: 3);
      expect(g.total, 8);
      expect(g.words.toSet(), hasLength(8));
      while (true) {
        expect(g.choices.toSet(), hasLength(4));
        expect(g.choices, contains(g.word));
        final bad = g.choices.indexWhere((w) => w != g.word);
        expect(g.tap(bad), isFalse);
        expect(g.tap(bad), isFalse);
        expect(g.mistakes, g.round + 1);
        expect(g.tap(g.choices.indexOf(g.word)), isTrue);
        if (g.isFinished) break;
        g.next();
      }
      expect(g.stars, 1);
    }
  });

  test('Paar gefunden, falsch getippt und umgedreht', () {
    final g = SyllableGame(syllableLevels.first, seed: 1);
    final [(a1, a2), (b1, b2), (c1, c2), (d1, d2), (e1, e2)] = pairsOf(g);
    expect(g.flip(a1), Flip.first);
    expect(g.flip(a1), Flip.again);
    expect(g.moves, 0);
    expect(g.flip(b1), Flip.miss);
    expect(g.hasMiss, isTrue);
    // Der nächste Tipp dreht die falschen Karten von allein um.
    expect(g.flip(b2), Flip.first);
    expect(g.cards[a1].open, isFalse);
    expect(g.flip(b1), Flip.match);
    expect(g.found, 1);
    expect(g.flip(b1), Flip.again);
    g
      ..flip(a1)
      ..flip(a2)
      ..flip(c1)
      ..flip(c2)
      ..flip(d1)
      ..flip(d2)
      ..flip(e1)
      ..flip(e2);
    expect(g.isFinished, isTrue);
    expect(g.moves, 6);
    expect(g.stars, 3);
    g.moves = 11;
    expect(g.stars, 2);
    g.moves = 16;
    expect(g.stars, 1);
  });

  testWidgets('ein ganzes Level spielen', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final progress = SyllableProgress.inMemory();
    await tester.pumpWidget(MaterialApp(
      home: SyllableGameScreen(
        level: 1,
        progress: progress,
        sound: SoundService.disabled(),
        seed: 5,
      ),
    ));
    final pairs = pairsOf(SyllableGame(syllableLevels.first, seed: 5));
    final [(a1, a2), (b1, b2), ..., (_, c2)] = pairs;
    MemoryCard card(int i) => tester.widget(find.byKey(ValueKey(i)));
    Future<void> tap(int i) async {
      await tester.tap(find.byKey(ValueKey(i)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    expect(find.text('ma'), findsNothing);
    await tap(a1);
    expect(find.text('ma'), findsOneWidget);
    await tap(b1);
    expect(card(a1).open && card(b1).open, isTrue);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(card(a1).open || card(b1).open, isFalse);

    for (final i in [a1, a2, b1, b2]) {
      await tap(i);
    }
    expect(card(a1).matched, isTrue);
    expect(find.text('2 / 5'), findsOneWidget);
    expect(find.textContaining(' wie in '), findsOneWidget);
    for (final (x, y) in pairs.skip(2)) {
      await tap(x);
      await tap(y);
    }
    // Nochmal antippen, um die Silbe zu hören, hält das Ende nicht auf.
    await tap(c2);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Alle Paare gefunden!'), findsOneWidget);
    expect(find.text('5 Paare in 6 Zügen'), findsOneWidget);
    expect(progress.starsFor(1), 3);
    expect(progress.isUnlocked(2), isTrue);
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('Nochmal'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('0 / 5'), findsOneWidget);
    expect(card(a1).open, isFalse);
  });

  testWidgets('Wörter bauen und lesen auf dem Bildschirm', (tester) async {
    tester.view.physicalSize = const Size(1640, 2360);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final progress = SyllableProgress.inMemory();
    final stage = syllableStages.first;

    Future<void> open(int level) => tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          home: SyllableScreen.forLevel(level,
              progress: progress, sound: SoundService.disabled(), seed: 7),
        ));
    Future<void> tap(String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump(const Duration(milliseconds: 550));
    }

    // Nach dem Vorlesen des Wortes geht es weiter.
    Future<void> wait() async {
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 650));
    }

    await open(3);
    final build = BuildGame(stage, seed: 7);
    final bad =
        build.tiles.indexWhere((t) => !build.word.syllables.contains(t));
    await tap('tile$bad');
    while (true) {
      for (final s in build.word.syllables) {
        final i = [for (var i = 0; i < build.tiles.length; i++) i]
            .firstWhere((i) => build.tiles[i] == s && !build.used.contains(i));
        build.tap(i);
        await tap('tile$i');
      }
      await wait();
      if (build.isFinished) break;
      build.next();
    }
    expect(find.text('Alle Wörter gebaut!'), findsOneWidget);
    expect(find.text('10 Wörter mit 1 Fehler'), findsOneWidget);
    expect(progress.starsFor(3), 3);
    await tester.pump(const Duration(seconds: 2));

    await open(4);
    final read = ReadGame(stage, seed: 7);
    while (true) {
      await tap('bild${read.choices.indexOf(read.word)}');
      read.tap(read.choices.indexOf(read.word));
      await wait();
      if (read.isFinished) break;
      read.next();
    }
    expect(find.text('Alle Wörter gelesen!'), findsOneWidget);
    expect(progress.starsFor(4), 3);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('alles passt auf iPad und iPhone', (tester) async {
    addTearDown(tester.view.reset);
    final sound = SoundService.disabled();
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1640, 2360), 2.0),
      (const Size(1206, 2622), 3.0),
      (const Size(2622, 1206), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      final progress = SyllableProgress.inMemory();
      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(),
        home: SyllableLevelScreen(progress: progress, sound: sound),
      ));
      expect(tester.takeException(), isNull, reason: '$size');
      // Jede Gruppe beginnt mit einem offenen Level.
      expect([1, 5, 37].every(progress.isUnlocked), isTrue);
      expect([2, 6, 38].any(progress.isUnlocked), isFalse);
      for (var level = 1; level <= syllableLevels.length; level++) {
        await tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          home: SyllableScreen.forLevel(level,
              progress: progress, sound: sound, seed: 1),
        ));
        expect(tester.takeException(), isNull, reason: '$size $level');
        final card = tester.getSize(switch (syllableLevels[level - 1].task) {
          SyllableTask.memory => find.byType(MemoryCard).first,
          SyllableTask.build => find.byKey(const ValueKey('tile0')),
          SyllableTask.read => find.byKey(const ValueKey('bild0')),
        });
        expect(card.width, greaterThan(60), reason: '$size $level');
      }
    }
  });
}
