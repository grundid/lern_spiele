import 'dart:math';

import 'word_levels.dart';

/// Eine Zelle im Buchstabenfeld.
typedef Cell = ({int row, int col});

/// Ein verstecktes Wort mit Lage im Feld.
class Placement {
  const Placement({
    required this.word,
    required this.row,
    required this.col,
    required this.dRow,
    required this.dCol,
  });

  /// Anzeigeform, z. B. „Hund“.
  final String word;
  final int row;
  final int col;
  final int dRow;
  final int dCol;

  /// Die Buchstaben im Feld, z. B. „HUND“.
  String get letters => word.toUpperCase();
  int get length => letters.length;

  Cell get start => (row: row, col: col);
  Cell get end =>
      (row: row + dRow * (length - 1), col: col + dCol * (length - 1));

  List<Cell> get cells => [
        for (var i = 0; i < length; i++)
          (row: row + dRow * i, col: col + dCol * i),
      ];
}

/// Ein fertiges Buchstabenfeld mit den versteckten Wörtern.
class WordPuzzle {
  WordPuzzle._(this.size, this.grid, this.placements);

  final int size;

  /// grid[row][col] – ein Großbuchstabe pro Zelle.
  final List<List<String>> grid;
  final List<Placement> placements;

  /// Erlaubte Richtungen: Wörter werden immer vorwärts gelesen
  /// (von links nach rechts bzw. von oben nach unten).
  static const _straight = [(0, 1), (1, 0)];
  static const _diagonal = [(1, 1), (-1, 1)];

  /// Füllbuchstaben grob nach Häufigkeit im Deutschen, damit das Feld
  /// natürlich aussieht.
  static const _filler = 'EEEEEEENNNNNIIIIISSSSRRRRAAAAATTTTDDDHHHUUUU'
      'LLLCCCGGGMMMOOOBBWWFFKKZZPVÄÖÜJY';

  /// Erzeugt ein neues Feld für [level]. Jeder Aufruf mischt neu.
  static WordPuzzle generate(WordLevel level, Random rng) {
    final directions = [..._straight, if (level.diagonal) ..._diagonal];
    // Lange Wörter zuerst – die kurzen passen danach leichter dazwischen.
    final words = [...level.words]
      ..sort((a, b) => b.length.compareTo(a.length));

    for (var attempt = 0; attempt < 200; attempt++) {
      final grid =
          List.generate(level.size, (_) => List.filled(level.size, ''));
      final placements = <Placement>[];
      var ok = true;
      for (final word in words) {
        final p = _place(word, grid, level.size, directions, rng);
        if (p == null) {
          ok = false;
          break;
        }
        placements.add(p);
      }
      if (!ok) continue;
      for (final row in grid) {
        for (var c = 0; c < row.length; c++) {
          if (row[c].isEmpty) row[c] = _filler[rng.nextInt(_filler.length)];
        }
      }
      // In der Liste in der Reihenfolge des Levels anzeigen.
      placements.sort((a, b) =>
          level.words.indexOf(a.word).compareTo(level.words.indexOf(b.word)));
      return WordPuzzle._(level.size, grid, placements);
    }
    throw StateError('Level ${level.number} ließ sich nicht erzeugen');
  }

  static Placement? _place(
    String word,
    List<List<String>> grid,
    int size,
    List<(int, int)> directions,
    Random rng,
  ) {
    final letters = word.toUpperCase();
    final n = letters.length;
    for (var tries = 0; tries < 400; tries++) {
      final (dr, dc) = directions[rng.nextInt(directions.length)];
      final r0 = rng.nextInt(size);
      final c0 = rng.nextInt(size);
      final r1 = r0 + dr * (n - 1);
      final c1 = c0 + dc * (n - 1);
      if (r1 < 0 || r1 >= size || c1 < 0 || c1 >= size) continue;
      var fits = true;
      for (var i = 0; i < n; i++) {
        final cell = grid[r0 + dr * i][c0 + dc * i];
        if (cell.isNotEmpty && cell != letters[i]) {
          fits = false;
          break;
        }
      }
      if (!fits) continue;
      final p = Placement(word: word, row: r0, col: c0, dRow: dr, dCol: dc);
      // Nicht komplett in einem anderen Wort verstecken.
      if (p.cells.every((c) => grid[c.row][c.col].isNotEmpty)) continue;
      for (var i = 0; i < n; i++) {
        grid[r0 + dr * i][c0 + dc * i] = letters[i];
      }
      return p;
    }
    return null;
  }

  /// Das noch nicht gefundene Wort, das auf der markierten Linie [cells]
  /// steht – vorwärts oder rückwärts markiert. Zählt auch, wenn ein Wort
  /// zufällig ein zweites Mal im Feld vorkommt.
  Placement? match(List<Cell> cells, Set<String> found) {
    if (cells.length < 2) return null;
    final text = cells.map((c) => grid[c.row][c.col]).join();
    final reversed = text.split('').reversed.join();
    for (final p in placements) {
      if (found.contains(p.word)) continue;
      if (p.letters == text || p.letters == reversed) return p;
    }
    return null;
  }

  /// Die Zellen einer geraden Linie (waagerecht, senkrecht, diagonal) von
  /// [a] nach [b], sonst nur [a].
  static List<Cell> line(Cell a, Cell b) {
    final dr = b.row - a.row;
    final dc = b.col - a.col;
    if (!(dr == 0 || dc == 0 || dr.abs() == dc.abs())) return [a];
    final n = max(dr.abs(), dc.abs());
    return [
      for (var i = 0; i <= n; i++)
        (row: a.row + dr.sign * i, col: a.col + dc.sign * i),
    ];
  }
}
