import 'dart:async';
import 'dart:math';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/bewegung/body.dart';
import 'package:ein_mal_eins/bewegung/fake_body_source.dart';
import 'package:ein_mal_eins/duell/duel_link.dart';
import 'package:ein_mal_eins/duell/duel_screens.dart';
import 'package:ein_mal_eins/puck/puck_game.dart';
import 'package:ein_mal_eins/puck/puck_game_screen.dart';
import 'package:ein_mal_eins/puck/puck_painter.dart';
import 'package:ein_mal_eins/puck/puck_progress.dart';
import 'package:ein_mal_eins/puck/puck_select_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Zwei verbundene Enden ohne Netz.
class FakeLink implements DuelLink {
  FakeLink(this.peer, {required this.host});

  static (FakeLink, FakeLink) pair() {
    final a = FakeLink(const DuelPlayer('Ben', '🐼'), host: true);
    final b = FakeLink(const DuelPlayer('Mia', '🦊'), host: false);
    a._other = b;
    b._other = a;
    return (a, b);
  }

  late final FakeLink _other;
  final _messages = StreamController<DuelMessage>();
  final sent = <DuelMessage>[];

  @override
  final DuelPlayer peer;
  @override
  final bool host;
  @override
  DuelMessage get setup => const {'punkte': 3};
  @override
  Stream<DuelMessage> get messages => _messages.stream;

  @override
  void send(DuelMessage message) {
    sent.add(message);
    if (!_other._messages.isClosed) _other._messages.add(message);
  }

  @override
  Future<void> close() async {
    if (!_messages.isClosed) unawaited(_messages.close());
    if (!_other._messages.isClosed) unawaited(_other._messages.close());
  }

  /// Als hätte das andere Gerät [message] geschickt.
  void messagesIn(DuelMessage message) => _messages.add(message);

  Iterable<DuelMessage> of(String type) => sent.where((m) => m['t'] == type);
}

class Player {
  Player(this.link, this.me);

  final FakeLink link;
  final DuelPlayer me;
  final source = FakeBodySource();
  final progress = PuckProgress.inMemory();
  final heard = <Sfx>[];
  late final sound = SoundService.disabled()..onPlay = heard.add;
  bool jumps = false;
  bool there = true;
  double side = 0;
  int arm = 0;

  /// Hüpft ständig kurz hintereinander, dann passt es immer.
  BodyFrame body(double t) => !there
      ? BodyFrame(time: t, aspect: 0.75)
      : fakeBody(t,
          scale: 0.12,
          side: side,
          arm: arm,
          lift: jumps ? 0.25 * pow(sin(t * pi / 0.6), 2).toDouble() : 0);

  Widget get screen => PuckGameScreen(
        link: link,
        me: me,
        progress: progress,
        sound: sound,
        source: source,
      );
}

void main() {
  late Player mia, ben;
  var time = 100.0;

  setUp(() {
    final (a, b) = FakeLink.pair();
    mia = Player(a, const DuelPlayer('Mia', '🦊'));
    ben = Player(b, const DuelPlayer('Ben', '🐼'));
  });

  Future<void> play(WidgetTester tester, double seconds) async {
    for (var i = 0; i < seconds * 30; i++) {
      time += 1 / 30;
      mia.source.add(mia.body(time));
      ben.source.add(ben.body(time));
      await tester.pump(const Duration(microseconds: 33334));
    }
  }

  /// Beide Geräte nebeneinander.
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(3280, 2360);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    Widget device(Player p) => Expanded(
          child: ClipRect(
            child:
                MaterialApp(debugShowCheckedModeBanner: false, home: p.screen),
          ),
        );
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [device(mia), device(ben)]),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('erst wenn beide stehen, geht es los', (tester) async {
    await open(tester);
    ben.there = false;
    await play(tester, 3);
    expect(find.text('Super! Jetzt warten wir auf Ben'), findsOneWidget);
    expect(find.text('Ich sehe dich nicht'), findsOneWidget);
    ben.there = true;
    await play(tester, 5.5);
    expect(find.text('Spring auf den Puck!'), findsOneWidget);
    expect(find.text('Mia ist dran'), findsOneWidget);
  });

  testWidgets('hin und her, bis einer gewinnt, dann noch einmal',
      (tester) async {
    await open(tester);
    await play(tester, 5);
    mia.jumps = ben.jumps = true;
    await play(tester, 20);
    expect(mia.link.of('shot').length, greaterThan(2));
    expect(ben.link.of('shot').length, greaterThan(2));
    expect(mia.link.of('miss'), isEmpty);
    expect(ben.link.of('miss'), isEmpty);
    expect(mia.link.of('shot').first['s'], isTrue);
    expect(mia.link.of('shot').last['s'], isFalse);

    expect(mia.heard, contains(Sfx.puckStart));
    expect({Sfx.puckLow, Sfx.puckMid, Sfx.puckHigh}.any(ben.heard.contains),
        isTrue);
    // Hüpfer ohne Puck federn nur.
    expect(ben.heard, contains(Sfx.hop));
    expect(mia.heard, isNot(contains(Sfx.cheer)));

    // Ben bleibt stehen. Danach liegt der Puck bei ihm.
    ben.jumps = false;
    await play(tester, 7);
    expect(ben.link.of('miss'), hasLength(1));
    expect(ben.heard.last, Sfx.puckBack);
    expect(mia.heard.where((s) => s == Sfx.cheer), hasLength(1));
    expect(ben.heard, isNot(contains(Sfx.cheer)));
    // Er bringt ihn dreimal ins Spiel, trifft aber sonst nie.
    for (var i = 0; i < 2; i++) {
      ben.jumps = true;
      await play(tester, 1.3);
      ben.jumps = false;
      await play(tester, 10);
    }
    expect(find.text('Gewonnen!'), findsOneWidget);
    expect(mia.heard.where((s) => s == Sfx.cheer), hasLength(3));
    expect(find.text('Du hast 3 zu 0 gewonnen!'), findsOneWidget);
    expect(find.text('Mia hat 3 zu 0 gewonnen.'), findsOneWidget);
    expect(mia.progress.starsFor(PuckTier.beginner, 3), 3);
    expect(ben.progress.starsFor(PuckTier.beginner, 3), 1);
    expect(mia.source.running, isFalse);

    // Einer tippt auf „Nochmal“, beide spielen, und Ben fängt an.
    mia.jumps = false;
    await tester.tap(find.text('Nochmal').first);
    await play(tester, 6);
    expect(find.text('Gewonnen!'), findsNothing);
    expect(find.text('Ben ist dran'), findsOneWidget);
    expect(find.text('Spring auf den Puck!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('der Arm lenkt, das andere Kind muss zur Seite', (tester) async {
    await open(tester);
    await play(tester, 5);
    mia
      ..arm = 1
      ..jumps = true;
    await play(tester, 1.2);
    mia.jumps = false;
    expect(mia.link.of('shot').single['a'], 1);
    // Bei Ben kommt der Puck links an; in der Mitte springt er daneben.
    ben.jumps = true;
    await play(tester, 5.5);
    expect(ben.link.of('miss'), hasLength(1));
    ben.side = -1.2;
    await play(tester, 2.5);
    expect(ben.link.of('shot'), hasLength(1));
  });

  testWidgets('zweimal zu früh gesprungen: Das Publikum buht', (tester) async {
    await open(tester);
    await play(tester, 5);
    for (final expected in [Sfx.aim, Sfx.boo]) {
      ben.heard.clear();
      mia.link.send({
        't': 'shot',
        'm': 1,
        ...const PuckShot(from: 0).toJson(),
      });
      // Der Puck braucht 3,2 Sekunden, ein Sprung davor ist zu früh.
      await play(tester, 2);
      ben.jumps = true;
      await play(tester, 0.6);
      ben.jumps = false;
      await play(tester, 1);
      expect(ben.heard, contains(expected));
      expect(ben.link.of('miss'), isEmpty);
    }
    expect(ben.heard, isNot(contains(Sfx.aim)));
  });

  testWidgets('ist ein Kind weg, wartet der Puck', (tester) async {
    await open(tester);
    await play(tester, 5);
    mia.jumps = true;
    await play(tester, 1);
    ben.there = false;
    await play(tester, 15);
    expect(ben.link.of('miss'), isEmpty);
    expect(find.text('Ben ist kurz weg'), findsOneWidget);
  });

  testWidgets('bricht die Verbindung ab, erfährt es das andere Kind',
      (tester) async {
    await open(tester);
    await play(tester, 5);
    await mia.link.close();
    await tester.pump();
    await tester.pump();
    expect(find.text('Die Verbindung zu Ben ist weg.'), findsOneWidget);
    expect(find.text('Die Verbindung zu Mia ist weg.'), findsOneWidget);
    expect(mia.source.running, isFalse);
  });

  testWidgets('alle Seiten passen auf iPad und iPhone', (tester) async {
    addTearDown(tester.view.reset);
    final host = (await tester.runAsync(() => DuelHost.open('puck', mia.me,
        addresses: ['192.168.178.23', '172.20.10.1'])))!;
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1640, 2360), 2.0),
      (const Size(1206, 2622), 3.0),
      (const Size(2622, 1206), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      Future<void> show(Widget page) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(MaterialApp(home: page));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: '$size $page');
      }

      await show(PuckSelectScreen(
        progress: mia.progress,
        sound: SoundService.disabled(),
        me: mia.me,
      ));
      expect(find.text('Mitspielen'), findsOneWidget);
      await show(DuelHostScreen(
        title: 'Puck-Duell',
        game: 'puck',
        me: mia.me,
        setup: const {},
        background: puckBackground,
        openGame: (_) => const SizedBox(),
        openHost: (_, __, {setup = const {}}) async => host,
      ));
      expect(find.bySemanticsLabel('QR-Code zum Mitspielen'), findsOneWidget);

      final (a, _) = FakeLink.pair();
      final p = Player(a, mia.me);
      await show(p.screen);
      a.messagesIn({'t': 'ready', 'm': 1, 'v': true});
      for (var i = 0; i < 6 * 30; i++) {
        time += 1 / 30;
        p.source.add(fakeBody(time,
            scale: 0.08, aspect: size.aspectRatio > 1 ? 4 / 3 : 3 / 4));
        await tester.pump(const Duration(microseconds: 33334));
      }
      expect(find.text('Spring auf den Puck!'), findsOneWidget,
          reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(host.close);
  });

  testWidgets('scannen, verbinden, spielen', (tester) async {
    late ValueChanged<String> scan;
    final answer = Completer<DuelLink?>();
    await tester.pumpWidget(MaterialApp(
      home: DuelJoinScreen(
        title: 'Puck-Duell',
        game: 'puck',
        me: ben.me,
        background: puckBackground,
        camera: (onCode) {
          scan = onCode;
          return const SizedBox();
        },
        join: (_, __, {cancelled}) => answer.future,
        openGame: (link) => Text('Spiel gegen ${link.peer.name}'),
      ),
    ));
    scan('https://example.com');
    await tester.pump();
    expect(find.text('Das ist kein Code für „Puck-Duell“.'), findsOneWidget);
    scan('LERNDUELL1:puck:80:${'a' * 32}:192.168.1.5');
    await tester.pump();
    expect(find.text('Ich verbinde euch …'), findsOneWidget);
    answer.complete(ben.link);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Spiel gegen Mia'), findsOneWidget);
  });
}
