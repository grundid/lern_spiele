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

  test('Gesamtnote: Wackeln zählt, gleichmäßiger Versatz nicht', () {
    TraceChecker traced(List<Offset> pts) {
      final c = lineChecker();
      c.addPoint(pts.first);
      for (var i = 1; i < pts.length; i++) {
        c.addSegment(pts[i - 1], pts[i]);
      }
      return c;
    }

    final exact = traced([const Offset(25.5, 10), const Offset(25.5, 41)]);
    // Gleichmäßig 2 Zellen daneben: sieht genauso ordentlich aus.
    final shifted = traced([const Offset(27.5, 10), const Offset(27.5, 41)]);
    // Mittig, aber im Zickzack ±2 Zellen.
    final wobbly = traced([
      for (var i = 0; i <= 10; i++)
        Offset(i.isEven ? 23.5 : 27.5, 10 + i * 3.1),
    ]);
    expect(exact.complete && shifted.complete && wobbly.complete, isTrue);
    expect(exact.meanDeviation, lessThan(0.5));
    expect(shifted.meanDeviation, lessThan(0.5));
    expect(wobbly.meanDeviation, greaterThan(0.8));
    expect(exact.quality, greaterThan(0.9));
    expect(shifted.quality, greaterThan(wobbly.quality));
    expect(exact.quality, greaterThan(wobbly.quality));
    exact.clear();
    expect(exact.quality, 0);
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

  test('Name wird gespeichert', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await TraceProgress.load();
    expect(a.name, isNull);
    a.name = '  Lena ';
    expect((await TraceProgress.load()).name, 'Lena');
    a.name = '   ';
    expect((await TraceProgress.load()).name, isNull);
  });

  test('Anfangspunkt: der größte Fleck', () {
    const n = 30;
    final mask = List<bool>.filled(n * n, false);
    void blob(int cx, int cy, int r) {
      for (var y = cy - r; y <= cy + r; y++) {
        for (var x = cx - r; x <= cx + r; x++) {
          mask[y * n + x] = true;
        }
      }
    }

    blob(5, 5, 1); // kleiner Punkt
    blob(20, 10, 3); // dicker Anfangspunkt
    blob(10, 25, 1);
    final dot = findStartDot(mask, n, n)!;
    expect(dot.center, const Offset(20.5, 10.5));
    expect(dot.radius, 3.5);
    expect(dot.contains(const Offset(22, 12)), isTrue);
    expect(dot.contains(const Offset(5, 5)), isFalse);
    expect(dot.contains(const Offset(26, 10), slack: 3), isTrue);
    expect(findStartDot(List.filled(n * n, false), n, n), isNull);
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
    final punkt = FontLoader(grundschriftPunkt)
      ..addFont(Future.value(ByteData.sublistView(
          File('assets/fonts/Grundschrift-Punkt.otf').readAsBytesSync())));
    await punkt.load();
    final layout = TraceLayout(600);
    for (final l in letterLevels) {
      for (final letter in [l.upper, l.lower]) {
        final c = await layout.buildChecker(letter);
        expect(c.hasTarget, isTrue, reason: letter);
        // Der Anfangspunkt liegt am Anfang der Spur (beim t im Schnitt
        // „Punkt“ etwas höher als die Spur, daher mit Spielraum).
        final dot = (await layout.buildStartDot(letter))!;
        var onTrack = false;
        for (var y = 0; y < c.height && !onTrack; y++) {
          for (var x = 0; x < c.width && !onTrack; x++) {
            onTrack = c.isTarget(x, y) &&
                dot.contains(Offset(x + 0.5, y + 0.5),
                    slack: layout.startSlack);
          }
        }
        expect(onTrack, isTrue, reason: 'Anfangspunkt von $letter');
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

  test('Kurze Striche zählen: Querstrich beim f, Schwanz beim Q', () async {
    await (FontLoader(grundschrift)
          ..addFont(Future.value(ByteData.sublistView(
              File('assets/fonts/Grundschrift-Regular.otf')
                  .readAsBytesSync()))))
        .load();
    final layout = TraceLayout(385);

    /// Fährt die Mittellinie ab, außer den Zellen, für die [skip] gilt.
    Future<TraceChecker> trace(
        String letter, bool Function(int x, int y) skip) async {
      final c = await layout.buildChecker(letter);
      for (var y = 0; y < c.height; y++) {
        for (var x = 0; x < c.width; x++) {
          if (c.isCenter(x, y) && !skip(x, y)) {
            c.addPoint(Offset(x + 0.5, y + 0.5));
          }
        }
      }
      return c;
    }

    // f: Querstrich (Zeilen 43–47) weglassen, nur der Schaft bleibt.
    final f =
        await trace('f', (x, y) => y >= 43 && y <= 47 && (x - 57).abs() > 1);
    expect(f.coverage, greaterThan(TraceChecker.totalCoverage));
    expect(f.largestGap, lessThanOrEqualTo(f.maxGap));
    expect(f.endsReached, isFalse);
    expect(f.complete, isFalse);
    expect((await trace('f', (x, y) => false)).complete, isTrue);

    // Q: Schwanz (innerhalb des Kreises unten rechts) weglassen.
    final q =
        await trace('Q', (x, y) => x >= 64 && x <= 71 && y >= 64 && y <= 71);
    expect(q.endsReached, isFalse);
    expect(q.complete, isFalse);
    expect((await trace('Q', (x, y) => false)).complete, isTrue);
  });
}
