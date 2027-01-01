import '../silben/syllable_levels.dart';

/// Die Wörter je Level: aus dem Silbenmemory, aber nur solche mit einem
/// eindeutigen Bild. Erst wenige kurze, dann mehr und ähnliche (Hase, Nase).
const pictureLevelWords = [
  ['Mama', 'Auto', 'Limo'],
  ['Oma', 'Dino', 'Sofa'],
  ['Papa', 'Lama', 'Foto', 'Kuli'],
  ['Opa', 'Rose', 'Lupe', 'Tomate'],
  ['Hase', 'Nase', 'Hose', 'Dose'],
  ['Banane', 'Melone', 'Rakete', 'Schule', 'Note'],
  ['Seife', 'Taube', 'Raupe', 'Ameise', 'Biene'],
  ['Ziege', 'Fliege', 'Tiger', 'Regen', 'Papagei', 'Polizei'],
  ['Nadel', 'Nudel', 'Blume', 'Krone', 'Zebra', 'Feder'],
  [
    'Kanu',
    'Pauke',
    'Bluse',
    'Flieger',
    'Kobra',
    'Zitrone',
    'Paprika',
    'Krokodil',
  ],
];

final _byText = {
  for (final s in syllableStages)
    for (final w in s.words) w.text: w,
};

/// Die Wörter von [level] (zählt ab 1).
List<SyllableWord> wordsFor(int level) =>
    [for (final w in pictureLevelWords[level - 1]) _byText[w]!];
