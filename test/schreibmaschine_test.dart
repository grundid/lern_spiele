import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/logic/level_progress.dart';
import 'package:ein_mal_eins/main.dart' show lernspieleTheme;
import 'package:ein_mal_eins/schreibmaschine/type_game.dart';
import 'package:ein_mal_eins/schreibmaschine/type_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Merkt sich, was vorgelesen wird.
class _Spoken extends SoundService {
  _Spoken() : super.disabled();
  final said = <String>[];

  @override
  void say(String text, {bool interrupt = false, bool slow = false}) =>
      said.add(text);

  @override
  Future<bool> sayAndWait(String text) async {
    said.add(text);
    return false;
  }
}

void main() {
  test('jedes Wort lässt sich mit den Tasten seiner Stufe schreiben', () {
    final keys = [for (final row in typeKeyRows) ...row];
    expect(keys, hasLength(18));
    expect(keys.toSet(), hasLength(18));
    final used = <String>{};
    for (var level = 1; level <= typeWords.length; level++) {
      for (final w in typeWords[level - 1]) {
        final word = typeWord(w);
        expect(keysFor(level), containsAll(word.syllables.toSet()), reason: w);
        used.addAll(word.syllables);
      }
      // Jede Taste wird in ihrer Stufe auch gebraucht.
      expect(used, containsAll(keysFor(level)));
    }
    expect([for (final l in typeWords) ...l], hasLength(15));
  });

  test('ein Blatt: neue Wörter, Fehler und Hilfe', () {
    for (var level = 1; level <= 3; level++) {
      final g = TypeGame(level, seed: 1);
      final texts = {for (final w in g.words) w.text};
      expect(texts, hasLength(typeWordsPerSheet));
      expect(texts, containsAll(typeWords[level - 1]));
    }
    final g = TypeGame(1, seed: 1);
    final first = g.word.syllables.first;
    final bad = keysFor(1).firstWhere((k) => k != first);
    expect(g.press(bad), isFalse);
    expect(g.help, isNull);
    expect(g.press(bad), isFalse);
    expect(g.help, first);
    expect(g.press(first), isTrue);
    expect(g.help, isNull);
    expect(g.mistakes, 2);
    expect(g.typed, 1);
  });

  testWidgets('ein ganzes Blatt schreiben', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final progress = LevelProgress.inMemory();
    final sound = _Spoken();
    await tester.pumpWidget(MaterialApp(
      theme: lernspieleTheme,
      home: TypeScreen(level: 1, progress: progress, sound: sound, seed: 4),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    final g = TypeGame(1, seed: 4);
    expect(sound.said.last, g.word.text);
    sound.said.clear();
    Future<void> press(String s) async {
      await tester.tap(find.byKey(ValueKey('taste_$s')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
    }

    // Eine falsche Taste spricht, schreibt aber nichts.
    final bad = keysFor(1).firstWhere((k) => !g.word.syllables.contains(k));
    await press(bad);
    expect(sound.said, [bad]);
    while (true) {
      sound.said.clear();
      for (final s in g.word.syllables) {
        g.press(s);
        await press(s);
      }
      expect(sound.said, [...g.word.syllables, g.word.text]);
      // Das Wort steht auf dem Papier.
      expect(find.text(g.word.text), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 550));
      if (g.isFinished) break;
      g.next();
    }
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Das Blatt ist fertig!'), findsOneWidget);
    expect(find.text('7 Wörter mit 1 Fehler'), findsOneWidget);
    for (final w in g.words) {
      expect(find.text(w.text), findsOneWidget);
    }
    expect(progress.starsFor(1), 3);
    expect(progress.isUnlocked(2), isTrue);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('freies Blatt: Quatschwort, echtes Wort, löschen',
      (tester) async {
    final sound = _Spoken();
    await tester.pumpWidget(MaterialApp(
      theme: lernspieleTheme,
      home: FreeTypeScreen(sound: sound),
    ));
    Future<void> press(String s) async {
      await tester.tap(find.byKey(ValueKey('taste_$s')));
      await tester.pump(const Duration(milliseconds: 500));
    }

    for (final s in ['la', 'mo', 'pa', 'di']) {
      await press(s);
    }
    await tester.tap(find.byTooltip('Silbe löschen'));
    await tester.pump();
    expect(find.text('Lamopa'), findsOneWidget);
    await tester.tap(find.byTooltip('Wort vorlesen'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(sound.said.last, 'Lamopa');
    for (final s in ['au', 'to']) {
      await press(s);
    }
    await tester.tap(find.byTooltip('Wort vorlesen'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(sound.said.last, 'Auto');
    expect(find.text('🚗'), findsOneWidget);
    await tester.tap(find.byTooltip('Neues Blatt'));
    await tester.pump();
    expect(find.text('Auto'), findsNothing);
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
      final progress = LevelProgress.inMemory();
      for (final home in [
        TypeLevelScreen(progress: progress, sound: sound),
        FreeTypeScreen(sound: sound),
        for (var l = 1; l <= 3; l++)
          TypeScreen(level: l, progress: progress, sound: sound, seed: 1),
      ]) {
        await tester.pumpWidget(
            MaterialApp(key: UniqueKey(), theme: lernspieleTheme, home: home));
        expect(tester.takeException(), isNull, reason: '$size $home');
        final key = find.byKey(const ValueKey('taste_ma'));
        if (key.evaluate().isNotEmpty) {
          expect(tester.getSize(key).width, greaterThan(44));
        }
      }
    }
  });
}
