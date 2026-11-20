import 'tierdoku_puzzle.dart';
import 'tierdoku_puzzles.dart';

/// Ein TierDoku-Level mit seinem (fest gespeicherten) Rätsel.
class TierDokuLevel {
  const TierDokuLevel(this.number, this.puzzle);

  final int number;
  final TierDokuPuzzle puzzle;
  int get size => puzzle.size;
}

/// 15 Level von 5×5 bis 8×8 (erzeugt mit tool/generate_tierdoku.dart).
final List<TierDokuLevel> tierDokuLevels = [
  for (var i = 0; i < tierDokuPuzzles.length; i++)
    TierDokuLevel(i + 1, tierDokuPuzzles[i]),
];
