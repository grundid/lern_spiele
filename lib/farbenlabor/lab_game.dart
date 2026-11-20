import 'package:flutter/foundation.dart';

import 'lab_levels.dart';
import 'lab_state.dart';

/// Ein Gießvorgang (für Animation und Sound).
class Pour {
  const Pour(this.from, this.to, this.color, this.amount);
  final int from;
  final int to;
  final int color;
  final int amount;
}

enum LabTapResult { selected, deselected, poured, invalid, solved, ignored }

/// Spielzustand eines Farbenlabor-Levels mit Rückgängig und Extra-Glas.
class LabGame extends ChangeNotifier {
  LabGame(this.level) : state = level.start;

  final LabLevel level;
  LabState state;
  final List<LabState> _history = [];

  /// Ausgewähltes (angehobenes) Glas.
  int? selected;

  /// Glas, das gerade wegen eines ungültigen Zugs wackelt.
  int? shaking;

  int moves = 0;
  bool undoUsed = false;
  bool extraTubeUsed = false;

  bool get isSolved => state.isSolved;
  bool get canUndo => _history.isNotEmpty && !isSolved;
  bool get canAddTube => !extraTubeUsed && !isSolved;

  /// 3 Sterne ohne Hilfe, 2 mit Rückgängig, 1 mit Extra-Glas.
  int get stars => extraTubeUsed
      ? 1
      : undoUsed
          ? 2
          : 3;

  /// Antippen eines Glases. Liefert das Ergebnis und bei einem Zug den
  /// Gießvorgang (für die Animation).
  (LabTapResult, Pour?) tap(int i) {
    if (isSolved) return (LabTapResult.ignored, null);
    shaking = null;
    final sel = selected;
    if (sel == null) {
      if (state.isEmpty(i) || state.isComplete(i)) {
        return (LabTapResult.ignored, null);
      }
      selected = i;
      notifyListeners();
      return (LabTapResult.selected, null);
    }
    if (sel == i) {
      selected = null;
      notifyListeners();
      return (LabTapResult.deselected, null);
    }
    final amount = state.pourAmount(sel, i);
    if (amount == 0) {
      shaking = i;
      selected = null;
      notifyListeners();
      return (LabTapResult.invalid, null);
    }
    final pour = Pour(sel, i, state.top(sel)!, amount);
    _history.add(state);
    state = state.pour(sel, i);
    selected = null;
    moves++;
    notifyListeners();
    return (isSolved ? LabTapResult.solved : LabTapResult.poured, pour);
  }

  void undo() {
    if (!canUndo) return;
    state = _history.removeLast();
    selected = null;
    undoUsed = true;
    moves++;
    notifyListeners();
  }

  void addTube() {
    if (!canAddTube) return;
    _history.add(state);
    state = state.withExtraTube();
    // Rückgängig soll das Extra-Glas nicht wieder entfernen.
    _history.clear();
    extraTubeUsed = true;
    selected = null;
    notifyListeners();
  }

  void clearShake() {
    if (shaking == null) return;
    shaking = null;
    notifyListeners();
  }
}
