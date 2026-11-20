import 'dart:math';

/// Eine konkrete Aufgabe wie 3 × 7.
class MathTask {
  const MathTask(this.a, this.b);

  final int a;
  final int b;

  int get result => a * b;

  /// Schlüssel unabhängig von der Reihenfolge: 3 × 7 und 7 × 3 sind
  /// dieselbe Aufgabe (dasselbe "Paar").
  String get pairKey => a <= b ? '$a×$b' : '$b×$a';

  String get label => '$a × $b';

  /// Zum Vorlesen: „mal“ statt „×“, damit die Stimme nicht „x“ sagt.
  String get spokenQuestion => '$a mal $b?';
  String get spokenSolution => '$a mal $b ist $result.';

  MathTask get flipped => MathTask(b, a);

  /// Erzeugt die Aufgabe aus einem [pairKey] (kleinerer Faktor zuerst).
  static MathTask fromPairKey(String key) {
    final parts = key.split('×');
    return MathTask(int.parse(parts[0]), int.parse(parts[1]));
  }

  @override
  bool operator ==(Object other) =>
      other is MathTask && other.a == a && other.b == b;

  @override
  int get hashCode => Object.hash(a, b);

  @override
  String toString() => label;
}

/// Liefert [count] Antwortmöglichkeiten (inkl. der richtigen) in
/// zufälliger Reihenfolge. Die falschen Antworten sind typische
/// Verwechslungen (Nachbaraufgaben), damit Raten nicht hilft.
List<int> buildAnswerOptions(MathTask task, int count, Random rng) {
  final correct = task.result;
  final near = <int>[
    task.a * (task.b + 1),
    task.a * (task.b - 1),
    (task.a + 1) * task.b,
    (task.a - 1) * task.b,
  ]..shuffle(rng);
  final fallback = <int>[correct + 1, correct + 2, correct + 10, correct - 1]
    ..shuffle(rng);

  final wrong = <int>[];
  for (final v in [...near, ...fallback]) {
    if (wrong.length >= count - 1) break;
    if (v > 0 && v != correct && !wrong.contains(v)) wrong.add(v);
  }
  return [correct, ...wrong]..shuffle(rng);
}
