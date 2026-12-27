import 'package:flutter/foundation.dart';

import 'tower_puzzle.dart';

/// Ob eine Randzahl zur vollständig gefüllten Reihe passt.
enum ClueState { open, right, wrong }

/// Ein laufendes Hochhaus-Rätsel.
class TowerGame extends ChangeNotifier {
  TowerGame(this.puzzle)
      : solution = puzzle.solve()!.heights,
        values = List.filled(puzzle.size * puzzle.size, 0),
        notes = [
          for (var i = 0; i < puzzle.size * puzzle.size; i++) <int>{},
        ] {
    puzzle.givens.forEach((i, v) => values[i] = v);
    _fixed.addAll(puzzle.givens.keys);
  }

  final TowerPuzzle puzzle;
  final List<int> solution;

  /// Eingetragene Höhen, 0 = leer.
  final List<int> values;

  /// Kleine Merkzahlen pro Feld.
  final List<Set<int>> notes;

  /// Vorgegebene Felder und solche aus Tipps: nicht änderbar.
  final Set<int> _fixed = {};

  int? selected;
  bool noteMode = false;
  int hints = 0;

  int get size => puzzle.size;
  bool isFixed(int i) => _fixed.contains(i);

  /// Sterne: ohne Tipp 3, mit einem Tipp 2, sonst 1.
  int get stars => hints == 0 ? 3 : (hints == 1 ? 2 : 1);

  bool get isFull => !values.contains(0);

  /// Alle Regeln erfüllt (das Rätsel hat nur eine Lösung).
  bool get isSolved => listEquals(values, solution);

  /// Tipp auf ein Feld: Das Haus wird eins höher, nach dem höchsten ist
  /// das Feld wieder leer. Im Notiz-Modus wird das Feld nur gewählt.
  void tapCell(int i) {
    if (isSolved) return;
    selected = i;
    if (!noteMode && !isFixed(i)) values[i] = (values[i] + 1) % (size + 1);
    notifyListeners();
  }

  void toggleNoteMode() {
    noteMode = !noteMode;
    notifyListeners();
  }

  bool get canEdit => selected != null && !isFixed(selected!) && !isSolved;

  /// Höhe [v] direkt ins gewählte Feld, im Notiz-Modus als Merkzahl.
  void enter(int v) {
    if (!canEdit) return;
    final i = selected!;
    if (noteMode) {
      values[i] = 0;
      if (!notes[i].remove(v)) notes[i].add(v);
    } else {
      values[i] = v;
    }
    notifyListeners();
  }

  void erase() {
    if (!canEdit) return;
    values[selected!] = 0;
    notes[selected!].clear();
    notifyListeners();
  }

  /// Tipp: berichtigt zuerst ein falsches Feld, sonst füllt er das
  /// gewählte oder das erste leere Feld.
  void hint() {
    if (isSolved) return;
    var i = [
      for (var k = 0; k < values.length; k++)
        if (values[k] != 0 && values[k] != solution[k]) k,
    ].firstOrNull;
    if (i == null && selected != null && values[selected!] == 0) i = selected;
    i ??= values.indexOf(0);
    hints++;
    values[i] = solution[i];
    _fixed.add(i);
    selected = i;
    notifyListeners();
  }

  /// Merkzahlen, die noch möglich sind. Höhen, die schon in der Zeile oder
  /// Spalte stehen, werden nur ausgeblendet: Beim Hochtippen kommt man an
  /// anderen Höhen vorbei, das darf keine Notizen löschen.
  Set<int> visibleNotes(int i) => values[i] != 0
      ? const {}
      : notes[i].difference({
          for (var k = 0; k < values.length; k++)
            if (k ~/ size == i ~/ size || k % size == i % size) values[k],
        });

  /// Felder, deren Höhe in der Zeile oder Spalte doppelt vorkommt.
  Set<int> get duplicates => {
        for (var a = 0; a < values.length; a++)
          if (values[a] != 0)
            for (var b = 0; b < values.length; b++)
              if (a != b &&
                  values[a] == values[b] &&
                  (a ~/ size == b ~/ size || a % size == b % size))
                a,
      };

  ClueState clueState(TowerSide side, int i) {
    final row = [for (final c in puzzle.line(side, i)) values[c]];
    if (row.contains(0)) return ClueState.open;
    return visibleTowers(row) == puzzle.clues(side)[i]
        ? ClueState.right
        : ClueState.wrong;
  }
}
