import 'dart:math';

import '../silben/syllable_levels.dart';

/// Die Tasten liegen in jeder Stufe am selben Platz, damit das Kind sie
/// wiederfindet. Jede Reihe kommt mit einer Stufe dazu; „mo“ und „no“
/// klingen ähnlich und liegen deshalb weit auseinander.
const typeKeyRows = [
  ['ma', 'pa', 'o', 'la', 'li', 'mo'],
  ['no', 'di', 'ki', 'lo', 'fo', 'to'],
  ['sa', 'so', 'fa', 'te', 'mi', 'au'],
];

/// Neue Wörter je Stufe.
const typeWords = [
  ['Mama', 'Papa', 'Oma', 'Opa', 'Lama', 'Limo', 'lila'],
  ['Dino', 'Kino', 'Kilo', 'Foto'],
  ['Auto', 'Sofa', 'Tomate', 'Salami'],
];

/// So viele Wörter kommen auf ein Blatt; neue zuerst, der Rest sind Wörter
/// aus den Stufen davor.
const typeWordsPerSheet = 7;

final _known = {
  for (final s in syllableStages)
    for (final w in s.words) w.text: w,
};

final _bySyllables = {
  for (final w in _known.values) w.syllables.join('-'): w,
};

/// Das Wort zu [text].
SyllableWord typeWord(String text) => _known[text]!;

/// Ein bekanntes Wort aus diesen Silben, sonst null.
SyllableWord? wordOf(List<String> syllables) =>
    _bySyllables[syllables.join('-')];

/// Tasten, die in [level] (zählt ab 1) schon da sind.
Set<String> keysFor(int level) =>
    {for (final row in typeKeyRows.take(level)) ...row};

/// Regeln der Silbenschreibmaschine: Wort für Wort auf ein Blatt tippen.
class TypeGame {
  TypeGame(int level, {int? seed}) {
    final random = Random(seed);
    final fresh = [...typeWords[level - 1]]..shuffle(random);
    final old = [for (final w in typeWords.take(level - 1)) ...w]
      ..shuffle(random);
    words = [
      for (final w in [...fresh, ...old].take(typeWordsPerSheet)) typeWord(w),
    ];
  }

  late final List<SyllableWord> words;
  int round = 0;

  /// So viele Silben des Wortes stehen schon auf dem Papier.
  int typed = 0;
  int mistakes = 0;

  /// Falsche Tasten bei der aktuellen Silbe.
  int _misses = 0;

  SyllableWord get word => words[round];
  bool get solved => typed == word.syllables.length;
  int get total => words.length;
  int get done => round + (solved ? 1 : 0);
  bool get isFinished => done == total;

  /// Nach zwei Fehlern: die richtige Taste.
  String? get help => !solved && _misses >= 2 ? word.syllables[typed] : null;

  /// Drückt die Taste [syllable]; wahr, wenn sie als Nächstes passt.
  bool press(String syllable) {
    if (solved) return false;
    if (syllable != word.syllables[typed]) {
      mistakes++;
      _misses++;
      return false;
    }
    typed++;
    _misses = 0;
    return true;
  }

  void next() {
    round++;
    typed = 0;
    _misses = 0;
  }

  /// Die Tasten zu suchen ist schwer: ein paar Fehler sind erlaubt.
  int get stars => mistakes <= 3
      ? 3
      : mistakes <= 8
          ? 2
          : 1;
}
