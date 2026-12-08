import 'dart:io';

import 'package:ein_mal_eins/buchstaben/letter_levels.dart';
import 'package:ein_mal_eins/nachspuren/trace_checker.dart';
import 'package:ein_mal_eins/nachspuren/trace_progress.dart';
import 'package:ein_mal_eins/nachspuren/trace_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Spur: senkrechter Strich bei x = 25 von y = 10 bis 40, 3 Zellen breit.
TraceChecker lineChecker() => TraceChecker(
      width: 50,
      height: 50,
      target: [
        for (var y = 0; y < 50; y++)
          for (var x = 0; x < 50; x++) x >= 24 && x <= 26 && y >= 10 && y <= 40
      ],
      tolerance: 3,
      maxGap: 5,
    );

/// Spur wie ein „i“: Strich bei x = 25 (y 20–40) und Punkt bei y 10–13.
TraceChecker iChecker() => TraceChecker(
      width: 50,
      height: 50,
      target: [
        for (var y = 0; y < 50; y++)
          for (var x = 0; x < 50; x++)
            x >= 24 && x <= 26 && ((y >= 20 && y <= 40) || (y >= 10 && y <= 13))
      ],
      tolerance: 3,
      maxGap: 5,
    );

void main() {
  test('sauber nachgespurt: alles abgedeckt, alles genau', () {
    final c = lineChecker();
    c.addPoint(const Offset(25.5, 10));
    c.addSegment(const Offset(25.5, 10), const Offset(25.5, 41));
    expect(c.coverage, closeTo(1, 0.001));
    expect(c.accuracy, 1);
    expect(c.complete, isTrue);
  });

  test('ohne i-Punkt ist das i nicht fertig', () {
    final c = iChecker();
    c.addSegment(const Offset(25.5, 20), const Offset(25.5, 41));
    expect(c.coverage, greaterThan(0.8));
    expect(c.complete, isFalse);
    c.addSegment(const Offset(25.5, 11), const Offset(25.5, 13));
    expect(c.complete, isTrue);
  });

  test('ein fehlendes Stück in der Mitte verhindert das Fertig', () {
    final c = lineChecker();
    c.addSegment(const Offset(25.5, 10), const Offset(25.5, 18));
    c.addSegment(const Offset(25.5, 32), const Offset(25.5, 41));
    expect(c.largestGap, greaterThan(5));
    expect(c.complete, isFalse);
  });

  test('halb nachgespurt reicht nicht', () {
    final c = lineChecker();
    c.addSegment(const Offset(25.5, 10), const Offset(25.5, 25));
    expect(c.complete, isFalse);
    expect(c.accuracy, 1);
  });

  test('wildes Kritzeln über alles ist ungenau', () {
    final c = lineChecker();
    for (var y = 2.0; y < 48; y += 4) {
      c.addSegment(Offset(2, y), Offset(48, y));
    }
    expect(c.complete, isTrue);
    expect(c.accuracy, lessThan(traceMinAccuracy));
  });

  test('leicht daneben ist noch genau genug', () {
    final c = lineChecker();
    c.addSegment(const Offset(28, 9), const Offset(23, 41));
    expect(c.complete, isTrue);
    expect(c.accuracy, greaterThan(0.85));
  });

  test('Löschen setzt alles zurück', () {
    final c = lineChecker();
    c.addSegment(const Offset(25.5, 10), const Offset(25.5, 41));
    c.clear();
    expect(c.coverage, 0);
    expect(c.hasInk, isFalse);
  });

  test('16 Stiftfarben, Auswahl wird gespeichert', () async {
    expect(tracePenColors.length, 16);
    expect(tracePenColors.toSet().length, 16);
    SharedPreferences.setMockInitialValues({});
    final a = await TraceProgress.load();
    expect(a.penColor, 0);
    a.penColor = 9;
    a.completeLevel(1, 2);
    final b = await TraceProgress.load();
    expect(b.penColor, 9);
    expect(b.starsFor(1), 2);
  });

  test('Sterne aus der Genauigkeit', () {
    expect(traceStars(0.95), 3);
    expect(traceStars(0.8), 2);
    expect(traceStars(0.6), 1);
  });

  test('Spur aus der echten Grundschrift für alle Buchstaben', () async {
    final loader = FontLoader(grundschrift)
      ..addFont(Future.value(ByteData.sublistView(
          File('assets/fonts/Grundschrift-Regular.otf').readAsBytesSync())));
    await loader.load();
    final layout = TraceLayout(600);
    for (final l in letterLevels) {
      for (final letter in [l.upper, l.lower]) {
        final c = await layout.buildChecker(letter);
        expect(c.hasTarget, isTrue, reason: letter);
        // Wer genau die Spur abfährt, besteht.
        for (var y = 0; y < c.height; y++) {
          for (var x = 0; x < c.width; x++) {
            if (c.isTarget(x, y)) c.addPoint(Offset(x + 0.5, y + 0.5));
          }
        }
        expect(c.coverage, 1, reason: letter);
        expect(c.complete, isTrue, reason: letter);
        expect(c.accuracy, 1, reason: letter);
      }
    }
  });
}
