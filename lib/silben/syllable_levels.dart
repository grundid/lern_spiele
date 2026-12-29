/// Ein Lesewort: Silben mit Bindestrich getrennt, dazu ein Bild, wenn es
/// ein eindeutiges gibt.
class SyllableWord {
  const SyllableWord(this._split, [this.emoji]);

  final String _split;
  final String? emoji;

  String get text => _split.replaceAll('-', '');

  /// Wie im Wort geschrieben: „Ha“, „se“.
  List<String> get parts => _split.split('-');

  /// Klein geschrieben: „ha“, „se“. So werden sie auch vorgelesen.
  List<String> get syllables => _split.toLowerCase().split('-');
}

/// Eine Stufe: zehn Wörter, deren neue Silben vorher geübt werden.
class SyllableStage {
  const SyllableStage(this.number, this.label, this.words);

  /// Zählt ab 1.
  final int number;
  final String label;
  final List<SyllableWord> words;

  /// Silben, die in dieser Stufe zum ersten Mal vorkommen.
  List<String> get newSyllables {
    final known = {
      for (final s in syllableStages.take(number - 1))
        for (final w in s.words) ...w.syllables,
    };
    return {for (final w in words) ...w.syllables}.difference(known).toList();
  }

  /// Alle Wörter bis zu dieser Stufe.
  List<SyllableWord> get knownWords =>
      [for (final s in syllableStages.take(number)) ...s.words];
}

/// 100 Wörter ohne Umlaute, höchstens drei Silben. Stufe 10 bringt keine
/// neuen Silben mehr.
const syllableStages = [
  SyllableStage(1, 'Mama, Oma, Limo', [
    SyllableWord('Ma-ma', '👩'),
    SyllableWord('Pa-pa', '👨'),
    SyllableWord('O-ma', '👵'),
    SyllableWord('O-pa', '👴'),
    SyllableWord('La-ma', '🦙'),
    SyllableWord('Li-mo', '🥤'),
    SyllableWord('li-la', '🟣'),
    SyllableWord('Ki-lo'),
    SyllableWord('Ki-no', '🎬'),
    SyllableWord('Di-no', '🦕'),
  ]),
  SyllableStage(2, 'Auto, Sofa, Salami', [
    SyllableWord('So-fa', '🛋️'),
    SyllableWord('Fo-to', '📸'),
    SyllableWord('Au-to', '🚗'),
    SyllableWord('Ku-li', '🖊️'),
    SyllableWord('Ju-li'),
    SyllableWord('Ju-do', '🥋'),
    SyllableWord('Sa-la-mi'),
    SyllableWord('Do-mi-no'),
    SyllableWord('Mi-ka-do'),
    SyllableWord('Ka-ka-du'),
  ]),
  SyllableStage(3, 'Hase, Rose, Banane', [
    SyllableWord('Ha-se', '🐰'),
    SyllableWord('Na-se', '👃'),
    SyllableWord('Ho-se', '👖'),
    SyllableWord('Do-se', '🥫'),
    SyllableWord('Ro-se', '🌹'),
    SyllableWord('Da-me'),
    SyllableWord('Na-me'),
    SyllableWord('Ba-na-ne', '🍌'),
    SyllableWord('Ka-no-ne'),
    SyllableWord('Ro-si-ne'),
  ]),
  SyllableStage(4, 'Lupe, Rabe, Tomate', [
    SyllableWord('To-ma-te', '🍅'),
    SyllableWord('Mo-na-te'),
    SyllableWord('No-te', '🎵'),
    SyllableWord('Ra-be'),
    SyllableWord('Tu-be'),
    SyllableWord('Bu-be', '👦'),
    SyllableWord('Bu-de'),
    SyllableWord('Ma-de'),
    SyllableWord('Lu-pe', '🔍'),
    SyllableWord('Hu-pe'),
  ]),
  SyllableStage(5, 'Schule, Schafe, Rakete', [
    SyllableWord('Schu-le', '🏫'),
    SyllableWord('Scha-le', '🥣'),
    SyllableWord('Scha-fe', '🐑'),
    SyllableWord('Wa-le', '🐋'),
    SyllableWord('Ta-ge', '📅'),
    SyllableWord('To-re', '🥅'),
    SyllableWord('Ra-ke-te', '🚀'),
    SyllableWord('Me-lo-ne', '🍉'),
    SyllableWord('Ka-me-le', '🐪'),
    SyllableWord('Ka-bi-ne'),
  ]),
  SyllableStage(6, 'Seife, Taube, Ameise', [
    SyllableWord('Sei-fe', '🧼'),
    SyllableWord('Sei-te', '📄'),
    SyllableWord('Rei-se', '🧳'),
    SyllableWord('Mei-se'),
    SyllableWord('Lei-ne'),
    SyllableWord('Bei-ne', '🦵'),
    SyllableWord('A-mei-se', '🐜'),
    SyllableWord('Rau-pe', '🐛'),
    SyllableWord('Tau-be', '🕊️'),
    SyllableWord('Pau-se'),
  ]),
  SyllableStage(7, 'Biene, Ziege, Papagei', [
    SyllableWord('Bie-ne', '🐝'),
    SyllableWord('Wie-se'),
    SyllableWord('Rie-se'),
    SyllableWord('Wie-ge'),
    SyllableWord('Zie-ge', '🐐'),
    SyllableWord('Flie-ge', '🪰'),
    SyllableWord('Lie-be', '❤️'),
    SyllableWord('Schie-ne', '🛤️'),
    SyllableWord('Pa-pa-gei', '🦜'),
    SyllableWord('Po-li-zei', '👮'),
  ]),
  SyllableStage(8, 'Nudel, Regen, Tiger', [
    SyllableWord('Na-del', '🪡'),
    SyllableWord('Nu-del', '🍝'),
    SyllableWord('Ku-gel'),
    SyllableWord('Ga-bel', '🍴'),
    SyllableWord('Ha-fen', '⚓'),
    SyllableWord('O-fen'),
    SyllableWord('Wa-gen'),
    SyllableWord('Re-gen', '🌧️'),
    SyllableWord('Ti-ger', '🐯'),
    SyllableWord('Ma-ler', '🎨'),
  ]),
  SyllableStage(9, 'Blume, Krone, Krokodil', [
    SyllableWord('Blu-me', '🌼'),
    SyllableWord('Kro-ne', '👑'),
    SyllableWord('Zi-tro-ne', '🍋'),
    SyllableWord('Ze-bra', '🦓'),
    SyllableWord('Ko-bra', '🐍'),
    SyllableWord('Pa-pri-ka', '🫑'),
    SyllableWord('Kro-ko-dil', '🐊'),
    SyllableWord('Bru-der'),
    SyllableWord('Fe-der', '🪶'),
    SyllableWord('Le-der'),
  ]),
  SyllableStage(10, 'Lesemeister', [
    SyllableWord('Tu-ba'),
    SyllableWord('Ka-nu', '🛶'),
    SyllableWord('Pau-ke', '🥁'),
    SyllableWord('Blu-se', '👚'),
    SyllableWord('Na-gel'),
    SyllableWord('Ka-bel', '🔌'),
    SyllableWord('Zie-gel', '🧱'),
    SyllableWord('Rie-gel'),
    SyllableWord('Flie-ger', '✈️'),
    SyllableWord('Lie-der'),
  ]),
];

enum SyllableTask {
  memory('Memory', 'Finde zwei gleiche Silben!'),
  build('Wörter bauen', 'Bau das Wort aus Silben!'),
  read('Wörter lesen', 'Lies das Wort und tippe auf das Bild!');

  const SyllableTask(this.label, this.hint);
  final String label;
  final String hint;
}

class SyllableLevel {
  const SyllableLevel(this.stage, this.task, [this.syllables = const []]);

  final SyllableStage stage;
  final SyllableTask task;

  /// Nur beim Memory: Jede Silbe kommt auf zwei Karten.
  final List<String> syllables;
}

/// Alle Level: je Stufe zweimal Memory, dann Wörter bauen und lesen.
final List<SyllableLevel> syllableLevels = [
  for (final stage in syllableStages) ...[
    // Abwechselnd verteilt, damit ähnliche Silben (rei, mei) eher getrennt
    // liegen.
    if (stage.newSyllables case final s when s.isNotEmpty)
      for (final half in [0, 1])
        SyllableLevel(stage, SyllableTask.memory,
            [for (var i = half; i < s.length; i += 2) s[i]]),
    SyllableLevel(stage, SyllableTask.build),
    SyllableLevel(stage, SyllableTask.read),
  ],
];
