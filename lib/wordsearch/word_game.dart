import 'dart:math';

import 'package:flutter/foundation.dart';

import 'word_levels.dart';
import 'word_puzzle.dart';

/// Ein gefundenes Wort mit den markierten Zellen und seiner Farbe.
class FoundWord {
  const FoundWord(this.placement, this.cells, this.colorIndex);
  final Placement placement;
  final List<Cell> cells;
  final int colorIndex;
}

/// Spielzustand einer Wortsuche (unabhängig von der Darstellung).
class WordGame extends ChangeNotifier {
  WordGame(WordLevel level, {Random? random})
      : this._(level, random ?? Random());

  WordGame._(this.level, this._rng) : puzzle = WordPuzzle.generate(level, _rng);

  final WordLevel level;
  final WordPuzzle puzzle;
  final Random _rng;

  final List<FoundWord> found = [];
  int hintsUsed = 0;

  /// So lange muss ohne Erfolg gesucht werden, bevor ein Tipp möglich ist.
  static const hintDelay = Duration(minutes: 1);

  /// Suchzeit seit Spielbeginn, dem letzten gefundenen Wort oder dem
  /// letzten Tipp.
  Duration searchTime = Duration.zero;

  bool get hintAvailable => !isFinished && searchTime >= hintDelay;

  /// Spielzeit weiterzählen (vom Bildschirm etwa jede Sekunde aufgerufen).
  void tick(Duration dt) {
    if (isFinished) return;
    final before = hintAvailable;
    searchTime += dt;
    if (hintAvailable != before) notifyListeners();
  }

  /// Zelle, die gerade als Tipp blinkt (Anfangsbuchstabe eines Worts).
  Cell? hintCell;

  /// Laufende Markierung (Anfang und aktuelles Ende).
  Cell? selectStart;
  Cell? selectEnd;

  Set<String> get foundWords => {for (final f in found) f.placement.word};
  bool get isFinished => found.length == puzzle.placements.length;

  /// 3 Sterne ohne Tipp, 2 mit bis zu zwei Tipps, sonst 1.
  int get stars => hintsUsed == 0
      ? 3
      : hintsUsed <= 2
          ? 2
          : 1;

  List<Cell> get selection {
    final a = selectStart;
    if (a == null) return const [];
    return WordPuzzle.line(a, selectEnd ?? a);
  }

  void startSelection(Cell cell) {
    selectStart = cell;
    selectEnd = cell;
    notifyListeners();
  }

  void updateSelection(Cell cell) {
    if (selectStart == null || cell == selectEnd) return;
    selectEnd = cell;
    notifyListeners();
  }

  void cancelSelection() {
    selectStart = null;
    selectEnd = null;
    notifyListeners();
  }

  /// Wertet die aktuelle Markierung aus. Liefert das gefundene Wort oder
  /// null (bei Fehlgriff oder zu kurzer Markierung).
  FoundWord? finishSelection() {
    final cells = selection;
    selectStart = null;
    selectEnd = null;
    final p = puzzle.match(cells, foundWords);
    FoundWord? result;
    if (p != null) {
      result = FoundWord(p, cells, found.length);
      found.add(result);
      searchTime = Duration.zero;
      if (hintCell != null && p.cells.contains(hintCell)) hintCell = null;
    }
    notifyListeners();
    return result;
  }

  /// Zeigt den Anfangsbuchstaben eines noch nicht gefundenen Worts.
  Placement? hint() {
    if (!hintAvailable) return null;
    final open =
        puzzle.placements.where((p) => !foundWords.contains(p.word)).toList();
    if (open.isEmpty) return null;
    final p = open[_rng.nextInt(open.length)];
    hintsUsed++;
    searchTime = Duration.zero;
    hintCell = p.start;
    notifyListeners();
    return p;
  }

  void clearHint() {
    if (hintCell == null) return;
    hintCell = null;
    notifyListeners();
  }
}
