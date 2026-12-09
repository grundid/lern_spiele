import 'dart:math';

import '../logic/math_task.dart';
import 'blitz_levels.dart';

/// Ergebnis einer Antwort.
enum BlitzAnswer { ignored, correct, wrong, finished }

/// Spiellogik von Blitzrechnen (ohne Oberfläche).
///
/// Alle 100 Aufgaben kommen in zufälliger Reihenfolge. Eine falsch
/// beantwortete (oder zu langsame) Aufgabe kommt ein paar Aufgaben später
/// wieder. Das Level ist geschafft, wenn alle 100 einmal richtig waren.
class BlitzGame {
  BlitzGame({required this.level, Random? rng}) : _rng = rng ?? Random() {
    _queue = [
      for (final t in level.tasks)
        // Beim großen Einmaleins die Reihenfolge der Faktoren mischen
        // (7 × 14 oder 14 × 7). Beim kleinen sind beide schon dabei.
        level.big && _rng.nextBool() ? t.flipped : t,
    ]..shuffle(_rng);
    _next();
  }

  /// So viele andere Aufgaben kommen, bevor eine falsche wiederkommt.
  static const retryGap = 4;

  final BlitzLevel level;
  final Random _rng;
  late List<MathTask> _queue;

  late MathTask task;
  late List<int> options;
  int solved = 0;
  int errors = 0;
  bool finished = false;

  int get total => level.tasks.length;

  int get stars => errors == 0
      ? 3
      : errors <= 5
          ? 2
          : 1;

  void _next() {
    task = _queue.removeAt(0);
    options = blitzOptions(task, _rng);
  }

  /// Das Kind tippt auf [value].
  BlitzAnswer answer(int value) {
    if (finished) return BlitzAnswer.ignored;
    if (value != task.result) {
      _miss();
      return BlitzAnswer.wrong;
    }
    solved++;
    if (_queue.isEmpty) {
      finished = true;
      return BlitzAnswer.finished;
    }
    return BlitzAnswer.correct;
  }

  /// Die Zeit ist abgelaufen: zählt wie eine falsche Antwort.
  BlitzAnswer timeUp() {
    if (finished) return BlitzAnswer.ignored;
    _miss();
    return BlitzAnswer.wrong;
  }

  void _miss() {
    errors++;
    _queue.insert(min(retryGap, _queue.length), task);
  }

  /// Nach einer Antwort (außer [BlitzAnswer.finished]): nächste Aufgabe.
  void next() {
    if (!finished) _next();
  }
}

/// Vier Antworten (die richtige plus drei typische Verwechslungen) in
/// zufälliger Reihenfolge: Nachbarn aus derselben Reihe, vertauschte
/// Ziffern, um 10 daneben.
List<int> blitzOptions(MathTask task, Random rng) {
  final correct = task.result;
  final s = '$correct';
  final swapped = s.length == 2 && s[0] != s[1] && s[1] != '0'
      ? int.parse('${s[1]}${s[0]}')
      : null;
  final near = <int>[
    task.a * (task.b + 1),
    task.a * (task.b - 1),
    (task.a + 1) * task.b,
    (task.a - 1) * task.b,
    if (swapped != null) swapped,
    correct + 10,
    correct - 10,
  ]..shuffle(rng);
  final fallback = [correct + 1, correct - 1, correct + 2, correct + 3];
  final wrong = <int>[];
  for (final v in [...near, ...fallback]) {
    if (wrong.length >= 3) break;
    if (v > 0 && v != correct && !wrong.contains(v)) wrong.add(v);
  }
  return [correct, ...wrong]..shuffle(rng);
}
