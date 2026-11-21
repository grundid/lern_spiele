import 'dart:math';

/// Das Spielbrett eines Schiebepuzzles.
///
/// [tiles] enthält für jede Position (zeilenweise) die Nummer des Plättchens,
/// 0 ist die Lücke. Gelöst ist das Brett, wenn 1, 2, 3 … der Reihe nach
/// liegen und die Lücke unten rechts ist.
class SlideBoard {
  SlideBoard.solved(this.size)
      : tiles = [for (var i = 1; i < size * size; i++) i, 0];

  SlideBoard.fromTiles(this.size, List<int> tiles) : tiles = [...tiles];

  final int size;
  final List<int> tiles;

  int get blank => tiles.indexOf(0);
  int get tileCount => size * size - 1;

  bool get isSolved {
    for (var i = 0; i < tileCount; i++) {
      if (tiles[i] != i + 1) return false;
    }
    return true;
  }

  /// Ob das Plättchen auf [pos] schon an seinem Zielplatz liegt.
  bool isHome(int pos) => tiles[pos] != 0 && tiles[pos] == pos + 1;

  /// Zielplatz eines Plättchens.
  int homeOf(int tile) => tile - 1;

  /// Summe der Entfernungen aller Plättchen zu ihrem Zielplatz.
  int get manhattan {
    var sum = 0;
    for (var pos = 0; pos < tiles.length; pos++) {
      final t = tiles[pos];
      if (t == 0) continue;
      final home = homeOf(t);
      sum +=
          (pos ~/ size - home ~/ size).abs() + (pos % size - home % size).abs();
    }
    return sum;
  }

  /// Antippen von [pos]: Liegt es in derselben Zeile oder Spalte wie die
  /// Lücke, rutschen alle Plättchen dazwischen um einen Platz zur Lücke.
  /// Liefert die Anzahl der bewegten Plättchen (0 = nichts passiert).
  int tap(int pos) {
    final b = blank;
    if (pos == b) return 0;
    final sameRow = pos ~/ size == b ~/ size;
    final sameCol = pos % size == b % size;
    if (!sameRow && !sameCol) return 0;
    final step = sameRow ? (pos > b ? 1 : -1) : (pos > b ? size : -size);
    var moved = 0;
    var gap = b;
    while (gap != pos) {
      final next = gap + step;
      tiles[gap] = tiles[next];
      tiles[next] = 0;
      gap = next;
      moved++;
    }
    return moved;
  }

  /// Nachbarfelder der Lücke (oben, unten, links, rechts).
  List<int> neighboursOfBlank() {
    final b = blank;
    final r = b ~/ size;
    final c = b % size;
    return [
      if (r > 0) b - size,
      if (r < size - 1) b + size,
      if (c > 0) b - 1,
      if (c < size - 1) b + 1,
    ];
  }

  /// Mischt durch zufällige gültige Züge – so bleibt das Puzzle immer
  /// lösbar. Danach liegt die Lücke wieder unten rechts, und kein
  /// einziges Plättchen steht noch fertig in einer ganzen Reihe.
  void shuffle(Random rng) {
    final moves = size * size * 30;
    var previous = -1;
    for (var i = 0; i < moves || isSolved; i++) {
      final options = neighboursOfBlank()..remove(previous);
      final pick = options[rng.nextInt(options.length)];
      previous = blank;
      tap(pick);
    }
    // Lücke nach unten rechts schieben (wie bei einem echten Puzzle).
    while (blank % size != size - 1) {
      tap(blank + 1);
    }
    while (blank ~/ size != size - 1) {
      tap(blank + size);
    }
    if (isSolved) shuffle(rng);
  }

  /// Ob eine Stellung lösbar ist (Inversionen und Zeile der Lücke).
  static bool isSolvable(int size, List<int> tiles) {
    var inversions = 0;
    final values = tiles.where((t) => t != 0).toList();
    for (var i = 0; i < values.length; i++) {
      for (var j = i + 1; j < values.length; j++) {
        if (values[i] > values[j]) inversions++;
      }
    }
    if (size.isOdd) return inversions.isEven;
    final blankRowFromBottom = size - tiles.indexOf(0) ~/ size;
    return (inversions + blankRowFromBottom).isOdd;
  }
}
