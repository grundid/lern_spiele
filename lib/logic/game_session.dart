import 'dart:math';

import 'levels.dart';
import 'math_task.dart';
import 'progress_store.dart';

/// Entscheidet, welche Aufgabe als Nächstes kommt, und wertet Antworten aus.
abstract class GameSession {
  String get title;
  int get optionCount;
  double get progress;
  bool get isFinished;
  int get correctCount;
  int get wrongCount;

  /// Nächste Aufgabe oder `null`, wenn die Runde vorbei ist.
  MathTask? nextTask();
  void answer(MathTask task, {required bool correct});
  void onFinished();

  int get stars => wrongCount == 0 ? 3 : (wrongCount <= 3 ? 2 : 1);
}

/// Reihen-Level: Jedes Aufgabenpaar (z. B. 3×5 / 5×3) muss
/// [requiredCorrectPerTask]-mal richtig gelöst werden. Beide Richtungen
/// werden abwechselnd gestellt. Falsche Antworten ziehen einen Punkt ab und
/// die Aufgabe kommt kurz darauf erneut. Gemerkte Fehler aus anderen Reihen
/// werden gelegentlich eingestreut.
class LevelSession extends GameSession {
  LevelSession(this.level, this.store, {Random? random})
      : _rng = random ?? Random() {
    for (final key in level.pairKeys) {
      _counts[key] = 0;
    }
  }

  final LevelDef level;
  final ProgressStore store;
  final Random _rng;

  final Map<String, int> _counts = {};
  final Map<String, bool> _flipNext = {};
  final List<_Retry> _retries = [];
  final List<String> _recent = [];
  int _correct = 0;
  int _wrong = 0;

  /// Anteil eingestreuter Fehler-Aufgaben aus anderen Reihen.
  static const double foreignMistakeChance = 0.2;

  @override
  String get title => level.title;
  @override
  int get optionCount => level.optionCount;
  @override
  int get correctCount => _correct;
  @override
  int get wrongCount => _wrong;

  int correctFor(String pairKey) => _counts[pairKey] ?? 0;

  @override
  double get progress {
    final sum = _counts.values
        .fold<int>(0, (s, c) => s + min(c, requiredCorrectPerTask));
    return sum / (_counts.length * requiredCorrectPerTask);
  }

  @override
  bool get isFinished =>
      _counts.values.every((c) => c >= requiredCorrectPerTask);

  @override
  MathTask? nextTask() {
    if (isFinished) return null;

    for (final r in _retries) {
      r.due--;
    }
    final dueIndex = _retries.indexWhere((r) => r.due <= 0);
    if (dueIndex >= 0) {
      final task = _retries.removeAt(dueIndex).task;
      _remember(task.pairKey);
      return task;
    }

    final foreign =
        store.mistakeKeys.where((k) => !_counts.containsKey(k)).toList();
    if (foreign.isNotEmpty && _rng.nextDouble() < foreignMistakeChance) {
      final key = foreign[_rng.nextInt(foreign.length)];
      final task = MathTask.fromPairKey(key);
      _remember(key);
      return _rng.nextBool() ? task.flipped : task;
    }

    var open = _counts.entries
        .where((e) => e.value < requiredCorrectPerTask)
        .map((e) => e.key)
        .toList();
    final fresh = open.where((k) => !_recent.contains(k)).toList();
    if (fresh.isNotEmpty) open = fresh;

    // Aufgaben mit weniger richtigen Antworten kommen häufiger.
    final weights = [
      for (final k in open) requiredCorrectPerTask - _counts[k]! + 1,
    ];
    var roll = _rng.nextInt(weights.reduce((a, b) => a + b));
    var chosen = open.last;
    for (var i = 0; i < open.length; i++) {
      roll -= weights[i];
      if (roll < 0) {
        chosen = open[i];
        break;
      }
    }
    return _orient(chosen);
  }

  MathTask _orient(String key) {
    final base = MathTask.fromPairKey(key);
    final flip = _flipNext[key] ?? _rng.nextBool();
    _flipNext[key] = !flip;
    _remember(key);
    return flip ? base.flipped : base;
  }

  void _remember(String key) {
    _recent.add(key);
    if (_recent.length > 2) _recent.removeAt(0);
  }

  @override
  void answer(MathTask task, {required bool correct}) {
    store.recordAnswer(task, correct: correct);
    if (correct) {
      _correct++;
    } else {
      _wrong++;
    }
    final key = task.pairKey;
    final count = _counts[key];
    if (count == null) return;
    if (correct) {
      _counts[key] = count + 1;
    } else {
      _counts[key] = max(0, count - 1);
      // Gleiche Aufgabe nach einer anderen Aufgabe wiederholen.
      _retries.add(_Retry(task, 2));
    }
  }

  @override
  void onFinished() => store.completeLevel(level.number, stars);
}

/// Fehler-Training: übt nur die gemerkten falschen Aufgaben.
class TrainingSession extends GameSession {
  TrainingSession(this.store, {Random? random})
      : _rng = random ?? Random(),
        _startRemaining =
            store.mistakes.values.fold<int>(0, (a, b) => a + b);

  static const int maxTasks = 30;

  final ProgressStore store;
  final Random _rng;
  final int _startRemaining;
  int _answered = 0;
  int _correct = 0;
  int _wrong = 0;
  String? _last;

  @override
  String get title => 'Fehler-Training';
  @override
  int get optionCount => 3;
  @override
  int get correctCount => _correct;
  @override
  int get wrongCount => _wrong;

  @override
  double get progress {
    if (_startRemaining == 0) return 1;
    final remaining = store.mistakes.values.fold<int>(0, (a, b) => a + b);
    final byLearning = 1 - remaining / _startRemaining;
    return max(byLearning, _answered / maxTasks).clamp(0.0, 1.0);
  }

  @override
  bool get isFinished => store.mistakeCount == 0 || _answered >= maxTasks;

  @override
  MathTask? nextTask() {
    if (isFinished) return null;
    final keys = store.mistakeKeys;
    if (keys.length > 1) keys.remove(_last);
    final key = keys[_rng.nextInt(keys.length)];
    _last = key;
    final task = MathTask.fromPairKey(key);
    return _rng.nextBool() ? task.flipped : task;
  }

  @override
  void answer(MathTask task, {required bool correct}) {
    store.recordAnswer(task, correct: correct);
    _answered++;
    if (correct) {
      _correct++;
    } else {
      _wrong++;
    }
  }

  @override
  void onFinished() {}
}

class _Retry {
  _Retry(this.task, this.due);
  final MathTask task;
  int due;
}
