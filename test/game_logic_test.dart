import 'dart:math';

import 'package:ein_mal_eins/logic/game_session.dart';
import 'package:ein_mal_eins/logic/levels.dart';
import 'package:ein_mal_eins/logic/math_task.dart';
import 'package:ein_mal_eins/logic/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Antwortmöglichkeiten enthalten die richtige Lösung, keine Duplikate',
      () {
    final rng = Random(1);
    for (var a = 1; a <= 10; a++) {
      for (var b = 1; b <= 10; b++) {
        for (final count in [2, 3]) {
          final options = buildAnswerOptions(MathTask(a, b), count, rng);
          expect(options.length, count);
          expect(options, contains(a * b));
          expect(options.toSet().length, count);
          expect(options.every((o) => o > 0), isTrue);
        }
      }
    }
  });

  test('Level ist nach 3 richtigen Antworten pro Aufgabe geschafft', () {
    final store = ProgressStore.inMemory();
    final session = LevelSession(levels[4], store, random: Random(2));
    final seen = <MathTask>{};
    var asked = 0;
    for (var task = session.nextTask();
        task != null;
        task = session.nextTask()) {
      seen.add(task);
      session.answer(task, correct: true);
      asked++;
    }
    expect(asked, 10 * requiredCorrectPerTask);
    // Beide Richtungen kommen vor, z. B. 5×3 und 3×5.
    expect(seen, containsAll(const [MathTask(5, 3), MathTask(3, 5)]));
    expect(session.stars, 3);
  });

  test('Falsche Antworten werden gemerkt und im Training abgebaut', () {
    final store = ProgressStore.inMemory();
    final session = LevelSession(levels[6], store, random: Random(3));
    final task = session.nextTask()!;
    session.answer(task, correct: false);
    expect(store.mistakes[task.pairKey], requiredCorrectPerTask);

    final training = TrainingSession(store, random: Random(4));
    var rounds = 0;
    for (var t = training.nextTask(); t != null; t = training.nextTask()) {
      training.answer(t, correct: true);
      rounds++;
    }
    expect(rounds, requiredCorrectPerTask);
    expect(store.mistakeCount, 0);
  });

  test('Nächstes Level wird erst nach Abschluss freigeschaltet', () {
    final store = ProgressStore.inMemory();
    expect(store.isUnlocked(1), isTrue);
    expect(store.isUnlocked(2), isFalse);
    store.completeLevel(1, 2);
    expect(store.isUnlocked(2), isTrue);
  });
}
