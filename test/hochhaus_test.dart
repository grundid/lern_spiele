import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/hochhaus/city_view.dart';
import 'package:ein_mal_eins/hochhaus/tower_game.dart';
import 'package:ein_mal_eins/hochhaus/tower_game_screen.dart';
import 'package:ein_mal_eins/hochhaus/tower_level_screen.dart';
import 'package:ein_mal_eins/hochhaus/tower_progress.dart';
import 'package:ein_mal_eins/hochhaus/tower_puzzle.dart';
import 'package:ein_mal_eins/hochhaus/tower_puzzles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Zählt Lösungen durch Ausprobieren, unabhängig vom Logik-Löser (bis 2).
int countSolutions(TowerPuzzle p) {
  final n = p.size;
  final g = List.filled(n * n, 0);
  var count = 0;
  bool fits(TowerSide side, int i) {
    final clue = p.clues(side)[i];
    return clue == 0 ||
        visibleTowers([for (final c in p.line(side, i)) g[c]]) == clue;
  }

  void go(int i) {
    if (count > 1) return;
    if (i == n * n) {
      count++;
      return;
    }
    final r = i ~/ n, c = i % n;
    for (var v = 1; v <= n; v++) {
      if ((p.givens[i] ?? v) != v) continue;
      var ok = true;
      for (var k = 0; k < c; k++) {
        if (g[r * n + k] == v) ok = false;
      }
      for (var k = 0; k < r; k++) {
        if (g[k * n + c] == v) ok = false;
      }
      if (!ok) continue;
      g[i] = v;
      if (c == n - 1 &&
          !(fits(TowerSide.left, r) && fits(TowerSide.right, r))) {
        continue;
      }
      if (r == n - 1 &&
          !(fits(TowerSide.top, c) && fits(TowerSide.bottom, c))) {
        continue;
      }
      go(i + 1);
    }
    g[i] = 0;
  }

  go(0);
  return count;
}

void main() {
  Widget game(int level, TowerProgress progress) => MaterialApp(
        home: TowerGameScreen(
          level: level,
          progress: progress,
          sound: SoundService.disabled(),
        ),
      );

  test('Sichtbare Hochhäuser zählen', () {
    expect(visibleTowers([1, 2, 3, 4]), 4);
    expect(visibleTowers([4, 1, 2, 3]), 1);
    expect(visibleTowers([2, 1, 4, 3]), 2);
  });

  test('Alle Level: ohne Raten lösbar, Lösung erfüllt alle Regeln', () {
    expect(towerPuzzles, hasLength(30));
    final cities = <String>{};
    for (final (index, p) in towerPuzzles.indexed) {
      final heights = p.solve()?.heights;
      expect(heights, isNotNull, reason: 'Level ${index + 1}');
      expect(cities.add('$heights'), isTrue, reason: 'Level ${index + 1}');
      for (final side in TowerSide.values) {
        for (var i = 0; i < p.size; i++) {
          final row = [for (final c in p.line(side, i)) heights![c]];
          expect(row.toSet(), hasLength(p.size));
          final clue = p.clues(side)[i];
          if (clue != 0) expect(visibleTowers(row), clue);
        }
      }
    }
  });

  test('Bis 5×5 bestätigt Ausprobieren: genau eine Lösung', () {
    for (final (index, p) in towerPuzzles.indexed) {
      if (p.size > 5) continue;
      expect(countSolutions(p), 1, reason: 'Level ${index + 1}');
    }
  });

  test('Eintragen, Notizen, Doppelte und Tipps', () {
    final g = TowerGame(towerPuzzles.first);
    g
      ..toggleNoteMode()
      ..tapCell(0)
      ..enter(1)
      ..enter(2);
    expect(g.notes[0], {1, 2});
    expect(g.values[0], 0);
    g.toggleNoteMode();

    // Jeder Tipp macht das Haus höher, danach ist das Feld wieder leer.
    for (final height in [1, 2, 3, 0, 1, 2]) {
      g.tapCell(1);
      expect(g.values[1], height);
    }
    // Die 2 steht nun in der Reihe und wird in der Notiz ausgeblendet, die
    // 1 vom Vorbeitippen ist noch da.
    expect(g.visibleNotes(0), {1});
    g
      ..tapCell(2)
      ..enter(2);
    expect(g.duplicates, {1, 2});
    g.erase();
    expect(g.values[2], 0);

    // Tipps berichtigen zuerst Fehler, dann füllen sie auf.
    expect(g.stars, 3);
    while (!g.isSolved) {
      g.hint();
    }
    expect(g.duplicates, isEmpty);
    expect(g.stars, 1);
    g.dispose();
  });

  test('Jede Größe beginnt mit einem offenen Level', () {
    final p = TowerProgress.inMemory();
    expect(p.isUnlocked(1), isTrue);
    expect(p.isUnlocked(2), isFalse);
    expect(p.isUnlocked(6), isTrue);
    expect(p.isUnlocked(16), isTrue);
    expect(p.isUnlocked(26), isTrue);
    p.completeLevel(1, 2);
    expect(p.isUnlocked(2), isTrue);
  });

  testWidgets('Lösen zeigt die Stadt, vorher gibt es kein 3D', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final progress = TowerProgress.inMemory();
    await tester.pumpWidget(game(1, progress));
    final heights = towerPuzzles.first.solve()!.heights;
    for (var i = 0; i < 9; i++) {
      expect(find.byType(CityView), findsNothing);
      final board = tester.getRect(find.byType(TowerBoard));
      final cell = board.width / (3 + 2 * clueMargin);
      for (var tap = 0; tap < heights[i]; tap++) {
        await tester.tapAt(board.topLeft +
            Offset(clueMargin + i % 3 + 0.5, clueMargin + i ~/ 3 + 0.5) * cell);
        await tester.pump();
      }
    }
    expect(find.byType(CityView), findsOneWidget);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Deine Stadt steht!'), findsOneWidget);
    expect(progress.starsFor(1), 3);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Nächstes Level'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Level 2'), findsOneWidget);
  });

  testWidgets('Alle Bildschirme passen auf iPad und iPhone', (tester) async {
    addTearDown(tester.view.reset);
    final progress = TowerProgress.inMemory();
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1640, 2360), 2.0),
      (const Size(1206, 2622), 3.0),
      (const Size(2622, 1206), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      await tester.pumpWidget(MaterialApp(
        home: TowerLevelScreen(
            progress: progress, sound: SoundService.disabled()),
      ));
      expect(tester.takeException(), isNull, reason: 'Auswahl $size');
      for (final level in [1, 30]) {
        await tester.pumpWidget(game(level, progress));
        expect(tester.takeException(), isNull, reason: 'Level $level $size');
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}
