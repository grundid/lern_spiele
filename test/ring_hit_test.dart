import 'dart:math';

import 'package:ein_mal_eins/game/canyon_game.dart';
import 'package:ein_mal_eins/logic/game_session.dart';
import 'package:ein_mal_eins/logic/math_task.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimale Session: stellt immer dieselbe Aufgabe und merkt sich Antworten.
class _FakeSession extends GameSession {
  _FakeSession(this.optionCount);

  @override
  final int optionCount;
  final answers = <bool>[];

  @override
  String get title => 'Test';
  @override
  double get progress => 0;
  @override
  bool get isFinished => false;
  @override
  int get correctCount => answers.where((a) => a).length;
  @override
  int get wrongCount => answers.where((a) => !a).length;
  @override
  MathTask? nextTask() => const MathTask(3, 7);
  @override
  void answer(MathTask task, {required bool correct}) => answers.add(correct);
  @override
  void onFinished() {}
}

/// Fliegt mit fester seitlicher Position [lateral] durch das nächste Tor und
/// liefert (angezeigte Antwort im anvisierten Ring, Wertung).
(int, bool) _flyThrough(int optionCount, double lateral, int seed) {
  final session = _FakeSession(optionCount);
  final game = CanyonGame(session, random: Random(seed));
  while (game.gate == null) {
    game.update(1 / 60);
  }
  game.shipLateral = lateral;
  final gate = game.gate!;
  final aimedOption = gate.options[game.aimedLane!];
  while (session.answers.isEmpty) {
    game.update(1 / 60);
    // Ohne Lenken bleibt das Schiff, wo es ist.
    expect(game.shipLateral, lateral);
  }
  return (aimedOption, session.answers.single);
}

void main() {
  for (final optionCount in [2, 3]) {
    test(
        'Mitte eines Rings wird immer nach diesem Ring gewertet '
        '($optionCount Ringe)', () {
      for (var seed = 0; seed < 30; seed++) {
        final probe = CanyonGame(_FakeSession(optionCount));
        probe.gate = Gate(
          task: const MathTask(3, 7),
          options: List.filled(optionCount, 0),
          z: 10,
        );
        for (final offset in probe.gate!.laneOffsets) {
          final (shown, correct) = _flyThrough(optionCount, offset, seed);
          expect(correct, shown == 21,
              reason: 'Ring bei $offset zeigte $shown (Seed $seed)');
        }
      }
    });
  }

  test('Der hervorgehobene Ring ist der, der gewertet wird', () {
    // Auch nahe der Grenze zwischen zwei Ringen stimmt die Wertung mit
    // dem angezeigten (anvisierten) Ring überein.
    for (var seed = 0; seed < 30; seed++) {
      for (final lateral in [-1.3, -0.5, -0.47, -0.2, 0.2, 0.48, 0.9, 1.3]) {
        final (shown, correct) = _flyThrough(3, lateral, seed);
        expect(correct, shown == 21);
      }
    }
  });

  test('Spielereignisse für Sounds: Zielwechsel und Wertung', () {
    final session = _FakeSession(3);
    final game = CanyonGame(session, random: Random(1));
    final events = <GameEvent>[];
    game.onEvent = events.add;
    while (game.gate == null) {
      game.update(1 / 60);
    }
    expect(events, [GameEvent.taskShown]);
    game.shipLateral = 0.95; // auf den rechten Ring wechseln
    game.update(1 / 60);
    expect(events, [GameEvent.taskShown, GameEvent.aimChanged]);
    while (session.answers.isEmpty) {
      game.update(1 / 60);
    }
    expect(events.last,
        session.answers.single ? GameEvent.correct : GameEvent.wrong);
    expect(events.where((e) => e == GameEvent.aimChanged), hasLength(1));
  });

  test('Boost fliegt schneller durch den gewählten Ring', () {
    for (var seed = 0; seed < 20; seed++) {
      for (final lateral in [-1.2, -0.5, 0.3, 0.7]) {
        final session = _FakeSession(3);
        final game = CanyonGame(session, random: Random(seed));
        final events = <GameEvent>[];
        game.onEvent = events.add;
        expect(game.canBoost, isFalse);
        while (game.gate == null) {
          game.update(1 / 60);
        }
        game.shipLateral = lateral;
        game.update(1 / 60);
        final chosen = game.gate!.options[game.aimedLane!];
        expect(game.canBoost, isTrue);
        events.clear();
        game.boost();
        expect(game.boosting, isTrue);
        expect(events, [GameEvent.boost]);
        // Lenken während des Boosts ändert die Wahl nicht.
        game.steer = lateral < 0 ? 1 : -1;
        var frames = 0;
        while (session.answers.isEmpty) {
          game.update(1 / 60);
          frames++;
        }
        // Ohne Boost dauert es ~6 s (≈ 370 Frames).
        expect(frames, lessThan(100));
        expect(session.answers.single, chosen == 21);
        expect(game.boosting, isFalse);
        expect(events.where((e) => e == GameEvent.aimChanged), isEmpty);
      }
    }
  });

  test('Vorlesetexte sagen „mal“ statt „×“', () {
    expect(const MathTask(3, 7).spokenQuestion, '3 mal 7?');
    expect(const MathTask(3, 7).spokenSolution, '3 mal 7 ist 21.');
  });

  test('Nach dem Tor ist die beantwortete Aufgabe bekannt', () {
    final session = _FakeSession(2);
    final game = CanyonGame(session, random: Random(2));
    while (session.answers.isEmpty) {
      game.update(1 / 60);
    }
    expect(game.lastTask, const MathTask(3, 7));
  });
}
