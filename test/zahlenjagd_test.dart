import 'dart:math';

import 'package:ein_mal_eins/zahlenjagd/hunt_game.dart';
import 'package:ein_mal_eins/zahlenjagd/hunt_levels.dart';
import 'package:ein_mal_eins/zahlenjagd/hunt_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ein_mal_eins/zahlenjagd/hunt_screen.dart';

void main() {
  test('Zahlen ergeben genau die Zielzahl und sind höchstens 19', () {
    for (final level in huntLevels) {
      for (var seed = 0; seed < 200; seed++) {
        final rng = Random(seed);
        for (var round = 0; round < level.roundCount; round++) {
          final target = level.targetFor(round, rng);
          expect(target, inInclusiveRange(1, 100));
          final addends = level.addendsFor(target, rng);
          expect(addends.fold(0, (a, b) => a + b), target,
              reason: 'Level ${level.number}');
          for (final a in addends) {
            expect(a, inInclusiveRange(level.min, level.max));
            expect(a, lessThanOrEqualTo(huntMaxAddend));
          }
        }
      }
    }
  });

  test('Grundübungen: immer dieselbe Zahl', () {
    final plus3 = huntLevels[1];
    expect(plus3.addendsFor(12, Random()), [3, 3, 3, 3]);
    expect(huntLevels.last.isMaster, isTrue);
    expect(huntLevels.where((l) => l.isMaster).length, 1);
  });

  test('Spielablauf: Fehler, Hilfe, Runden und Sterne', () {
    final game = HuntGame(level: huntLevels[0], rng: Random(1));
    expect(game.target, 10);
    expect(game.addend, 2);
    expect(game.expected, 2);
    expect(game.tap(3), HuntTap.wrong);
    expect(game.showHint, isFalse);
    expect(game.tap(4), HuntTap.wrong);
    expect(game.showHint, isTrue);
    expect(game.tap(2), HuntTap.correct);
    expect(game.showHint, isFalse);
    expect(game.position, 2);
    for (final n in [4, 6, 8]) {
      expect(game.tap(n), HuntTap.correct);
    }
    expect(game.tap(10), HuntTap.roundDone);
    expect(game.path, [0, 2, 4, 6, 8, 10]);
    game.nextRound();
    expect(game.target, 16);
    expect(game.position, 0);
    for (var n = 2; n < 16; n += 2) {
      game.tap(n);
    }
    expect(game.tap(16), HuntTap.roundDone);
    game.nextRound();
    for (var n = 2; n < 20; n += 2) {
      game.tap(n);
    }
    expect(game.tap(20), HuntTap.finished);
    expect(game.finished, isTrue);
    expect(game.tap(22), HuntTap.ignored);
    expect(game.errors, 2);
    expect(game.stars, 2);
  });

  test('Zeit abgelaufen: Level verloren', () {
    expect(huntLevels.first.secondsPerTask, 10);
    expect(huntLevels.last.secondsPerTask, 5);
    final game = HuntGame(level: huntLevels[0], rng: Random(1));
    expect(game.tap(2), HuntTap.correct);
    expect(game.timeUp(), HuntTap.timeUp);
    expect(game.lost, isTrue);
    expect(game.finished, isFalse);
    expect(game.tap(4), HuntTap.ignored);
    expect(game.timeUp(), HuntTap.ignored);
  });

  test('Fortschritt wird gespeichert', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await HuntProgress.load();
    a.completeLevel(3, 2);
    a.completeLevel(3, 1);
    final b = await HuntProgress.load();
    expect(b.starsFor(3), 2);
    expect(b.totalStars, 2);
  });

  test('Hundertertafel: Zahl unter dem Finger', () {
    const size = Size(1150, 1000);
    final board = HuntBoard(size);
    // Die Tafel samt Papierrand passt ins Feld.
    expect(board.grid.inflate(board.cell * 0.12).top, greaterThanOrEqualTo(0));
    expect(board.grid.inflate(board.cell * 0.12).right,
        lessThanOrEqualTo(size.width));
    expect(board.rectOf(0).left, greaterThanOrEqualTo(0));
    for (final n in [1, 10, 11, 45, 91, 100]) {
      expect(board.numberAt(board.rectOf(n).center), n);
    }
    expect(board.numberAt(board.rectOf(0).center), isNull);
    expect(board.rectOf(0).right, lessThan(board.rectOf(1).left));
  });
}
