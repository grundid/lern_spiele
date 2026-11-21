import 'dart:math';

import 'package:flutter/foundation.dart';

import 'slide_board.dart';

/// Spielzustand eines Schiebepuzzles (Zahlen oder Bild).
class SlideGame extends ChangeNotifier {
  SlideGame(this.size, {Random? random})
      : board = SlideBoard.solved(size)..shuffle(random ?? Random()) {
    startDistance = board.manhattan;
  }

  final int size;
  final SlideBoard board;

  /// Summe der Entfernungen beim Start (Maß für die Schwierigkeit).
  late final int startDistance;

  int moves = 0;
  final Stopwatch _clock = Stopwatch();

  /// Im Bild-Modus: wurden Zahlen als Hilfe eingeblendet?
  bool numbersUsed = false;

  bool get isSolved => board.isSolved;
  bool get started => moves > 0;
  int get seconds => _clock.elapsed.inSeconds;

  /// Bild-Modus: 3 Sterne ohne Zahlen-Hilfe und mit nicht zu vielen Zügen,
  /// je ein Stern weniger für Zahlen-Hilfe bzw. sehr viele Züge.
  int get pictureStars {
    var stars = 3;
    if (numbersUsed) stars--;
    if (moves > startDistance * 5 + size * size) stars--;
    return max(1, stars);
  }

  /// Antippen einer Position. Liefert die Anzahl bewegter Plättchen.
  int tap(int pos) {
    if (isSolved) return 0;
    final moved = board.tap(pos);
    if (moved == 0) return 0;
    if (!_clock.isRunning && moves == 0) _clock.start();
    moves += moved;
    if (isSolved) _clock.stop();
    notifyListeners();
    return moved;
  }

  void markNumbersUsed() {
    if (numbersUsed) return;
    numbersUsed = true;
    notifyListeners();
  }
}
