import 'dart:math';
import 'dart:typed_data';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/bewegung/body.dart';
import 'package:ein_mal_eins/bewegung/body_source.dart';
import 'package:ein_mal_eins/bewegung/fake_body_source.dart';
import 'package:ein_mal_eins/hampelmann/jack_counter.dart';
import 'package:ein_mal_eins/hampelmann/jack_progress.dart';
import 'package:ein_mal_eins/hampelmann/jack_select_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Springt [n]-mal und liefert alle erkannten Versuche.
List<Jack> jump(
  JackTier tier, {
  int n = 10,
  double seconds = 1,
  double fps = 30,
  double lag = 0,
  double top = 1,
  double width = 0.95,
  double shut = 0.25,
  double arms = 1,
  double feet = 1,
  double legs = 1.65,
  double scale = 0.2,
  double drop = 0,
  bool stayOpen = false,
}) {
  final random = Random(1);
  final counter = JackCounter(tier);
  double wave(double x) =>
      x < 0 || x > n * seconds ? 0 : (1 - cos(2 * pi * x / seconds)) / 2;
  final jacks = <Jack>[];
  for (var t = -1.0; t < n * seconds + 1.5; t += 1 / fps) {
    final open = stayOpen && t > seconds / 2 && t < n * seconds + 0.7;
    final f = fakeBody(t,
        hands: arms * wave(t - lag),
        feet: open ? 1 : feet * wave(t),
        top: top,
        width: width,
        shut: shut,
        legs: legs,
        scale: scale,
        noise: 0.04,
        random: random);
    final jack = counter.feed(BodyFrame(
      time: t,
      aspect: f.aspect,
      points: {
        for (final MapEntry(:key, :value) in f.points.entries)
          if (key.index < Joint.leftElbow.index || random.nextDouble() >= drop)
            key: value,
      },
    ));
    if (jack != null) jacks.add(jack);
  }
  return jacks;
}

void main() {
  void allClean(List<Jack> jacks, [int n = 10]) {
    expect(jacks, hasLength(n));
    expect(jacks.expand((j) => j.flaws), isEmpty);
  }

  void allFlawed(List<Jack> jacks, JackFlaw flaw, [int n = 10]) {
    expect(jacks, hasLength(n));
    expect(jacks.every((j) => j.flaws.contains(flaw)), isTrue);
  }

  test('zählt saubere Hampelmänner in jeder Stufe', () {
    for (final tier in JackTier.values) {
      allClean(jump(tier));
      allClean(jump(tier, scale: 0.1)); // weit weg
    }
    const tier = JackTier.skilled;
    allClean(jump(tier, seconds: 0.6));
    allClean(jump(tier, seconds: 2.5));
    allClean(jump(tier, seconds: 0.8, fps: 15));
    allClean(jump(tier, drop: 0.15));
    allClean(jump(tier, lag: 0.12));
  });

  test('kurze Kinderbeine zählen genauso', () {
    for (final tier in JackTier.values) {
      allClean(jump(tier, legs: 1.25));
    }
  });

  test('die Stufen sind verschieden streng', () {
    allClean(jump(JackTier.beginner, width: 0.62));
    allFlawed(jump(JackTier.skilled, width: 0.6), JackFlaw.feet);
    allClean(jump(JackTier.skilled, width: 0.77));
    allFlawed(jump(JackTier.pro, width: 0.77), JackFlaw.feet);
    allClean(jump(JackTier.beginner, shut: 0.38));
    allFlawed(jump(JackTier.pro, shut: 0.42), JackFlaw.close);
    allClean(jump(JackTier.beginner, top: 0.25));
    allFlawed(jump(JackTier.skilled, top: 0.25), JackFlaw.hands);
    allClean(jump(JackTier.beginner, n: 1, seconds: 2, lag: 0.6), 1);
    allFlawed(jump(JackTier.skilled, n: 1, seconds: 2, lag: 0.6),
        JackFlaw.together, 1);
  });

  test('nur Arme oder nur Beine ist kein Hampelmann', () {
    for (final tier in JackTier.values) {
      final arms = jump(tier, feet: 0);
      allFlawed(arms, JackFlaw.noLegs);
      final legs = jump(tier, arms: 0);
      allFlawed(legs, JackFlaw.noArms);
      expect([...arms, ...legs].any((j) => j.counts), isFalse);
    }
  });

  test('bleiben die Füße offen, kommt ein Tipp', () {
    allFlawed(jump(JackTier.skilled, n: 1, stayOpen: true), JackFlaw.close, 1);
    allFlawed(jump(JackTier.skilled, n: 5, stayOpen: true), JackFlaw.close, 5);
  });

  test('Stehen und Wackeln zählt nicht', () {
    for (final tier in JackTier.values) {
      expect(jump(tier, arms: 0, feet: 0), isEmpty);
      expect(jump(tier, arms: 0.25, feet: 0.2), isEmpty);
    }
  });

  test('Punkte der Kamera werden richtig gelesen', () {
    final v = Float64List(2 + 2 * Joint.values.length)
      ..fillRange(2, 2 + 2 * Joint.values.length, double.nan);
    v[0] = 12.5;
    v[1] = 0.75;
    v[2 + 2 * Joint.leftWrist.index] = 0.2;
    v[3 + 2 * Joint.leftWrist.index] = 0.9;
    final f = CameraBodySource.decode(v);
    expect(f.time, 12.5);
    expect(f.points, {Joint.leftWrist: const Offset(0.2, 0.9)});
    expect(f.at(Joint.leftWrist)!.dx, closeTo(0.15, 1e-9));
    final nobody = Float64List.fromList([1, 0.75]);
    expect(CameraBodySource.decode(nobody).points, isEmpty);
  });

  test('Stufe, Sterne und Aufstieg gehören zum Profil', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await JackProgress.load(prefix: 'p1_');
    expect(p.tier, JackTier.beginner);
    expect(p.finishRound(10, 5), 1);
    expect(p.finishRound(10, 6), 2);
    expect(p.finishRound(10, 9), 3);
    expect(p.finishRound(5, 5), 3);
    expect(p.nextTier, isNull);
    p.finishRound(5, 5);
    expect(p.nextTier, JackTier.skilled);
    p.stay();
    expect(p.nextTier, isNull);
    p.tier = JackTier.pro;
    for (var i = 0; i < 4; i++) {
      p.finishRound(20, 20);
    }
    expect(p.nextTier, isNull);

    final again = await JackProgress.load(prefix: 'p1_');
    expect(again.tier, JackTier.pro);
    expect(again.starsFor(JackTier.beginner, 10), 3);
    expect(again.totalStars, 9);
    final other = await JackProgress.load(prefix: 'p2_');
    expect(other.tier, JackTier.beginner);
    expect(other.totalStars, 0);
  });

  group('Spiel', () {
    late FakeBodySource source;
    late JackProgress progress;
    var time = 100.0;

    setUp(() {
      source = FakeBodySource();
      progress = JackProgress.inMemory();
    });

    /// Spielt [seconds] lang Bilder ab, 30 pro Sekunde.
    Future<void> play(WidgetTester tester, double seconds,
        [BodyFrame Function(double t, double now)? frame]) async {
      for (var i = 0; i < seconds * 30; i++) {
        time += 1 / 30;
        source.add(frame?.call(i / 30, time) ?? fakeBody(time));
        await tester.pump(const Duration(microseconds: 33334));
      }
    }

    BodyFrame jumping(double t, double now, {double top = 1}) {
      final w = (1 - cos(2 * pi * t)) / 2;
      return fakeBody(now, hands: w, feet: w, top: top);
    }

    Future<void> open(WidgetTester tester, {int round = 5}) async {
      await tester.pumpWidget(MaterialApp(
        home: JackSelectScreen(
          progress: progress,
          sound: SoundService.disabled(),
          source: () => source,
        ),
      ));
      await tester.tap(find.text('$round'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('eine ganze Runde ohne das Gerät anzufassen', (tester) async {
      await open(tester);
      expect(source.running, isTrue);
      expect(find.text('Stell dich ganz ins Bild'), findsOneWidget);

      await play(tester, 0.3, (_, now) => BodyFrame(time: now, aspect: 0.75));
      expect(find.text('Ich sehe dich nicht'), findsOneWidget);
      await play(tester, 0.6, (_, now) {
        final f = fakeBody(now);
        return BodyFrame(time: now, aspect: f.aspect, points: {
          for (final e in f.points.entries)
            if (e.key.index < Joint.leftAnkle.index) e.key: e.value,
        });
      });
      expect(find.text('Ich sehe deine Füße nicht. Geh weiter zurück'),
          findsOneWidget);
      await play(tester, 0.6, (_, now) => fakeBody(now, hands: 1, feet: 1));
      expect(find.text('Füße zusammen, Arme runter'), findsOneWidget);

      await play(tester, 1.2);
      expect(find.text('Gleich geht es los!'), findsOneWidget);
      await play(tester, 3.2);
      expect(find.text('0'), findsOneWidget);

      // Vier saubere, dann einer mit zu niedrigen Händen.
      await play(tester, 4, jumping);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Super!'), findsOneWidget);
      await play(tester, 1, (t, now) => jumping(t, now, top: 0.1));
      expect(find.text('Geschafft!'), findsOneWidget);
      expect(find.text('4 von 5 waren sauber!'), findsOneWidget);
      expect(source.running, isFalse);
      expect(progress.starsFor(JackTier.beginner, 5), 2);

      await tester.tap(find.text('Nochmal'));
      await tester.pump();
      await tester.pump();
      expect(source.running, isTrue);
      expect(find.text('Stell dich ganz ins Bild'), findsOneWidget);
      await tester.tap(find.byTooltip('Zurück'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(source.running, isFalse);
      expect(find.text('Hampelmann'), findsOneWidget);
    });

    testWidgets('nach drei guten Runden kommt die nächste Stufe',
        (tester) async {
      progress
        ..finishRound(5, 5)
        ..finishRound(5, 5);
      await open(tester);
      await play(tester, 4.5);
      await play(tester, 5, jumping);
      expect(find.text('Alle 5 waren sauber!'), findsOneWidget);
      await tester.tap(find.text('Ja, Geübt!'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(progress.tier, JackTier.skilled);
      // Es geht gleich weiter, niemand muss zum Gerät.
      expect(find.text('Stell dich ganz ins Bild'), findsOneWidget);
      expect(source.running, isTrue);
    });

    testWidgets('ohne Kamera gibt es eine Erklärung', (tester) async {
      source = FakeBodySource(problem: BodyProblem.denied);
      await open(tester);
      expect(find.text(BodyProblem.denied.text), findsOneWidget);
    });

    testWidgets('alles passt auf iPad und iPhone', (tester) async {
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
        progress = JackProgress.inMemory()
          ..finishRound(20, 20)
          ..finishRound(20, 20);
        await tester.pumpWidget(const SizedBox());
        await open(tester, round: 20);
        await play(tester, 0.6, (_, now) => fakeBody(now, hands: 1, feet: 1));
        await play(tester, 1.2);
        expect(find.text('Gleich geht es los!'), findsOneWidget);
        await play(tester, 3.2);
        await play(tester, 2, jumping);
        await play(tester, 1, (t, now) => jumping(t, now, top: 0.1));
        expect(find.text('3'), findsOneWidget);
        await play(tester, 17, jumping);
        expect(find.text('Ja, Geübt!'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$size');
        await tester.tap(find.text('Noch nicht'));
        await tester.pump();
        expect(find.text('Nochmal'), findsOneWidget);
      }
    });
  });
}
