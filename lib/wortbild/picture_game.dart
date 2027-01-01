import 'dart:math';

import '../silben/syllable_game.dart' show Flip;
import '../silben/syllable_levels.dart';

/// Zeigt entweder das geschriebene Wort oder sein Bild.
class PictureCard {
  PictureCard(this.word, {required this.isPicture});

  final SyllableWord word;
  final bool isPicture;
  bool open = false;
  bool matched = false;
}

/// Regeln des Wort-Bild-Memorys: Ein Paar sind ein Wort und sein Bild.
class PictureGame {
  PictureGame(this.words, {int? seed}) {
    for (final w in words) {
      cards
        ..add(PictureCard(w, isPicture: false))
        ..add(PictureCard(w, isPicture: true));
    }
    cards.shuffle(Random(seed));
  }

  final List<SyllableWord> words;
  final List<PictureCard> cards = [];

  /// Zwei aufgedeckte Karten sind ein Zug.
  int moves = 0;

  int get pairs => words.length;
  int get found => cards.where((c) => c.matched).length ~/ 2;
  bool get isFinished => found == pairs;

  List<PictureCard> get _open => [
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
    if (before.single.word != card.word) return Flip.miss;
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
