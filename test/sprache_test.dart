import 'dart:async';
import 'dart:math';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/balken/beam_game.dart';
import 'package:ein_mal_eins/balken/beam_game_screen.dart';
import 'package:ein_mal_eins/balken/beam_progress.dart';
import 'package:ein_mal_eins/balken/beam_select_screen.dart';
import 'package:ein_mal_eins/bewegung/fake_body_source.dart';
import 'package:ein_mal_eins/bewegung/voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeEar implements VoiceEar {
  FakeEar({this.problem});
  final VoiceProblem? problem;
  final _texts = StreamController<String>.broadcast();
  bool listening = false;

  void say(String text) => _texts.add(text);
  void fail() => _texts.addError('Siri and Dictation are disabled');

  @override
  Stream<String> get texts => _texts.stream;
  @override
  bool works = false;
  @override
  bool exists = true;
  @override
  Future<VoiceProblem?> start(List<String> hints) async {
    listening = works = problem == null;
    return problem;
  }

  @override
  Future<void> stop() async => listening = false;
  @override
  Future<void> mute(bool on) async {}
}

void main() {
  MotionWish<BeamTier>? parse(String text) =>
      MotionWish.parse(text, BeamTier.values);

  test('Befehle werden verstanden', () {
    expect(parse('Nochmal')?.word, MotionWord.again);
    expect(parse('noch mal bitte')?.word, MotionWord.again);
    expect(parse('Noch einmal!')?.word, MotionWord.again);
    expect(parse('Weiter')?.word, MotionWord.next);
    expect(parse('Fertig')?.word, MotionWord.done);
    expect(parse('Ja')?.word, MotionWord.yes);
    expect(parse('noch nicht')?.word, MotionWord.no);
    expect(parse('Profi')?.tier, BeamTier.pro);
    expect(parse('Stufe Geübte')?.tier, BeamTier.skilled);
    expect(parse('zwanzig')?.round, 20);
    expect(parse('dreissig')?.round, 30);
    final both = parse('Profi 30');
    expect((both?.tier, both?.round), (BeamTier.pro, 30));
  });

  test('Gespräche und Widersprüche lösen nichts aus', () {
    for (final text in [
      '',
      'hallo',
      'jagen',
      'nicht weiter',
      'weiter oder fertig',
      'Anfänger oder Profi',
      'wir gehen dann gleich weiter zum Essen',
    ]) {
      expect(parse(text), isNull, reason: text);
    }
  });

  test('Profi hat Runden mit 10, 20 und 30 Balken', () {
    final p = BeamProgress.inMemory();
    expect(p.maxStars, 27);
    expect(p.after(20), (BeamTier.skilled, 5));
    p.tier = BeamTier.pro;
    expect(p.after(20), (BeamTier.pro, 30));
    expect(p.after(30), isNull);
    // Sterne einer Runde, die es dort nicht mehr gibt, zählen nicht mit.
    p.finishRound(5, 5);
    expect(p.totalStars, 0);
    p.finishRound(30, 30);
    expect(p.totalStars, 3);
    expect(BeamGame(BeamTier.pro, 30).beams, hasLength(30));
  });

  group('Spiel', () {
    late FakeEar ear;
    late FakeBodySource source;
    late BeamProgress progress;
    var time = 100.0;

    void useEar(FakeEar e) {
      final before = VoiceEar.instance;
      VoiceEar.instance = ear = e;
      addTearDown(() => VoiceEar.instance = before);
    }

    Future<void> open(WidgetTester tester, [Size? size]) async {
      tester.view.physicalSize = size ?? const Size(1640, 2360);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      source = FakeBodySource();
      progress = BeamProgress.inMemory();
      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(),
        home: BeamSelectScreen(
          progress: progress,
          sound: SoundService.disabled(),
          source: () => source,
        ),
      ));
      await tester.pump();
    }

    Future<void> say(WidgetTester tester, String text) async {
      ear.say(text);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    /// Hüpft, bis die Runde zu Ende ist.
    Future<void> finishRound(WidgetTester tester) async {
      for (var i = 0; i < 90 * 30; i++) {
        time += 1 / 30;
        final lift = i < 135 ? 0.0 : 0.3 * pow(sin(i * pi / 15), 2);
        source.add(fakeBody(time,
            scale: 0.08,
            lift: lift.toDouble(),
            aspect: tester.view.physicalSize.aspectRatio > 1 ? 4 / 3 : 3 / 4));
        await tester.pump(const Duration(microseconds: 33334));
        if (find.text('Geschafft!').evaluate().isNotEmpty) break;
      }
      expect(find.text('Geschafft!'), findsOneWidget);
      await tester.pump();
    }

    testWidgets('alles per Sprache, ohne einen Tipp', (tester) async {
      useEar(FakeEar());
      await open(tester);
      expect(ear.listening, isTrue);

      await say(tester, 'Geübt');
      expect(progress.tier, BeamTier.skilled);
      await say(tester, 'dreißig');
      expect(find.byType(BeamGameScreen), findsNothing);
      await say(tester, 'Anfänger fünf');
      expect(progress.tier, BeamTier.beginner);
      expect(find.byType(BeamGameScreen), findsOneWidget);
      // Während des Spiels ist das Mikrofon aus.
      expect(ear.listening, isFalse);

      await finishRound(tester);
      expect(ear.listening, isTrue);
      expect(find.text('Weiter mit 10'), findsOneWidget);
      await say(tester, 'nochmal');
      expect(find.text('Geschafft!'), findsNothing);
      expect(ear.listening, isFalse);
      expect(source.running, isTrue);

      await finishRound(tester);
      await say(tester, 'weiter');
      await finishRound(tester);
      expect(progress.starsFor(BeamTier.beginner, 10), greaterThan(0));

      // Drei gute Runden: Das Spiel bietet die nächste Stufe an.
      if (progress.nextTier != null) await say(tester, 'nein');
      expect(progress.nextTier, isNull);
      await say(tester, 'Profi');
      expect(progress.tier, BeamTier.pro);
      expect(find.text('Geschafft!'), findsNothing);
      await finishRound(tester);
      expect(progress.starsFor(BeamTier.pro, 10), greaterThan(0));

      await say(tester, 'fertig');
      expect(find.byType(BeamGameScreen), findsNothing);
      expect(ear.listening, isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(ear.listening, isFalse);
    });

    testWidgets('Mikrofon aus und wieder an, nach drei Minuten von allein aus',
        (tester) async {
      useEar(FakeEar());
      await open(tester);
      await tester.tap(find.byTooltip('Mikrofon ausschalten'));
      await tester.pump();
      expect(ear.listening, isFalse);
      await tester.tap(find.byTooltip('Mikrofon einschalten'));
      await tester.pump();
      expect(ear.listening, isTrue);
      await tester.pump(const Duration(minutes: 3, seconds: 1));
      expect(ear.listening, isFalse);
    });

    testWidgets('ausgeschaltete Diktierfunktion wird gemeldet', (tester) async {
      useEar(FakeEar());
      await open(tester);
      ear.fail();
      await tester.pump();
      await tester.pump();
      expect(find.text(VoiceProblem.missing.text), findsOneWidget);
      expect(ear.listening, isFalse);

      // Zurück aus den Einstellungen.
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();
      await tester.pump();
      expect(ear.listening, isTrue);
      expect(find.text(VoiceProblem.missing.text), findsNothing);
    });

    testWidgets('passt überall, auch mit Fehlertext', (tester) async {
      for (final size in const [
        Size(2360, 1640),
        Size(1640, 2360),
        Size(804, 1748),
        Size(1748, 804),
      ]) {
        useEar(FakeEar());
        await open(tester, size);
        await say(tester, 'fünf');
        await finishRound(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: '$size');
        useEar(FakeEar(problem: VoiceProblem.missing));
        await open(tester, size);
        expect(find.text(VoiceProblem.missing.text), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });
  });
}
