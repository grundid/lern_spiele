import 'dart:math';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/balken/beam_game.dart';
import 'package:ein_mal_eins/balken/beam_game_screen.dart';
import 'package:ein_mal_eins/balken/beam_progress.dart';
import 'package:ein_mal_eins/balken/beam_select_screen.dart';
import 'package:ein_mal_eins/bewegung/body.dart';
import 'package:ein_mal_eins/bewegung/fake_body_source.dart';
import 'package:ein_mal_eins/bewegung/jump.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Höhe eines Sprungs, der bei [at] am höchsten ist und 0,5 s dauert.
double hop(double t, double at, [double height = 0.25]) {
  final x = (t - at) / 0.25;
  return x.abs() >= 1 ? 0 : height * (1 - x * x);
}

/// Spielt eine Runde; [shift] ist der Fehler beim Absprung in Sekunden.
List<BeamResult> round(
  BeamTier tier, {
  double shift = 0,
  double height = 0.25,
  double legs = 1.65,
  bool legOnly = false,
  bool jump = true,
}) {
  final random = Random(2);
  final game = BeamGame(tier, 10, seed: 1);
  final detector = JumpDetector();
  final results = <BeamResult>[];
  for (var t = -1.0; !game.over && t < 60; t += 1 / 30) {
    final lift = !jump
        ? 0.0
        : game.beams.fold(0.0, (m, b) => max(m, hop(t, b.at + shift, height)));
    var f = fakeBody(t,
        lift: legOnly ? 0 : lift, legs: legs, noise: 0.03, random: random);
    if (legOnly) {
      final p = f.points[Joint.leftAnkle]!;
      f = BodyFrame(time: t, aspect: f.aspect, points: {
        ...f.points,
        Joint.leftAnkle: p + Offset(0, lift * 0.33),
      });
    }
    detector.feed(f);
    game.rise(t, detector.rise);
    if (game.update(t) case final r?) results.add(r);
  }
  return results;
}

void main() {
  Matcher all(BeamResult r) => equals(List.filled(10, r));

  test('rechtzeitige Sprünge schaffen jeden Balken', () {
    for (final tier in BeamTier.values) {
      expect(round(tier), all(BeamResult.cleared));
      expect(round(tier, shift: 0.1), all(BeamResult.cleared));
      expect(round(tier, shift: -0.1), all(BeamResult.cleared));
      expect(round(tier, legs: 1.25), all(BeamResult.cleared));
    }
  });

  test('die Stufen sind verschieden streng', () {
    expect(round(BeamTier.beginner, shift: -0.45), all(BeamResult.cleared));
    expect(round(BeamTier.pro, shift: -0.45), all(BeamResult.tooEarly));
    // Ein Sprung, der beim Anfänger überall reicht, ist für Profis zu klein.
    expect(round(BeamTier.beginner, height: 0.18), all(BeamResult.cleared));
    expect(round(BeamTier.pro, height: 0.18), contains(BeamResult.tooLow));
  });

  test('alle drei Höhen kommen in jeder Runde vor, zuerst eine niedrige', () {
    for (final count in [5, 10, 20]) {
      for (var seed = 0; seed < 20; seed++) {
        final heights = [
          for (final b in BeamGame(BeamTier.beginner, count, seed: seed).beams)
            b.height,
        ];
        expect(heights, hasLength(count));
        expect(heights.first, BeamHeight.low);
        expect(heights.toSet(), BeamHeight.values.toSet());
      }
    }
  });

  test('höhere Balken brauchen höhere Sprünge', () {
    // Der Sprung reicht für niedrige und mittlere, aber nicht für hohe.
    final heights = BeamGame(BeamTier.beginner, 10, seed: 1).beams;
    expect(round(BeamTier.beginner, height: 0.115), [
      for (final b in heights)
        b.height == BeamHeight.high ? BeamResult.tooLow : BeamResult.cleared,
    ]);
  });

  test('Tipps passen zum Fehler', () {
    expect(round(BeamTier.skilled, shift: -0.7), all(BeamResult.tooEarly));
    expect(round(BeamTier.skilled, shift: 0.6), all(BeamResult.tooLate));
  });

  test('Stehen oder ein Bein heben reicht nicht', () {
    for (final tier in BeamTier.values) {
      expect(round(tier, jump: false), isNot(contains(BeamResult.cleared)));
      expect(round(tier, legOnly: true), isNot(contains(BeamResult.cleared)));
    }
  });

  test('der Boden wandert mit, wenn das Kind anders steht', () {
    final d = JumpDetector();
    for (var t = 0.0; t < 3; t += 1 / 30) {
      final f = fakeBody(t);
      // Ab einer Sekunde steht es etwas weiter hinten, also höher im Bild.
      d.feed(BodyFrame(time: t, aspect: f.aspect, points: {
        for (final e in f.points.entries)
          e.key: e.value + Offset(0, t > 1 ? 0.012 : 0),
      }));
    }
    expect(d.rise.abs(), lessThan(0.01));
  });

  test('nach einer Pause kommen die offenen Balken wieder von vorn', () {
    final game = BeamGame(BeamTier.beginner, 5, seed: 1);
    final gap = game.beams[2].at - game.beams[1].at;
    game.beams.first.cleared = true;
    game.resume(20);
    expect(game.beams[1].at, closeTo(20 + 3.8, 1e-9));
    expect(game.beams[2].at - game.beams[1].at, closeTo(gap, 1e-9));
    expect(game.results, [true]);
  });

  group('Spiel', () {
    late FakeBodySource source;
    late BeamProgress progress;
    var time = 100.0;

    setUp(() {
      source = FakeBodySource();
      progress = BeamProgress.inMemory();
    });

    /// 30 Bilder je Sekunde; [lift] bekommt die Zeit seit Beginn.
    Future<void> play(WidgetTester tester, double seconds,
        {double Function(double t)? lift, bool there = true}) async {
      for (var i = 0; i < seconds * 30; i++) {
        time += 1 / 30;
        source.add(there
            ? fakeBody(time, scale: 0.12, lift: lift?.call(i / 30) ?? 0)
            : BodyFrame(time: time, aspect: 0.75));
        await tester.pump(const Duration(microseconds: 33334));
      }
    }

    Future<void> open(WidgetTester tester, {int round = 5}) async {
      await tester.pumpWidget(MaterialApp(
        home: BeamSelectScreen(
          progress: progress,
          sound: SoundService.disabled(),
          source: () => source,
        ),
      ));
      await tester.tap(find.text('$round'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BeamGameScreen), findsOneWidget);
    }

    /// Hüpft ständig kurz hintereinander, dann passt es immer.
    double hopping(double t) => 0.25 * pow(sin(t * pi / 0.5), 2).toDouble();

    testWidgets('eine ganze Runde', (tester) async {
      tester.view.physicalSize = const Size(1640, 2360);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await open(tester);
      await play(tester, 4.4);
      expect(find.text('0'), findsOneWidget);
      await play(tester, 4.5);
      // Stehen geblieben: der erste Balken ist getroffen.
      expect(find.text('1'), findsOneWidget);
      expect(find.text(BeamResult.none.tip), findsOneWidget);
      await play(tester, 15, lift: hopping);
      expect(find.text('Geschafft!'), findsOneWidget);
      expect(find.text('4 von 5 Balken übersprungen!'), findsOneWidget);
      expect(progress.starsFor(BeamTier.beginner, 5), 2);
      expect(source.running, isFalse);

      await tester.tap(find.text('Nochmal'));
      await tester.pump();
      await play(tester, 4.6);
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('ist das Kind weg, warten die Balken', (tester) async {
      tester.view.physicalSize = const Size(1640, 2360);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await open(tester);
      await play(tester, 4.4);
      await play(tester, 20, there: false);
      expect(find.text('Ich sehe dich nicht'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      await play(tester, 3);
      expect(find.text('0'), findsOneWidget);
      await play(tester, 2);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('alles passt auf iPad und iPhone, auch beim Drehen',
        (tester) async {
      addTearDown(tester.view.reset);
      for (final (size, ratio) in [
        (const Size(2360, 1640), 2.0),
        (const Size(1640, 2360), 2.0),
        (const Size(1206, 2622), 3.0),
        (const Size(2622, 1206), 3.0),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = ratio;
        source = FakeBodySource();
        await tester.pumpWidget(const SizedBox());
        await open(tester, round: 20);
        // Das Kamerabild dreht sich mit.
        BodyFrame body() => fakeBody(time,
            scale: 0.08,
            aspect: tester.view.physicalSize.aspectRatio > 1 ? 4 / 3 : 3 / 4);
        for (var i = 0; i < 4.4 * 30; i++) {
          time += 1 / 30;
          source.add(body());
          await tester.pump(const Duration(microseconds: 33334));
        }
        expect(find.text('0'), findsOneWidget, reason: '$size');
        for (var i = 0; i < 6 * 30; i++) {
          time += 1 / 30;
          source.add(body());
          await tester.pump(const Duration(microseconds: 33334));
        }
        expect(find.text('1'), findsOneWidget, reason: '$size');
        expect(tester.takeException(), isNull, reason: '$size');

        tester.view.physicalSize = size.flipped;
        await tester.pump();
        time += 1 / 30;
        source.add(body());
        await tester.pump();
        await tester.pump();
        expect(find.text('1'), findsNothing, reason: '$size');
        for (var i = 0; i < 4.6 * 30; i++) {
          time += 1 / 30;
          source.add(body());
          await tester.pump(const Duration(microseconds: 33334));
        }
        // Die Runde geht weiter.
        expect(find.text('1'), findsOneWidget, reason: '$size');
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });
  });
}
