import 'package:ein_mal_eins/bewegung/fake_body_source.dart';
import 'package:ein_mal_eins/bewegung/jump.dart';
import 'package:ein_mal_eins/puck/puck_game.dart';
import 'package:flutter_test/flutter_test.dart';

Landing hop(double at, {double height = 0.25, int aim = 0}) =>
    Landing(at, height: height, aim: aim);

void main() {
  group('Sprung', () {
    List<Landing> landings(double Function(double t) lift,
        {double Function(double t)? side, int arm = 0, double hands = 0}) {
      final tracker = JumpTracker();
      return [
        for (var t = 0.0; t < 3; t += 1 / 30)
          if (tracker.feed(fakeBody(t,
                  lift: lift(t),
                  side: side?.call(t) ?? 0,
                  arm: arm,
                  hands: hands))
              case final l?)
            l,
      ];
    }

    double arc(double t, double height) {
      final x = (t - 1.25) / 0.25;
      return x.abs() >= 1 ? 0 : height * (1 - x * x);
    }

    test('Landung, Höhe und Arm werden erkannt', () {
      for (final arm in [-1, 0, 1]) {
        final [l] = landings((t) => arc(t, 0.3), arm: arm);
        expect(l.time, closeTo(1.5, 0.1));
        expect(l.height, closeTo(0.3, 0.05));
        expect(l.aim, arm);
      }
    });

    test('beide Arme zur Seite zeigen in keine Richtung', () {
      expect(landings((t) => arc(t, 0.3), hands: 0.5).single.aim, 0);
    });

    test('Gehen und kleine Hüpfer sind kein Sprung', () {
      expect(landings((_) => 0, side: (t) => t - 1.5), isEmpty);
      expect(landings((t) => arc(t, 0.05)), isEmpty);
    });
  });

  group('Regeln', () {
    late PuckGame game;
    setUp(() {
      game = PuckGame(tier: PuckTier.skilled, goal: 3, serves: false);
    });

    PuckShot? land(Landing l, {double at = 0}) =>
        game.land(l, l.time, left: at - 0.3, right: at + 0.3);

    test('rechtzeitig auf dem Puck: Er prallt ab', () {
      game.receive(const PuckShot(from: 0, power: 0.5), 10);
      final shot = land(hop(game.arrival + 0.1, aim: 1))!;
      expect(game.phase, PuckPhase.away);
      expect(shot.aim, 1);
      expect(shot.soft, isFalse);
      expect(game.update(100), isNull);
      expect(game.misses, 0);
    });

    test('je höher der Sprung, desto schneller', () {
      double travel(double height) {
        final from = PuckGame(tier: PuckTier.pro, goal: 3, serves: false)
          ..receive(const PuckShot(from: 0), 0);
        final shot = from.land(hop(from.arrival, height: height), from.arrival,
            left: -1, right: 1)!;
        game.receive(PuckShot.fromOther(shot.toJson())!, 0);
        return game.arrival;
      }

      expect(travel(0.1), greaterThan(travel(0.25)));
      expect(travel(0.25), greaterThan(travel(0.4)));
      expect(travel(0.4), closeTo(PuckTier.skilled.fast, 1e-9));
    });

    test('nicht gesprungen: an die Bande, dann liegt der Puck bereit', () {
      game.receive(const PuckShot(from: 0.4), 0);
      expect(game.update(game.arrival), isNull);
      final missed = game.arrival + 1;
      expect(game.update(missed), PuckResult.missed);
      expect(game.misses, 1);
      expect(game.phase, PuckPhase.resting);
      expect(game.targetX, 0.4);
      // Er rollt erst noch zurück.
      expect(land(hop(missed + 0.2), at: 0.4), isNull);
      expect(land(hop(missed + 1)), isNull);
      expect(land(hop(missed + 1), at: 0.4)!.soft, isTrue);
    });

    test('daneben oder zu spät gibt den passenden Tipp', () {
      game.receive(const PuckShot(from: 0.8), 0);
      expect(land(hop(game.arrival)), isNull);
      expect(game.update(game.arrival + 1), PuckResult.wrongPlace);
      game.receive(const PuckShot(from: 0), 10);
      expect(land(hop(game.arrival + 0.4)), isNull);
      expect(game.update(game.arrival + 1), PuckResult.tooLate);
    });

    test('zu früh: Der Puck bleibt liegen und startet danach langsam', () {
      game.receive(const PuckShot(from: 0, power: 1), 0);
      final arrival = game.arrival;
      expect(land(hop(arrival - 0.6)), isNull);
      expect(game.update(arrival - 0.1), isNull);
      expect(game.update(arrival + 0.01), PuckResult.stopped);
      expect(game.misses, 0);
      final shot = land(hop(arrival + 1, height: 0.4, aim: -1))!;
      expect(shot.soft, isTrue);
      expect(shot.aim, -1);
      game.receive(PuckShot.fromOther(shot.toJson())!, 0);
      expect(game.arrival, greaterThan(PuckTier.skilled.slow));
    });

    test('nach einem zu frühen Sprung rettet ein zweiter das Tempo', () {
      game.receive(const PuckShot(from: 0), 0);
      land(hop(game.arrival - 0.7));
      expect(land(hop(game.arrival))!.soft, isFalse);
    });

    test('der andere sieht den Schuss spiegelverkehrt', () {
      const shot = PuckShot(from: 0.2, aim: 1);
      final other = PuckShot.fromOther(shot.toJson())!;
      for (final s in [0.0, 0.5, 1.0]) {
        expect(other.x(s), closeTo(-shot.x(s), 1e-9));
      }
    });

    test('an den Seiten prallt der Puck ab', () {
      for (final from in [-1.0, -0.5, 0.0, 0.7, 1.0]) {
        for (final aim in [-1, 0, 1]) {
          for (var s = 0.0; s <= 1; s += 0.1) {
            expect(PuckShot(from: from, aim: aim).x(s).abs(),
                lessThanOrEqualTo(1 + 1e-9));
          }
        }
      }
    });

    test('jeder Seitenaufprall ist genau auf einem Gerät zu hören', () {
      for (final from in [-0.9, -0.3, 0.0, 0.5, 0.8]) {
        for (final aim in [-1, 0, 1]) {
          final l = hop(0, aim: aim);
          final mine = PuckGame(tier: PuckTier.skilled, goal: 3, serves: false)
            ..receive(PuckShot(from: from), 0);
          final at = mine.arrival;
          final shot = mine.land(l, at, left: -2, right: 2)!;
          final other = PuckGame(tier: PuckTier.pro, goal: 3, serves: false)
            ..receive(PuckShot.fromOther(shot.toJson())!, 0);
          var here = 0, there = 0;
          for (var t = 0.0; t < 6; t += 1 / 60) {
            if (mine.hitsWall(at + t)) here++;
            if (t < other.arrival && other.hitsWall(t)) there++;
          }
          expect(here + there, shot.wallAt == null ? 0 : 1,
              reason: 'von $from nach $aim');
          if (shot.wallAt case final s?) {
            expect(shot.x(s).abs(), closeTo(1, 1e-9));
          }
        }
      }
    });

    test('zählt, wie oft das Kind nacheinander zu früh springt', () {
      void early() {
        game.receive(const PuckShot(from: 0), 0);
        land(hop(game.arrival - 0.6));
        expect(game.update(game.arrival + 0.01), PuckResult.stopped);
      }

      early();
      expect(game.stops, 1);
      // Den liegenden Puck ins Spiel bringen ändert daran nichts.
      expect(land(hop(game.arrival + 5))!.soft, isTrue);
      early();
      expect(game.stops, 2);
      // Ein guter Schuss schon.
      game.receive(const PuckShot(from: 0), 0);
      expect(land(hop(game.arrival))!.soft, isFalse);
      expect(game.stops, 0);
      early();
      game.receive(const PuckShot(from: 0), 0);
      game.update(game.arrival + 1);
      expect(game.stops, 0);
    });

    test('unsinnige Nachrichten werden abgelehnt', () {
      expect(PuckShot.fromOther({}), isNull);
      expect(PuckShot.fromOther({'x': 'a', 'a': 0, 'p': 0}), isNull);
      expect(PuckShot.fromOther({'x': 99, 'a': 7, 'p': 5})!.x(0), -1);
    });

    test('wer das Ziel zuerst erreicht, gewinnt', () {
      for (var i = 0; i < 3; i++) {
        expect(game.over, isFalse);
        game.receive(const PuckShot(from: 0), i * 10);
        game.update(game.arrival + 1);
      }
      expect(game.over, isTrue);
      expect(game.won, isFalse);
    });

    test('der Puck kommt von vorn und geht wieder nach vorn weg', () {
      (double, double)? spot(double t) => game.spot(t, near: 0.4, back: 1.25);
      expect(spot(0), isNull);
      game.receive(const PuckShot(from: 0), 0);
      expect(spot(0)!.$2, closeTo(0.4, 1e-9));
      expect(spot(game.arrival)!.$2, closeTo(1, 1e-9));
      expect(spot(game.arrival + 0.5)!.$2, greaterThan(1.2));
      final at = game.arrival;
      land(hop(at));
      expect(spot(at)!.$2, 1);
      expect(spot(at + 0.3)!.$2, lessThan(1));
      expect(spot(at + 2), isNull);
    });
  });
}
