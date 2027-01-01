import 'dart:math';

import 'syllable_levels.dart';

/// Gemeinsame Regeln der Wortspiele: Runde für Runde ein Wort.
abstract class WordGame {
  WordGame(this.stage, this.random);

  final SyllableStage stage;
  final Random random;
  late final List<SyllableWord> words;

  int round = 0;
  int mistakes = 0;

  /// Ist das aktuelle Wort gelöst?
  bool solved = false;

  SyllableWord get word => words[round];
  int get total => words.length;
  int get done => round + (solved ? 1 : 0);
  bool get isFinished => done == total;

  int get stars => mistakes <= 1
      ? 3
      : mistakes <= 4
          ? 2
          : 1;

  /// Bereitet die Runde für [word] vor.
  void deal();

  void next() {
    round++;
    solved = false;
    deal();
  }
}

/// Wörter bauen: die Silben eines Wortes in der richtigen Reihenfolge
/// antippen.
class BuildGame extends WordGame {
  BuildGame(SyllableStage stage, {int? seed}) : super(stage, Random(seed)) {
    words = [...stage.words]..shuffle(random);
    deal();
  }

  /// Silben zur Auswahl, zwei davon gehören nicht zum Wort. Sie klingen
  /// auch nicht ähnlich: kein „do“ beim Foto.
  List<String> tiles = [];

  /// Schon benutzte Kacheln, in der Reihenfolge des Wortes.
  final List<int> used = [];

  @override
  void deal() {
    used.clear();
    final others = {for (final w in stage.knownWords) ...w.syllables}
        .difference(word.syllables.toSet())
        .where((o) => word.syllables.every((s) => syllableLikeness(o, s) < 20))
        .toList()
      ..shuffle(random);
    tiles = [...word.syllables, ...others.take(2)]..shuffle(random);
  }

  /// Tippt Kachel [i] an; wahr, wenn sie als Nächstes passt.
  bool tap(int i) {
    if (tiles[i] != word.syllables[used.length]) {
      mistakes++;
      return false;
    }
    used.add(i);
    solved = used.length == word.syllables.length;
    return true;
  }
}

/// Wörter lesen: zum geschriebenen Wort das passende Bild finden.
class ReadGame extends WordGame {
  ReadGame(SyllableStage stage, {int? seed}) : super(stage, Random(seed)) {
    final fresh = [
      for (final w in stage.words)
        if (w.emoji != null) w
    ]..shuffle(random);
    final old = [
      for (final w in stage.knownWords)
        if (w.emoji != null && !fresh.contains(w)) w
    ]..shuffle(random);
    // Zu wenige Bilder in dieser Stufe: mit bekannten Wörtern auffüllen.
    words = [...fresh, ...old].take(rounds).toList();
    deal();
  }

  static const rounds = 8;

  List<SyllableWord> choices = [];

  /// Schon falsch angetippte Bilder.
  final Set<int> wrong = {};

  @override
  void deal() {
    wrong.clear();
    final others = [
      for (final w in stage.knownWords)
        if (w.emoji != null && w != word) w
    ]..shuffle(random);
    // Ein Wort mit gleichem Anfang, damit der erste Buchstabe nicht reicht.
    String first(SyllableWord w) => w.syllables.first[0];
    final twin = others.where((w) => first(w) == first(word)).take(1).toList();
    others.removeWhere(twin.contains);
    choices = [word, ...twin, ...others].take(4).toList()..shuffle(random);
  }

  bool tap(int i) {
    if (choices[i] == word) return solved = true;
    if (wrong.add(i)) mistakes++;
    return false;
  }
}
