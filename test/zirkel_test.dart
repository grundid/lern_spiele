import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/bewegung/voice.dart';
import 'package:ein_mal_eins/zirkel/circuit_edit_screen.dart';
import 'package:ein_mal_eins/zirkel/circuit_home_screen.dart';
import 'package:ein_mal_eins/zirkel/circuit_log_screen.dart';
import 'package:ein_mal_eins/zirkel/circuit_plan.dart';
import 'package:ein_mal_eins/zirkel/circuit_run_screen.dart';
import 'package:ein_mal_eins/zirkel/circuit_session.dart';
import 'package:ein_mal_eins/zirkel/circuit_share_screens.dart';
import 'package:ein_mal_eins/zirkel/circuit_store.dart';
import 'package:ein_mal_eins/zirkel/circuit_words.dart';
import 'package:ein_mal_eins/zirkel/exercises.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sprache_test.dart' show FakeEar;

const _plan = CircuitPlan(
  id: 'test',
  name: 'Übung für Jörg',
  rounds: 2,
  rest: 10,
  steps: [
    CircuitStep(Exercise.squat, 10),
    CircuitStep(Exercise.knees, 20),
  ],
);

CircuitEntry _entry(DateTime start, List<CircuitStep> sets) => CircuitEntry(
    start: start, plan: 'Test', seconds: 300, sets: sets, complete: true);

void main() {
  group('Pläne', () {
    test('Vorschläge und fertige Pläne sind einstellbar', () {
      for (final e in Exercise.values) {
        expect(e.allows(e.start), isTrue, reason: e.name);
      }
      for (final p in circuitTemplates) {
        expect(CircuitPlan.fromJson(p.toJson())?.sameAs(p), isTrue,
            reason: p.name);
      }
    });

    test('QR-Code hin und zurück, auch mit dem längsten Plan', () {
      expect(CircuitPlan.parse(_plan.code)?.sameAs(_plan), isTrue);
      final long = CircuitPlan(
        id: CircuitPlan.newId(),
        name: 'Ü' * CircuitPlan.maxNameLength,
        rounds: 5,
        rest: 60,
        steps: List.filled(
            CircuitPlan.maxSteps, const CircuitStep(Exercise.flamingo, 120)),
      );
      expect(CircuitPlan.parse(long.code)?.sameAs(long), isTrue);
      expect(long.code.length, lessThan(800));
    });

    test('Fremde und kaputte Codes werden abgelehnt', () {
      String code({Object? r = 1, Object? p = 10, Object? s, String n = 'A'}) =>
          CircuitPlanCode({
            'id': 'x',
            'n': n,
            'r': r,
            'p': p,
            's': s ??
                [
                  ['squat', 10]
                ],
          }).code;
      expect(CircuitPlan.parse(code()), isNotNull);
      for (final bad in [
        'hallo',
        'LERNTRAINING1:%%%',
        'LERNTRAINING1:aGFsbG8=',
        code(r: 99),
        code(r: '1'),
        code(p: 0),
        code(s: <Object>[]),
        code(n: '   '),
        code(s: [
          ['squat', 100000]
        ]),
        code(s: [
          ['fliegen', 10]
        ]),
        code(s: List.filled(21, ['squat', 10])),
      ]) {
        expect(CircuitPlan.parse(bad), isNull, reason: bad);
      }
    });

    test('aus dem alten Unterarmstütz wird die Windmühle', () {
      final plan = CircuitPlan.parse(const CircuitPlanCode({
        'id': 'alt',
        'n': 'Alt',
        'r': 1,
        'p': 10,
        's': [
          ['plank', 45],
          ['squat', 8],
        ],
      }).code);
      expect(plan?.steps, const [
        CircuitStep(Exercise.windmill, 10),
        CircuitStep(Exercise.squat, 8),
      ]);
      // Im Protokoll fällt er weg, das Training bleibt.
      final entry = CircuitEntry.fromJson(const {
        't': '2026-12-28T10:00:00',
        'n': 'Alt',
        'd': 60,
        'c': true,
        's': [
          ['plank', 45],
          ['squat', 8],
        ],
      });
      expect(entry.sets, const [CircuitStep(Exercise.squat, 8)]);
    });

    test('Leichter macht weniger, am Ende geht es nicht weiter', () {
      expect(Exercise.squat.lighter(10), 6);
      expect(Exercise.squat.lighter(4), 3);
      expect(Exercise.squat.lighter(3), isNull);
      expect(Exercise.knees.lighter(20), 10);
    });
  });

  group('Protokoll', () {
    test('Sterne fürs Mitmachen, Rekorde, Speichern je Profil', () async {
      SharedPreferences.setMockInitialValues({});
      final store = await CircuitStore.load(prefix: 'p1_');
      store.put(_plan);
      for (var i = 0; i < 5; i++) {
        store.record(_entry(DateTime(2026, 12, i + 1), [
          CircuitStep(Exercise.squat, 10 + i),
          const CircuitStep(Exercise.squat, 5),
          if (i == 0) const CircuitStep(Exercise.knees, 7),
        ]));
      }
      final again = await CircuitStore.load(prefix: 'p1_');
      expect(again.plans.single.sameAs(_plan), isTrue);
      expect(again.starsFor(Exercise.squat), 2);
      expect(again.starsFor(Exercise.knees), 1);
      expect(again.totalStars, 3);
      expect(again.maxStars, 30);
      expect(again.best(Exercise.squat), 14);
      expect(again.best(Exercise.knees), 7);
      expect(again.log.first.start, DateTime(2026, 12, 5));
      expect(again.log.first.totals, {Exercise.squat: 19});
      expect((await CircuitStore.load(prefix: 'p2_')).log, isEmpty);
    });

    testWidgets('Wochenkalender blättert zurück', (tester) async {
      final store = CircuitStore.inMemory()
        ..record(_entry(DateTime(2026, 12, 21, 8),
            const [CircuitStep(Exercise.squat, 10)]));
      await tester.pumpWidget(MaterialApp(
        home: CircuitLogScreen(store: store, now: DateTime(2026, 12, 28, 9)),
      ));
      expect(find.text('Diese Woche'), findsOneWidget);
      expect(find.text('Kein Training'), findsOneWidget);
      await tester.tap(find.byTooltip('Woche davor'));
      await tester.pump();
      expect(find.text('Letzte Woche'), findsOneWidget);
      expect(find.text('1 Training · 5 Minuten'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });
  });

  test('Befehle werden verstanden, Gespräche nicht', () {
    for (final (text, word) in [
      ('Weiter', CircuitWord.next),
      ('weiter bitte', CircuitWord.next),
      ('Fertig!', CircuitWord.done),
      ('Stopp', CircuitWord.pause),
      ('noch mal', CircuitWord.again),
      ('bitte leichter', CircuitWord.easier),
      ('Wie geht das?', CircuitWord.explain),
      ('Beenden', CircuitWord.quit),
      ('nicht weiter', null),
      ('weiter oder Pause', null),
      ('gehen wir dann gleich weiter nach Hause', null),
      ('', null),
    ]) {
      expect(CircuitWord.parse(text), word, reason: text);
    }
  });

  group('Ablauf', () {
    late CircuitSession s;
    late List<String> said;
    late int beeps;

    void start([CircuitPlan plan = _plan]) {
      said = [];
      beeps = 0;
      s = CircuitSession(plan,
          say: said.add, beep: () => beeps++, canListen: () => true)
        ..begin();
    }

    test('führt durch alle Runden und protokolliert', () {
      start();
      expect(said.single, contains('Zuerst: 10 Kniebeugen'));
      expect(said.single, contains(Exercise.squat.hint));
      s.tick(10.05);
      expect(beeps, 3);
      expect((s.phase, said.last), (CircuitPhase.work, 'Los!'));
      // Wiederholungen enden nur durch „Weiter“.
      s.tick(60);
      expect(s.phase, CircuitPhase.work);
      expect(said.last, 'Sag weiter, wenn du fertig bist.');
      s.next();
      expect(s.phase, CircuitPhase.rest);
      expect(said.last, contains('Als Nächstes: 20 Sekunden Kniehebelauf'));
      s.tick(10.05);
      s.tick(10.1);
      expect(said.last, 'Halbzeit!');
      s.tick(5);
      expect(said.last, 'Noch 5 Sekunden!');
      s.tick(5);
      expect(s.phase, CircuitPhase.rest);
      expect(s.round, 2);
      expect(said.last, contains('Runde 1 ist geschafft'));
      // Erklärt wird jede Übung nur beim ersten Mal.
      expect(said.last, isNot(contains(Exercise.squat.hint)));
      s
        ..next()
        ..next()
        ..next()
        ..tick(21);
      expect(s.phase, CircuitPhase.done);
      expect(s.results, [..._plan.steps, ..._plan.steps]);
    });

    test('Pause endet erst nach der Ansage', () {
      start();
      s.talking = true;
      s.tick(60);
      expect(s.phase, CircuitPhase.ready);
      s.talking = false;
      s.tick(3.1);
      expect(s.phase, CircuitPhase.work);
    });

    test('Unterbrechen, leichter, nochmal, überspringen', () {
      start();
      s
        ..next()
        ..pause();
      final before = s.elapsed;
      s.tick(100);
      expect(s.elapsed, before);
      s.next();
      expect((s.paused, s.phase), (false, CircuitPhase.work));
      s.easier();
      expect(s.amount, 6);
      s.next();
      expect(s.results.last, const CircuitStep(Exercise.squat, 6));
      s.again();
      expect((s.phase, s.exercise), (CircuitPhase.ready, Exercise.squat));
      s
        ..next()
        ..next();
      expect(s.results.length, 2);
      // In der Pause: die angekündigte Übung auslassen.
      s.skip();
      expect(s.round, 2);
      expect(s.results.length, 2);
      // Leichter gilt auch in der nächsten Runde.
      expect(s.amount, 6);
    });

    test('früher aufgehört zählt die geschafften Sekunden', () {
      start();
      s
        ..skip()
        ..next()
        ..tick(12.5)
        ..next();
      expect(s.results.single, const CircuitStep(Exercise.knees, 12));
      s
        ..skip()
        ..next()
        ..tick(2)
        ..next();
      expect(s.phase, CircuitPhase.done);
      expect(s.results.length, 1);
    });

    test('Seitenwechsel beim Flamingo mit Zeit zum Wechseln', () {
      start(const CircuitPlan(id: 'f', name: 'F', steps: [
        CircuitStep(Exercise.flamingo, 10),
      ]));
      s
        ..next()
        ..tick(9);
      expect((s.secondSide, s.secondsShown), (false, 1));
      s.tick(1.1);
      expect(said.last, contains('das andere Bein'));
      expect((s.secondSide, s.holding), (true, true));
      s.tick(5);
      expect((s.holding, s.phase), (false, CircuitPhase.work));
      s.tick(10);
      expect(s.phase, CircuitPhase.done);
      expect(s.results.single.amount, 10);
    });

    test('macht von allein Pause, wenn niemand reagiert', () {
      start();
      s
        ..next()
        ..tick(200);
      expect(s.paused, isTrue);
    });
  });

  group('Bildschirme', () {
    late CircuitStore store;
    late FakeEar ear;

    Future<void> open(WidgetTester tester, Widget screen,
        [Size size = const Size(2360, 1640), double ratio = 2]) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      final before = VoiceEar.instance;
      VoiceEar.instance = ear = FakeEar();
      addTearDown(() => VoiceEar.instance = before);
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: screen));
      await tester.pump();
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.tap(f);
      await settle(tester);
    }

    Future<void> say(WidgetTester tester, String text) async {
      ear.say(text);
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    setUp(() => store = CircuitStore.inMemory());

    testWidgets('Plan zusammenstellen, ordnen, speichern, ändern, löschen',
        (tester) async {
      await open(tester,
          CircuitHomeScreen(store: store, sound: SoundService.disabled()));
      await tap(tester, find.text('Neuer Plan'));
      await tester.enterText(find.byType(TextField), 'Morgens');
      await tap(tester, find.text('Kniebeugen'));
      await tap(tester, find.text('Hampelmänner'));
      await tap(tester, find.byTooltip('Kniebeugen: mehr'));
      await tap(tester, find.byTooltip('Runden: mehr'));
      await tap(tester, find.byTooltip('Pause: weniger'));
      final gesture = await tester.startGesture(
          tester.getCenter(find.byIcon(Icons.drag_handle_rounded).first));
      await tester.pump(const Duration(milliseconds: 100));
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, 25));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesture.up();
      await settle(tester);
      await tap(tester, find.text('Speichern'));

      final plan = store.plans.single;
      expect((plan.name, plan.rounds, plan.rest), ('Morgens', 2, 15));
      expect(plan.steps, const [
        CircuitStep(Exercise.jack, 15),
        CircuitStep(Exercise.squat, 11),
      ]);

      await tap(tester, find.text('Morgens'));
      await tap(tester, find.byTooltip('Plan ändern'));
      await tap(tester, find.byTooltip('Hampelmänner entfernen'));
      // Zurück ohne Speichern fragt nach.
      await tap(tester, find.byTooltip('Zurück'));
      expect(find.text('Ohne Speichern zurück?'), findsOneWidget);
      await tap(tester, find.text('Verwerfen'));
      expect(store.plans.single.steps.length, 2);

      await tap(tester, find.byTooltip('Plan löschen'));
      await tap(tester, find.text('Löschen'));
      expect(store.plans, isEmpty);
      expect(find.text('Neuer Plan'), findsOneWidget);
    });

    testWidgets('fertigen Plan als eigenen speichern', (tester) async {
      await open(tester,
          CircuitHomeScreen(store: store, sound: SoundService.disabled()));
      await tap(tester, find.text('Aufwärmen'));
      await tap(tester, find.text('Anpassen'));
      await tap(tester, find.text('Speichern'));
      expect(store.plans.single.name, 'Mein Aufwärmen');
      expect(store.plans.single.id, isNot('aufwaermen'));
      expect(store.plans.single.steps, circuitTemplates.first.steps);
    });

    testWidgets('Plan scannen: übernehmen und ersetzen', (tester) async {
      late ValueChanged<String> scan;
      Future<void> scanner() => open(
          tester,
          CircuitScanScreen(
            store: store,
            camera: (onCode) {
              scan = onCode;
              return const SizedBox();
            },
          ));
      await scanner();
      scan('https://example.com');
      await tester.pump();
      expect(find.text('Das ist kein Trainingsplan.'), findsOneWidget);
      scan(_plan.code);
      await tester.pump();
      expect(store.plans, isEmpty);
      await tester.tap(find.text('Übernehmen'));
      await tester.pump();
      expect(store.plans.single.sameAs(_plan), isTrue);

      await scanner();
      scan(CircuitPlan(id: 'test', name: 'Neu', steps: _plan.steps).code);
      await tester.pump();
      await tester.tap(find.text('Ersetzen'));
      await tester.pump();
      expect(store.plans.single.name, 'Neu');
    });

    testWidgets('ganzes Training nur per Sprache', (tester) async {
      store.put(_plan);
      await open(
          tester,
          CircuitPlanScreen(
              plan: _plan, store: store, sound: SoundService.disabled()));
      await tap(tester, find.text('Training starten'));
      await settle(tester);
      expect(ear.listening, isTrue);
      expect(find.text('Mach dich bereit!'), findsOneWidget);
      await say(tester, 'weiter');
      expect(find.text('Los!'), findsOneWidget);
      await say(tester, 'Pause');
      expect(find.text('Unterbrochen'), findsOneWidget);
      await say(tester, 'weiter');
      await say(tester, 'leichter');
      await say(tester, 'fertig');
      expect(find.text('Pause – als Nächstes:'), findsOneWidget);
      await say(tester, 'weiter');
      await tester.pump(const Duration(seconds: 21));
      await say(tester, 'überspringen');
      await say(tester, 'überspringen');
      expect(find.text('Geschafft!'), findsOneWidget);
      final entry = store.log.single;
      expect(entry.complete, isTrue);
      expect(entry.sets, const [
        CircuitStep(Exercise.squat, 6),
        CircuitStep(Exercise.knees, 20),
      ]);
      await say(tester, 'nochmal');
      expect(find.text('Mach dich bereit!'), findsOneWidget);
      // Beenden geht in zwei Schritten.
      await say(tester, 'weiter');
      await say(tester, 'weiter');
      await say(tester, 'beenden');
      expect(find.text('Unterbrochen'), findsOneWidget);
      await say(tester, 'beenden');
      expect(find.text('Training beendet'), findsOneWidget);
      expect(store.log.length, 2);
      expect(store.log.first.complete, isFalse);
      await say(tester, 'fertig');
      expect(find.byType(CircuitRunScreen), findsNothing);
      expect(ear.listening, isFalse);
    });

    testWidgets('Zurück unterbricht erst; nach langer Pause Mikrofon aus',
        (tester) async {
      await open(
          tester,
          CircuitRunScreen(
              plan: _plan, store: store, sound: SoundService.disabled()));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      await tap(tester, find.byTooltip('Unterbrechen'));
      expect(find.text('Unterbrochen'), findsOneWidget);
      await tester.pump(const Duration(minutes: 6));
      await tester.pump();
      expect(ear.listening, isFalse);
      await tap(tester, find.text('Weiter'));
      expect(find.text('Unterbrochen'), findsNothing);
      expect(ear.listening, isTrue);
      expect(store.log, isEmpty);
    });

    testWidgets('alles passt auf iPad und iPhone, quer und hochkant',
        (tester) async {
      store
        ..put(CircuitPlan(
          id: 'lang',
          name: 'Ein richtig langer Name hier oh',
          rounds: 5,
          rest: 60,
          steps: [
            for (var i = 0; i < 2; i++)
              for (final e in Exercise.values) CircuitStep(e, e.amounts.last),
          ],
        ))
        ..record(_entry(DateTime.now(), store.plans.single.steps));
      final plan = store.plans.single;
      final sound = SoundService.disabled();
      for (final (size, ratio) in const [
        (Size(2360, 1640), 2.0),
        (Size(1640, 2360), 2.0),
        (Size(1206, 2622), 3.0),
        (Size(2622, 1206), 3.0),
      ]) {
        for (final screen in [
          CircuitHomeScreen(store: store, sound: sound),
          CircuitPlanScreen(plan: plan, store: store, sound: sound),
          CircuitEditScreen(store: store, plan: plan),
          CircuitEditScreen(store: store),
          CircuitShareScreen(plan: plan),
          CircuitLogScreen(store: store),
          CircuitRunScreen(plan: plan, store: store, sound: sound),
        ]) {
          await open(tester, screen, size, ratio);
          await tester.pump(const Duration(seconds: 2));
          expect(tester.takeException(), isNull,
              reason: '${screen.runtimeType} $size');
        }
      }
    });
  });
}

/// Baut einen Code mit beliebigem Inhalt.
class CircuitPlanCode extends CircuitPlan {
  const CircuitPlanCode(this.json) : super(id: 'x', name: 'x', steps: const []);
  final Map<String, dynamic> json;
  @override
  Map<String, dynamic> toJson() => json;
}
