import 'dart:math';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/blitzrechnen/blitz_game.dart';
import 'package:ein_mal_eins/blitzrechnen/blitz_levels.dart';
import 'package:ein_mal_eins/blitzrechnen/blitz_progress.dart';
import 'package:ein_mal_eins/blitzrechnen/blitz_screen.dart';
import 'package:ein_mal_eins/logic/math_task.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Level: je 100 Aufgaben, Zeit wird kürzer, Master am Ende', () {
    for (final big in [false, true]) {
      final levels = blitzLevels.where((l) => l.big == big).toList();
      expect(levels.length, 6);
      expect(levels.last.master, isTrue);
      for (var i = 1; i < levels.length; i++) {
        expect(levels[i].seconds, lessThan(levels[i - 1].seconds));
      }
      final tasks = levels.first.tasks;
      expect(tasks.length, 100);
      expect(tasks.map((t) => t.label).toSet().length, 100);
    }
    expect(blitzLevels[5].seconds, 3);
    expect(blitzLevels[5].title, 'Master');
    expect(blitzLevels[6].title, 'Level 1');
    for (var i = 0; i < blitzLevels.length; i++) {
      expect(blitzLevels[i].number, i + 1);
    }
  });

  test('Vier verschiedene Antworten, genau eine richtig', () {
    final rng = Random(1);
    for (final level in [blitzLevels.first, blitzLevels.last]) {
      for (final task in level.tasks) {
        for (final t in [task, task.flipped]) {
          final options = blitzOptions(t, rng);
          expect(options.length, 4, reason: t.label);
          expect(options.toSet().length, 4, reason: t.label);
          expect(options.where((o) => o == t.result).length, 1);
          expect(options.every((o) => o > 0), isTrue);
        }
      }
    }
  });

  test('Alle 100 richtig: Level geschafft mit 3 Sternen', () {
    final game = BlitzGame(level: blitzLevels.first, rng: Random(2));
    final seen = <String>{};
    var result = BlitzAnswer.ignored;
    while (!game.finished) {
      seen.add(game.task.label);
      result = game.answer(game.task.result);
      game.next();
    }
    expect(result, BlitzAnswer.finished);
    expect(game.solved, 100);
    expect(seen.length, 100);
    expect(game.stars, 3);
  });

  test('Falsche und zu langsame Aufgaben kommen wieder', () {
    final game = BlitzGame(level: blitzLevels[6], rng: Random(3));
    final missed = game.task;
    expect(game.answer(missed.result + 1), BlitzAnswer.wrong);
    game.next();
    expect(game.task, isNot(missed));
    // Nach ein paar anderen Aufgaben ist sie wieder da.
    final later = <MathTask>[];
    for (var i = 0; i < BlitzGame.retryGap; i++) {
      later.add(game.task);
      game.answer(game.task.result);
      game.next();
    }
    expect(later, isNot(contains(missed)));
    expect(game.task, missed);
    expect(game.timeUp(), BlitzAnswer.wrong);
    expect(game.errors, 2);
    expect(game.solved, BlitzGame.retryGap);

    // Trotzdem müssen alle 100 einmal richtig sein.
    var steps = 0;
    while (!game.finished) {
      game.next();
      game.answer(game.task.result);
      steps++;
    }
    expect(game.solved, 100);
    expect(steps, 100 - BlitzGame.retryGap);
    expect(game.stars, 2);
  });

  test('Fortschritt wird gespeichert', () async {
    SharedPreferences.setMockInitialValues({});
    final progress = await BlitzProgress.load();
    progress.completeLevel(6, 3);
    expect((await BlitzProgress.load()).starsFor(6), 3);
  });

  testWidgets('Antwort tippen und Zeit ablaufen lassen', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const seed = 4;
    final level = blitzLevels.first;
    final expected = BlitzGame(level: level, rng: Random(seed));
    await tester.pumpWidget(MaterialApp(
      home: BlitzGameScreen(
        level: level,
        progress: BlitzProgress.inMemory(),
        sound: SoundService.disabled(),
        seed: seed,
      ),
    ));
    await tester.pump();
    final task = expected.task;
    expect(find.text('${task.label} = ?'), findsOneWidget);
    expect(find.text('0 / 100'), findsOneWidget);

    // Nach 2 Sekunden die richtige Antwort antippen: die Zeit bleibt stehen.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('2,0 s'), findsOneWidget);
    await tester.tap(find.text('${task.result}'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('1 / 100'), findsOneWidget);
    expect(find.text('2,0 s'), findsOneWidget);
    // Danach beginnt die nächste Aufgabe wieder bei 0.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('2,0 s'), findsNothing);
    expect(find.textContaining(RegExp(r'^0,\d s$')), findsOneWidget);

    // Zeit ablaufen lassen: Lösung wird gezeigt, ein Fehler.
    for (var i = 0; i < 11; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.textContaining('Die Zeit ist um'), findsOneWidget);
    expect(find.text('1 Fehler'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('Die Zeit ist um'), findsNothing);
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
  });
}
