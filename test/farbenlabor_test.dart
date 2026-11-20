import 'package:ein_mal_eins/farbenlabor/lab_game.dart';
import 'package:ein_mal_eins/farbenlabor/lab_levels.dart';
import 'dart:math';

import 'package:ein_mal_eins/farbenlabor/lab_state.dart';
import 'package:ein_mal_eins/farbenlabor/tube_painter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Gießen: nur oberste Farbe, nur auf gleiche Farbe oder leer', () {
    final s = LabState.parse('0011|1000|2|');
    expect(s.topRun(0), 2);
    // Glas 0 (oben 1,1) auf Glas 3 (leer): beide Einsen fließen.
    expect(s.pourAmount(0, 3), 2);
    // Auf Glas 2 (oben 2): andere Farbe → geht nicht.
    expect(s.pourAmount(0, 2), 0);
    // Glas 1 (oben 0,0,0) auf Glas 0 (oben 1) → geht nicht.
    expect(s.pourAmount(1, 0), 0);
    // Nur so viel, wie Platz ist.
    final t = LabState.parse('0000|1110|1');
    expect(t.pourAmount(2, 1), 0); // oben 0 ≠ 1
    final u = LabState.parse('111|11|');
    expect(u.pourAmount(1, 0), 1);
    final poured = u.pour(1, 0);
    expect(poured.encode(), '1111|1|');
  });

  test('Gelöst, wenn jedes Glas leer oder einfarbig voll ist', () {
    expect(LabState.parse('0000|1111||').isSolved, isTrue);
    expect(LabState.parse('0000|111|1|').isSolved, isFalse);
  });

  test('Alle Level: richtige Größe, je 4 Schichten pro Farbe, lösbar', () {
    expect(labLevels, hasLength(20));
    var previous = 0;
    for (final level in labLevels) {
      final s = level.start;
      final colors = s.colorCount;
      expect(colors, inInclusiveRange(3, 10));
      expect(colors, greaterThanOrEqualTo(previous));
      previous = colors;
      expect(s.tubes.length, colors + 2);
      for (var c = 0; c < colors; c++) {
        expect(s.tubes.expand((t) => t).where((x) => x == c), hasLength(4));
      }
      expect(s.isSolved, isFalse);
      expect(solveLab(s), isNotNull, reason: 'Level ${level.number}');
    }
  });

  test('Spiel: auswählen, gießen, ungültig, rückgängig, Extra-Glas', () {
    final game = LabGame(labLevels.first);
    final solution = solveLab(game.state)!;
    final (from, to) = solution.first;
    expect(game.tap(from).$1, LabTapResult.selected);
    final (result, pour) = game.tap(to);
    expect(result, LabTapResult.poured);
    expect(pour!.from, from);
    expect(game.moves, 1);

    game.undo();
    expect(game.undoUsed, isTrue);
    expect(game.stars, 2);
    expect(game.state.encode(), labLevels.first.data);

    game.addTube();
    expect(game.state.tubes.length, labLevels.first.tubes + 1);
    expect(game.stars, 1);
    expect(game.canAddTube, isFalse);
  });

  test('Spiel: Lösung nachspielen ergibt 3 Sterne', () {
    final game = LabGame(labLevels[5]);
    final solution = solveLab(game.state)!;
    LabTapResult? last;
    for (final (from, to) in solution) {
      game.tap(from);
      last = game.tap(to).$1;
    }
    expect(last, LabTapResult.solved);
    expect(game.isSolved, isTrue);
    expect(game.stars, 3);
  });

  test('Kippwinkel: je weniger Flüssigkeit, desto steiler (max. 90°)', () {
    const w = 60.0;
    const h = w * 3.9;
    final angles = [
      for (final v in [4.0, 3.0, 2.0, 1.0, 0.2])
        TubePainter.pourAngle(w, h, 4, v),
    ];
    for (var i = 1; i < angles.length; i++) {
      expect(angles[i], greaterThan(angles[i - 1]));
    }
    expect(angles.first, greaterThan(0.3));
    expect(angles.last, lessThanOrEqualTo(pi / 2));
  });
}
