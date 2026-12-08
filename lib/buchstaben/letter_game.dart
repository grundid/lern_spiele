import 'dart:math';

import 'package:flutter/foundation.dart';

import 'letter_levels.dart';

/// Ergebnis eines Tipps auf ein Feld.
enum LetterTap { upper, lower, wrong, already }

/// Spiellogik der Buchstabensuche: ein Feld voller Buchstaben, in dem alle
/// großen und kleinen Exemplare des gesuchten Buchstabens angetippt werden.
class LetterGame extends ChangeNotifier {
  LetterGame(
    this.level, {
    Random? random,
    this.rows = 8,
    this.cols = 8,
    this.perCase = 6,
  }) : grid = _build(level, random ?? Random(), rows * cols, perCase);

  final LetterLevel level;
  final int rows;
  final int cols;

  /// Anzahl der großen und der kleinen Zielbuchstaben (je).
  final int perCase;

  /// Buchstaben zeilenweise.
  final List<String> grid;

  final Set<int> found = {};
  int mistakes = 0;

  bool isUpper(int i) => grid[i] == level.upper;
  bool isTarget(int i) => grid[i] == level.upper || grid[i] == level.lower;

  int get upperFound => found.where(isUpper).length;
  int get lowerFound => found.length - upperFound;
  bool get isFinished => found.length == perCase * 2;

  /// 3 Sterne bis 1 Fehler, 2 Sterne bis 4 Fehler, sonst 1.
  int get stars => mistakes <= 1 ? 3 : (mistakes <= 4 ? 2 : 1);

  LetterTap tap(int i) {
    if (isFinished || found.contains(i)) return LetterTap.already;
    if (!isTarget(i)) {
      mistakes++;
      notifyListeners();
      return LetterTap.wrong;
    }
    found.add(i);
    notifyListeners();
    return isUpper(i) ? LetterTap.upper : LetterTap.lower;
  }

  static List<String> _build(
      LetterLevel level, Random rnd, int cells, int perCase) {
    final banned = {
      level.upper,
      level.lower,
      ...(sameShape[level.lower] ?? '').split(''),
    };
    bool allowed(String c) => !banned.contains(c);

    final similar = [
      ...lookAlikes[level.lower]!.split(''),
      ...lookAlikes[level.upper]!.split(''),
    ].where(allowed).toList();
    final all = [
      for (final c in alphabet.split('')) ...[c, c.toUpperCase()],
    ].where(allowed).toList();

    final grid = <String>[
      for (var i = 0; i < perCase; i++) level.upper,
      for (var i = 0; i < perCase; i++) level.lower,
      for (var i = 2 * perCase; i < cells; i++)
        // Gut die Hälfte der Ablenkung sieht dem Ziel ähnlich.
        rnd.nextDouble() < 0.55
            ? similar[rnd.nextInt(similar.length)]
            : all[rnd.nextInt(all.length)],
    ];
    grid.shuffle(rnd);
    return grid;
  }
}
