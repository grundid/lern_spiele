import 'dart:io';
import 'dart:math';

import 'package:ein_mal_eins/schiebepuzzle/slide_board.dart';
import 'package:ein_mal_eins/schiebepuzzle/slide_levels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Gelöstes Brett: 1 … n²-1 und Lücke unten rechts', () {
    final b = SlideBoard.solved(3);
    expect(b.tiles, [1, 2, 3, 4, 5, 6, 7, 8, 0]);
    expect(b.isSolved, isTrue);
    expect(b.manhattan, 0);
    final hundred = SlideBoard.solved(10);
    expect(hundred.tiles.length, 100);
    expect(hundred.tiles[98], 99);
    expect(hundred.tiles.last, 0);
  });

  test('Antippen schiebt eine ganze Reihe oder Spalte', () {
    final b = SlideBoard.solved(4);
    // Lücke ist auf 15. Antippen von 12 (gleiche Zeile, ganz links)
    expect(b.tap(12), 3);
    expect(b.tiles.sublist(12), [0, 13, 14, 15]);
    // Antippen von 0 (gleiche Spalte) schiebt die Spalte nach unten.
    expect(b.tap(0), 3);
    expect([b.tiles[0], b.tiles[4], b.tiles[8], b.tiles[12]], [0, 1, 5, 9]);
    // Diagonal → nichts passiert.
    expect(b.tap(5), 0);
    expect(b.tap(b.blank), 0);
  });

  test('Mischen ergibt lösbare, ungelöste Bretter für 3×3 bis 10×10', () {
    for (var size = 3; size <= 10; size++) {
      for (var seed = 0; seed < 5; seed++) {
        final b = SlideBoard.solved(size)..shuffle(Random(seed));
        expect(b.isSolved, isFalse);
        expect(b.blank, size * size - 1);
        expect(b.tiles.toSet().length, size * size);
        expect(SlideBoard.isSolvable(size, b.tiles), isTrue);
        expect(b.manhattan, greaterThan(size));
      }
    }
  });

  test('Lösbarkeitsprüfung erkennt vertauschte Plättchen', () {
    final tiles = SlideBoard.solved(4).tiles;
    expect(SlideBoard.isSolvable(4, tiles), isTrue);
    final swapped = [...tiles]
      ..[0] = 2
      ..[1] = 1;
    expect(SlideBoard.isSolvable(4, swapped), isFalse);
  });

  test('Bild-Level: mind. 10, Dateien vorhanden, Größen 3×3 bis 10×10', () {
    expect(pictureLevels.length, greaterThanOrEqualTo(10));
    expect(pictureLevels.first.size, 3);
    expect(pictureLevels.last.size, 10);
    for (var i = 0; i < pictureLevels.length; i++) {
      final level = pictureLevels[i];
      expect(File(level.asset).existsSync(), isTrue, reason: level.asset);
      expect(level.credit, isNotEmpty);
      if (i > 0) {
        expect(level.size, greaterThanOrEqualTo(pictureLevels[i - 1].size));
      }
    }
  });

  test('Zahlen-Modus deckt 3×3 bis zum Hunderterbrett ab', () {
    expect(numberSizes, [3, 4, 5, 6, 7, 8, 9, 10]);
  });
}
