import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/main.dart' show lernspieleTheme;
import 'package:ein_mal_eins/silben/memory_card.dart';
import 'package:ein_mal_eins/silben/syllable_game.dart' show Flip;
import 'package:ein_mal_eins/wortbild/picture_game.dart';
import 'package:ein_mal_eins/wortbild/picture_game_screen.dart';
import 'package:ein_mal_eins/wortbild/picture_level_screen.dart';
import 'package:ein_mal_eins/wortbild/picture_levels.dart';
import 'package:ein_mal_eins/wortbild/picture_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Merkt sich, was vorgelesen wird.
class _Spoken extends SoundService {
  _Spoken() : super.disabled();
  final said = <String>[];

  @override
  Future<bool> sayAndWait(String text) async {
    said.add(text);
    return false;
  }
}

/// Positionen von Wort und Bild je Paar.
List<(int, int)> pairsOf(PictureGame g) => [
      for (final w in g.words)
        (
          g.cards.indexWhere((c) => c.word == w && !c.isPicture),
          g.cards.indexWhere((c) => c.word == w && c.isPicture),
        ),
    ];

void main() {
  test('jedes Wort kommt einmal vor und hat ein eigenes Bild', () {
    final words = [
      for (var l = 1; l <= pictureLevelWords.length; l++) ...wordsFor(l),
    ];
    expect(words, hasLength(48));
    expect({for (final w in words) w.text}, hasLength(48));
    expect({for (final w in words) w.emoji!}, hasLength(48));
  });

  test('nur Wort und Bild zusammen sind ein Paar', () {
    final g = PictureGame(wordsFor(1), seed: 1);
    expect(g.cards, hasLength(6));
    final [(w1, b1), (w2, b2), (w3, b3)] = pairsOf(g);
    expect(g.flip(w1), Flip.first);
    expect(g.flip(w1), Flip.again);
    expect(g.flip(b2), Flip.miss);
    expect(g.hasMiss, isTrue);
    // Der nächste Tipp dreht die falschen Karten um.
    expect(g.flip(b1), Flip.first);
    expect(g.cards[w1].open || g.cards[b2].open, isFalse);
    expect(g.flip(w1), Flip.match);
    for (final i in [w2, b2, w3, b3]) {
      g.flip(i);
    }
    expect(g.isFinished, isTrue);
    expect(g.moves, 4);
    expect(g.stars, 3);
  });

  testWidgets('stumm beim Aufdecken, vorgelesen wird erst das Paar',
      (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final progress = PictureProgress.inMemory();
    final sound = _Spoken();
    await tester.pumpWidget(MaterialApp(
      theme: lernspieleTheme,
      home: PictureGameScreen(
          level: 1, progress: progress, sound: sound, seed: 5),
    ));
    sound.said.clear();
    final game = PictureGame(wordsFor(1), seed: 5);
    final [(w1, b1), (w2, b2), (w3, b3)] = pairsOf(game);
    final [first, second, third] = [for (final w in game.words) w.text];
    MemoryCard card(int i) => tester.widget(find.byKey(ValueKey(i)));
    Future<void> tap(int i) async {
      await tester.tap(find.byKey(ValueKey(i)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    await tap(w1);
    expect(find.text(first), findsOneWidget);
    await tap(b2);
    expect(sound.said, isEmpty);
    // Zum Lesen bleiben die Karten etwas offen.
    await tester.pump(const Duration(milliseconds: 1500));
    expect(card(w1).open && card(b2).open, isTrue);
    await tester.pump(const Duration(milliseconds: 600));
    expect(card(w1).open || card(b2).open, isFalse);

    await tap(w1);
    await tap(b1);
    expect(sound.said, [first]);
    expect(card(w1).matched && card(b1).matched, isTrue);
    expect(find.text('1 / 3'), findsOneWidget);
    // Ein gefundenes Paar lässt sich noch einmal anhören.
    await tap(b1);
    expect(sound.said, [first, first]);
    for (final i in [w2, b2, w3, b3]) {
      await tap(i);
    }
    expect(sound.said, [first, first, second, third]);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Alle Paare gefunden!'), findsOneWidget);
    expect(find.text('3 Paare in 4 Zügen'), findsOneWidget);
    expect(progress.starsFor(1), 3);
    expect(progress.isUnlocked(2), isTrue);
    expect(progress.isUnlocked(3), isFalse);
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('Nächstes Level'));
    await tester.pumpAndSettle();
    expect(find.text('Level 2'), findsOneWidget);
  });

  testWidgets('alles passt auf iPad und Handy', (tester) async {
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
      final progress = PictureProgress.inMemory();
      Future<void> show(Widget home) => tester.pumpWidget(
          MaterialApp(key: UniqueKey(), theme: lernspieleTheme, home: home));
      await show(PictureLevelScreen(progress: progress, sound: sound));
      expect(tester.takeException(), isNull, reason: '$size');
      for (var level = 1; level <= pictureLevelWords.length; level++) {
        await show(PictureGameScreen(
            level: level, progress: progress, sound: sound, seed: 1));
        expect(tester.takeException(), isNull, reason: '$size $level');
        expect(tester.getSize(find.byType(MemoryCard).first).width,
            greaterThan(60),
            reason: '$size $level');
      }
    }
  });
}
