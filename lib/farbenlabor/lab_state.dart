import 'dart:math';

/// Inhalt der Reagenzgläser im Farbenlabor.
///
/// Jedes Glas ist eine Liste von Farbnummern von unten nach oben; jede
/// Schicht ist eine Einheit Flüssigkeit. Ein Glas fasst [capacity] Schichten.
class LabState {
  LabState(List<List<int>> tubes, {this.capacity = 4})
      : tubes = [for (final t in tubes) List.unmodifiable(t)];

  /// Aus gespeicherter Form, z. B. "0121|3300||" (ein Zeichen pro Schicht,
  /// Gläser durch | getrennt).
  factory LabState.parse(String data, {int capacity = 4}) => LabState(
        [
          for (final t in data.split('|'))
            [
              for (final ch in t.split(''))
                if (ch.isNotEmpty) int.parse(ch)
            ],
        ],
        capacity: capacity,
      );

  final List<List<int>> tubes;
  final int capacity;

  String encode() => tubes.map((t) => t.join()).join('|');

  int get colorCount =>
      tubes.expand((t) => t).fold(-1, (m, c) => max(m, c)) + 1;

  bool isEmpty(int i) => tubes[i].isEmpty;
  int? top(int i) => tubes[i].isEmpty ? null : tubes[i].last;

  /// Länge der obersten zusammenhängenden Farbschicht.
  int topRun(int i) {
    final t = tubes[i];
    if (t.isEmpty) return 0;
    var n = 1;
    while (n < t.length && t[t.length - 1 - n] == t.last) {
      n++;
    }
    return n;
  }

  /// Glas voll mit einer einzigen Farbe.
  bool isComplete(int i) {
    final t = tubes[i];
    return t.length == capacity && t.every((c) => c == t.first);
  }

  bool get isSolved => [
        for (var i = 0; i < tubes.length; i++)
          tubes[i].isEmpty || isComplete(i),
      ].every((ok) => ok);

  /// Wie viele Schichten von [from] nach [to] fließen würden (0 = geht nicht).
  int pourAmount(int from, int to) {
    if (from == to || tubes[from].isEmpty) return 0;
    final space = capacity - tubes[to].length;
    if (space == 0) return 0;
    if (tubes[to].isNotEmpty && tubes[to].last != tubes[from].last) return 0;
    return min(space, topRun(from));
  }

  LabState pour(int from, int to) {
    final n = pourAmount(from, to);
    if (n == 0) return this;
    final next = [
      for (final t in tubes) [...t]
    ];
    final color = next[from].last;
    next[from].removeRange(next[from].length - n, next[from].length);
    next[to].addAll(List.filled(n, color));
    return LabState(next, capacity: capacity);
  }

  LabState withExtraTube() =>
      LabState([...tubes, const []], capacity: capacity);

  /// Schlüssel unabhängig von der Reihenfolge der Gläser (für den Löser).
  String get canonicalKey =>
      (tubes.map((t) => t.join()).toList()..sort()).join('|');
}

/// Sucht eine Lösung per Tiefensuche. Liefert die Züge (von, nach) oder null,
/// wenn das Level unlösbar ist. [maxStates] begrenzt die Suche.
List<(int, int)>? solveLab(LabState start, {int maxStates = 400000}) {
  final seen = <String>{};
  final path = <(int, int)>[];
  var visited = 0;

  bool search(LabState s) {
    if (s.isSolved) return true;
    if (++visited > maxStates) return false;
    if (!seen.add(s.canonicalKey)) return false;
    final n = s.tubes.length;
    for (var from = 0; from < n; from++) {
      if (s.tubes[from].isEmpty || s.isComplete(from)) continue;
      // Ein einfarbiges Glas in ein leeres zu kippen bringt nichts.
      final uniform = s.topRun(from) == s.tubes[from].length;
      var triedEmpty = false;
      for (var to = 0; to < n; to++) {
        final amount = s.pourAmount(from, to);
        if (amount == 0) continue;
        if (s.tubes[to].isEmpty) {
          if (uniform || triedEmpty) continue;
          triedEmpty = true;
        }
        path.add((from, to));
        if (search(s.pour(from, to))) return true;
        path.removeLast();
      }
    }
    return false;
  }

  return search(start) ? path : null;
}

/// Erzeugt ein zufälliges, lösbares Level mit [colors] Farben, ebenso vielen
/// gefüllten Gläsern und zwei leeren.
LabState generateLab(int colors, Random rng, {int capacity = 4}) {
  for (var attempt = 0; attempt < 2000; attempt++) {
    final layers = [
      for (var c = 0; c < colors; c++) ...List.filled(capacity, c),
    ]..shuffle(rng);
    final tubes = [
      for (var t = 0; t < colors; t++)
        layers.sublist(t * capacity, (t + 1) * capacity),
      <int>[],
      <int>[],
    ];
    final state = LabState(tubes, capacity: capacity);
    // Nicht zu einfach: kein Glas schon fertig, kaum gleiche Nachbarn.
    var sameNeighbours = 0;
    for (final t in tubes) {
      for (var i = 1; i < t.length; i++) {
        if (t[i] == t[i - 1]) sameNeighbours++;
      }
    }
    if (sameNeighbours > colors ~/ 2) continue;
    if (solveLab(state) == null) continue;
    return state;
  }
  throw StateError('Kein lösbares Level mit $colors Farben gefunden');
}
