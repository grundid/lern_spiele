import 'dart:math';

import 'syllable_levels.dart';

class SyllableCard {
  SyllableCard(this.syllable);

  final String syllable;
  bool open = false;
  bool matched = false;
}

enum Flip { again, first, match, miss }

/// Regeln des Silbenmemorys.
class SyllableGame {
  SyllableGame(this.level, {int? seed}) {
    for (final s in level.syllables) {
      cards
        ..add(SyllableCard(s))
        ..add(SyllableCard(s));
    }
    cards.shuffle(Random(seed));
  }

  final SyllableLevel level;
  final List<SyllableCard> cards = [];

  /// Zwei aufgedeckte Karten sind ein Zug.
  int moves = 0;

  /// Ein Wort der Stufe, in dem [syllable] vorkommt.
  SyllableWord example(String syllable) =>
      level.stage.words.firstWhere((w) => w.syllables.contains(syllable));

  int get pairs => level.syllables.length;
  int get found => cards.where((c) => c.matched).length ~/ 2;
  bool get isFinished => found == pairs;

  List<SyllableCard> get _open => [
        for (final c in cards)
          if (c.open && !c.matched) c
      ];

  /// Liegen zwei falsche Karten offen?
  bool get hasMiss => _open.length == 2;

  /// Deckt Karte [i] auf. Falsche Karten vom Zug davor drehen sich dabei um.
  /// Auf eine offene Karte zu tippen kostet nichts.
  Flip flip(int i) {
    final card = cards[i];
    if (card.open) return Flip.again;
    if (hasMiss) hide();
    final before = _open;
    card.open = true;
    if (before.isEmpty) return Flip.first;
    moves++;
    if (before.single.syllable != card.syllable) return Flip.miss;
    before.single.matched = card.matched = true;
    return Flip.match;
  }

  /// Dreht die zwei falschen Karten wieder um.
  void hide() {
    for (final c in _open) {
      c.open = false;
    }
  }

  /// Etwas Glück und Vergessen ist erlaubt.
  int get stars => moves <= pairs * 2
      ? 3
      : moves <= pairs * 3
          ? 2
          : 1;
}
