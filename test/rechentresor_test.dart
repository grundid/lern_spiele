import 'dart:math';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/rechentresor/safe_game.dart';
import 'package:ein_mal_eins/rechentresor/safe_levels.dart';
import 'package:ein_mal_eins/rechentresor/safe_progress.dart';
import 'package:ein_mal_eins/rechentresor/safe_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Spielt eine Runde fehlerfrei durch.
SafeTry solveRound(SafeGame game) {
  var result = SafeTry.ignored;
  while (!game.roundDone) {
    result = game.settle(game.expected);
  }
  return result;
}

void main() {
  test('Aufgaben passen zum Level', () {
    for (final level in safeLevels) {
      for (var seed = 0; seed < 300; seed++) {
        final numbers = level.taskFor(Random(seed));
        final reason = 'Level ${level.number}: $numbers';
        expect(numbers.length, inInclusiveRange(level.minRows, level.maxRows),
            reason: reason);
        expect('${numbers.first}'.length,
            inInclusiveRange(level.minDigits, level.maxDigits),
            reason: reason);
        for (final n in numbers) {
          expect('$n'.length, greaterThanOrEqualTo(2), reason: reason);
          expect('$n'.length, lessThanOrEqualTo('${numbers.first}'.length),
              reason: reason);
        }
        final carries = columnCarries(numbers);
        if (level.carry == SafeCarry.none) {
          expect(carries.every((c) => c == 0), isTrue, reason: reason);
        } else {
          expect(carries.any((c) => c > 0), isTrue, reason: reason);
        }
        // Jede Spaltensumme passt aufs Rad und ist nie 0.
        for (final s in columnSums(numbers)) {
          expect(s, inInclusiveRange(1, numbers.length * 10 - 1),
              reason: reason);
        }
      }
    }
    expect(safeLevels.where((l) => l.master).length, 1);
    expect(safeLevels.last.master, isTrue);
  });

  test('Ziffern und Überträge', () {
    expect(digitAt(478, 0), 8);
    expect(digitAt(478, 2), 4);
    expect(digitAt(478, 3), isNull);
    expect(columnCarries([478, 356]), [0, 1, 1]);
    expect(columnSums([478, 356]), [14, 13, 8]);
    expect(columnSums([999, 999, 99]), [27, 29, 20]);
  });

  test('Spalte für Spalte zur richtigen Summe', () {
    final game = SafeGame(level: safeLevels[1], rng: Random(3));
    final rounds = game.level.rounds;
    expect(rounds, 10);
    for (var round = 0; round < rounds; round++) {
      final numbers = List.of(game.numbers);
      final sum = numbers.fold(0, (a, b) => a + b);
      expect(game.wheelMax, 19);
      final result = solveRound(game);
      // Die Ergebnisziffern ergeben genau die Summe.
      final digits = game.result.reversed
          .skipWhile((d) => d == null)
          .map((d) => d!)
          .join();
      expect(int.parse(digits), sum, reason: '$numbers');
      if (round < rounds - 1) {
        expect(result, SafeTry.roundDone);
        game.nextRound();
      } else {
        expect(result, SafeTry.finished);
      }
    }
    expect(game.finished, isTrue);
    expect(game.stars, 3);
  });

  test('Übertrag wandert in die nächste Spalte', () {
    final game = SafeGame(level: safeLevels[1]);
    game.numbers = [48, 16];
    game.carries = [null, null];
    game.result = [null, null, null];
    expect(game.expected, 14);
    expect(game.settle(14), SafeTry.correct);
    expect(game.result[0], 4);
    expect(game.carries[1], 1);
    expect(game.expected, 6);
  });

  test('Letzte Spalte: beide Ziffern ins Ergebnis', () {
    final game = SafeGame(level: safeLevels[1]);
    game.numbers = [85, 47];
    game.carries = [null, null];
    game.result = [null, null, null];
    game.settle(12);
    expect(game.expected, 13);
    game.settle(13);
    expect(game.result, [2, 3, 1]);
  });

  test('Falsche Zahl: kein Fehler, einfach weiterdrehen', () {
    final game = SafeGame(level: safeLevels[0], rng: Random(1));
    final want = game.expected;
    for (var v = 0; v <= game.wheelMax; v++) {
      if (v != want) expect(game.settle(v), SafeTry.ignored);
    }
    expect(game.column, 0);
    expect(game.result[0], isNull);
    expect(game.settle(want), SafeTry.correct);
    expect(game.column, 1);
    expect(game.stars, 3);
  });

  test('Fortschritt wird gespeichert', () async {
    SharedPreferences.setMockInitialValues({});
    final progress = await SafeProgress.load();
    progress.completeLevel(2, 2);
    progress.completeLevel(2, 1);
    expect(progress.starsFor(2), 2);
    final again = await SafeProgress.load();
    expect(again.starsFor(2), 2);
    expect(again.totalStars, 2);
  });

  testWidgets('Rad auf die Summe drehen: klick', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const seed = 5;
    final level = safeLevels[1];
    final numbers = level.taskFor(Random(seed));
    final firstSum = columnSums(numbers).first;

    await tester.pumpWidget(CupertinoApp(
      home: SafeGameScreen(
        level: level,
        progress: SafeProgress.inMemory(),
        sound: SoundService.disabled(),
        seed: seed,
      ),
    ));
    await tester.pump();
    expect(find.text('Dreh das Rad bei den Einern'), findsOneWidget);

    // Rad der Einer (das erste) Raste für Raste nach oben drehen.
    final wheel = find.byType(CupertinoPicker).first;
    final extent = tester.getSize(wheel).height * 0.8 / 2.9;
    for (var i = 0; i < firstSum; i++) {
      await tester.drag(wheel, Offset(0, -extent),
          touchSlopY: 0, warnIfMissed: false);
      await tester.pumpAndSettle();
    }
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Dreh das Rad bei den Zehnern'), findsOneWidget);

    // Die übrigen Spalten auch lösen: „Tresor offen!“ (ohne Überlauf).
    final fly = find.byWidgetPredicate((w) =>
        w is CustomPaint && w.painter.runtimeType.toString() == '_FlyPainter');
    (int?, double) flyState() {
      final painter = tester.widget<CustomPaint>(fly).painter as dynamic;
      return (
        painter.col as int?,
        (painter.animation as Animation<double>).value,
      );
    }

    final sums = columnSums(numbers);
    for (var col = 1; col < sums.length; col++) {
      final w = find.byType(CupertinoPicker).at(col);
      for (var i = 0; i < sums[col]; i++) {
        await tester.drag(w, Offset(0, -extent),
            touchSlopY: 0, warnIfMissed: false);
        if (i < sums[col] - 1) {
          await tester.pumpAndSettle();
          continue;
        }
        // Nach dem Klick: Im ersten Bild mit fliegenden Ziffern stehen sie
        // noch am Anfang (unsichtbar), nicht schon unten im Ergebnis.
        double? first;
        for (var f = 0; f < 90 && first == null; f++) {
          await tester.pump(const Duration(milliseconds: 16));
          final (c, v) = flyState();
          if (c != null) first = v;
        }
        expect(first, 0);
        await tester.pumpAndSettle();
      }
    }
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Tresor offen!'), findsOneWidget);
    expect(find.text('Geknackt!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Dreh das Rad bei den Einern'), findsOneWidget);
  });
}
