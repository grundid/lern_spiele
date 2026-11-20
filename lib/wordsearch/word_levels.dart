/// Ein Level der Wortsuche: Thema, Feldgröße und die versteckten Wörter.
class WordLevel {
  const WordLevel({
    required this.number,
    required this.theme,
    required this.size,
    required this.words,
    this.diagonal = true,
  });

  final int number;
  final String theme;

  /// Kantenlänge des quadratischen Buchstabenfelds (10–20).
  final int size;

  /// Die Wörter so, wie sie in der Liste angezeigt werden (z. B. „Hund“).
  /// Im Feld stehen sie in Großbuchstaben.
  final List<String> words;

  /// Ob Wörter auch diagonal liegen dürfen (die ersten Level nur waagerecht
  /// und senkrecht, damit der Einstieg leichter ist).
  final bool diagonal;
}

/// Alle Level, vom kleinen zum großen Feld.
/// Wörter ohne „ß“, weil es im Großbuchstaben-Feld zu „SS“ würde.
const List<WordLevel> wordLevels = [
  WordLevel(
    number: 1,
    theme: 'Tiere',
    size: 10,
    diagonal: false,
    words: [
      'Hund', 'Katze', 'Maus', 'Pferd', 'Kuh', //
      'Schaf', 'Ziege', 'Hase', 'Fuchs', 'Igel',
    ],
  ),
  WordLevel(
    number: 2,
    theme: 'Obst',
    size: 10,
    diagonal: false,
    words: [
      'Apfel', 'Birne', 'Kirsche', 'Banane', 'Traube', //
      'Melone', 'Zitrone', 'Orange', 'Kiwi', 'Pflaume',
    ],
  ),
  WordLevel(
    number: 3,
    theme: 'Farben',
    size: 11,
    words: [
      'Rot', 'Blau', 'Grün', 'Gelb', 'Orange', 'Lila', //
      'Rosa', 'Braun', 'Schwarz', 'Silber', 'Grau', 'Türkis',
    ],
  ),
  WordLevel(
    number: 4,
    theme: 'Weltraum',
    size: 12,
    words: [
      'Stern', 'Mond', 'Sonne', 'Planet', 'Rakete', 'Komet', //
      'Erde', 'Mars', 'Saturn', 'Galaxie', 'Astronaut', 'Orbit',
    ],
  ),
  WordLevel(
    number: 5,
    theme: 'Schule',
    size: 13,
    words: [
      'Heft', 'Stift', 'Lineal', 'Tafel', 'Buch', 'Pause', //
      'Lehrer', 'Ranzen', 'Schere', 'Kleber', 'Ferien', 'Mathe',
    ],
  ),
  WordLevel(
    number: 6,
    theme: 'Fahrzeuge',
    size: 14,
    words: [
      'Auto', 'Bus', 'Zug', 'Fahrrad', 'Roller', 'Traktor', 'Flugzeug', //
      'Schiff', 'Boot', 'Lastwagen', 'Taxi', 'Bagger', 'Hubschrauber',
    ],
  ),
  WordLevel(
    number: 7,
    theme: 'Wetter',
    size: 15,
    words: [
      'Regen', 'Schnee', 'Wind', 'Nebel', 'Gewitter', 'Blitz', 'Donner', //
      'Wolke', 'Sonne', 'Hagel', 'Sturm', 'Frost', 'Regenbogen', 'Tau',
    ],
  ),
  WordLevel(
    number: 8,
    theme: 'Körper',
    size: 16,
    words: [
      'Kopf', 'Arm', 'Bein', 'Hand', 'Zahn', 'Nase', 'Mund', 'Auge', //
      'Ohr', 'Knie', 'Bauch', 'Rücken', 'Finger', 'Zehe', 'Schulter',
    ],
  ),
  WordLevel(
    number: 9,
    theme: 'Meer',
    size: 17,
    words: [
      'Wal', 'Hai', 'Delfin', 'Qualle', 'Krabbe', 'Muschel', 'Seestern', //
      'Welle', 'Strand', 'Insel', 'Koralle', 'Robbe', 'Pinguin', 'Möwe',
      'Anker', 'Tintenfisch',
    ],
  ),
  WordLevel(
    number: 10,
    theme: 'Musik',
    size: 18,
    words: [
      'Gitarre', 'Klavier', 'Trommel', 'Flöte', 'Geige', 'Trompete', //
      'Harfe', 'Cello', 'Tuba', 'Xylophon', 'Saxophon', 'Lied', 'Chor',
      'Note', 'Takt', 'Orgel',
    ],
  ),
  WordLevel(
    number: 11,
    theme: 'Garten',
    size: 19,
    words: [
      'Blume', 'Baum', 'Gras', 'Rose', 'Tulpe', 'Beet', 'Zaun', //
      'Schaufel', 'Rasen', 'Kürbis', 'Karotte', 'Tomate', 'Salat',
      'Biene', 'Schmetterling', 'Marienkäfer', 'Wurm', 'Schnecke',
    ],
  ),
  WordLevel(
    number: 12,
    theme: 'Sport',
    size: 20,
    words: [
      'Tennis', 'Schwimmen', 'Turnen', 'Reiten', 'Ski', 'Judo', //
      'Handball', 'Basketball', 'Tischtennis', 'Laufen', 'Springen',
      'Klettern', 'Rudern', 'Segeln', 'Tanzen', 'Boxen', 'Golf', 'Hockey',
      'Radfahren', 'Volleyball',
    ],
  ),
];
