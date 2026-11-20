import 'package:flutter/foundation.dart';

import 'tierdoku_puzzle.dart';

enum CellMark { empty, cross, animal }

enum TapResult { crossed, cleared, placed, mistake, solved, failed, ignored }

/// Spielzustand eines TierDoku-Rätsels.
///
/// Antippen: leeres Feld → Kreuz („hier kein Tier“), Kreuz → Tier.
/// Ein Tier an falscher Stelle kostet ein Herz. Richtig gesetzte Tiere
/// bleiben stehen.
class TierDokuGame extends ChangeNotifier {
  TierDokuGame(this.puzzle, {this.autoCross = true})
      : marks = List.generate(
          puzzle.size,
          (_) => List.filled(puzzle.size, CellMark.empty),
        );

  static const maxMistakes = 3;

  final TierDokuPuzzle puzzle;
  final List<List<CellMark>> marks;

  /// Felder, die durch ein gesetztes Tier ausgeschlossen sind, als Kreuz
  /// anzeigen (Hilfe für jüngere Kinder).
  bool autoCross;

  int mistakes = 0;

  /// Zuletzt falsch gesetztes Feld (wird kurz rot angezeigt).
  (int, int)? wrongCell;

  int get size => puzzle.size;
  int get animalsPlaced =>
      marks.expand((r) => r).where((m) => m == CellMark.animal).length;
  bool get isSolved => animalsPlaced == size;
  bool get isFailed => mistakes >= maxMistakes;
  bool get isOver => isSolved || isFailed;
  int get hearts => maxMistakes - mistakes;

  /// 3 Sterne ohne Fehler, 2 mit einem, 1 mit zwei Fehlern.
  int get stars => (3 - mistakes).clamp(1, 3);

  /// Ob das Feld wegen eines gesetzten Tiers sicher leer bleibt.
  bool isBlocked(int r, int c) {
    for (var rr = 0; rr < size; rr++) {
      for (var cc = 0; cc < size; cc++) {
        if (marks[rr][cc] == CellMark.animal &&
            puzzle.conflicts(rr, cc, r, c)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Ob an dieser Stelle ein Kreuz angezeigt wird (selbst gesetzt oder
  /// automatisch).
  bool showsCross(int r, int c) =>
      marks[r][c] == CellMark.cross ||
      (autoCross && marks[r][c] == CellMark.empty && isBlocked(r, c));

  TapResult tap(int r, int c) {
    if (isOver) return TapResult.ignored;
    final mark = marks[r][c];
    if (mark == CellMark.animal) return TapResult.ignored;
    // Automatisch gekreuzte Felder sind sicher falsch – nicht antippbar.
    if (autoCross && mark == CellMark.empty && isBlocked(r, c)) {
      return TapResult.ignored;
    }
    wrongCell = null;
    TapResult result;
    if (mark == CellMark.empty) {
      marks[r][c] = CellMark.cross;
      result = TapResult.crossed;
    } else if (puzzle.isAnimal(r, c)) {
      marks[r][c] = CellMark.animal;
      result = isSolved ? TapResult.solved : TapResult.placed;
    } else {
      marks[r][c] = CellMark.empty;
      mistakes++;
      wrongCell = (r, c);
      result = isFailed ? TapResult.failed : TapResult.mistake;
    }
    notifyListeners();
    return result;
  }

  /// Kreuz entfernen (langes Drücken).
  TapResult clear(int r, int c) {
    if (isOver || marks[r][c] != CellMark.cross) return TapResult.ignored;
    marks[r][c] = CellMark.empty;
    notifyListeners();
    return TapResult.cleared;
  }

  void clearWrong() {
    if (wrongCell == null) return;
    wrongCell = null;
    notifyListeners();
  }

  void setAutoCross(bool value) {
    autoCross = value;
    notifyListeners();
  }
}
