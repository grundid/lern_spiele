/// Wie eine Übung gezählt wird.
enum Unit {
  reps,
  seconds,

  /// Erst die eine, dann die andere Seite.
  secondsPerSide,
}

/// Die Übungen fürs Zirkeltraining, alle ohne Geräte. Der Name (`squat` …)
/// steht in gespeicherten Plänen und QR-Codes und darf sich nicht ändern.
enum Exercise {
  jack(
    'Hampelmänner',
    Unit.reps,
    start: 15,
    pace: 1.3,
    hint: 'Spring in die Grätsche und klatsch über dem Kopf. '
        'Dann spring wieder zusammen.',
    easier: 'Mach einen Schritt zur Seite, statt zu springen.',
  ),
  squat(
    'Kniebeugen',
    Unit.reps,
    start: 10,
    pace: 2.8,
    hint: 'Setz dich nach hinten, als wäre da ein Stuhl. '
        'Die Füße bleiben ganz am Boden.',
    easier: 'Geh nur halb so tief.',
  ),
  pushup(
    'Liegestütze',
    Unit.reps,
    start: 5,
    pace: 3,
    hint: 'Die Hände sind unter den Schultern. Mach dich steif wie ein '
        'Brett, dann runter und wieder hoch.',
    easier: 'Stell die Knie auf den Boden.',
  ),
  knees(
    'Kniehebelauf',
    Unit.seconds,
    start: 20,
    pace: 1,
    hint: 'Lauf auf der Stelle und zieh die Knie hoch bis zum Bauch.',
    easier: 'Geh auf der Stelle, statt zu laufen.',
  ),
  windmill(
    'Windmühle',
    Unit.reps,
    start: 10,
    pace: 2.5,
    hint: 'Stell dich breit hin und streck die Arme zur Seite. Beug dich vor '
        'und tipp mit der rechten Hand an den linken Fuß. Dann hoch, und die '
        'andere Seite ist dran.',
    easier: 'Tipp nur bis zum Knie oder Schienbein.',
  ),
  lunge(
    'Ausfallschritte',
    Unit.reps,
    start: 10,
    pace: 2.8,
    hint: 'Mach einen großen Schritt nach vorn und geh tief. Dann zurück, '
        'und das andere Bein ist dran.',
    easier: 'Mach kleinere Schritte.',
  ),
  bug(
    'Käfer',
    Unit.reps,
    start: 10,
    pace: 2.8,
    hint: 'Leg dich auf den Rücken, Arme und Beine nach oben. Streck einen '
        'Arm und das andere Bein weg, dann wechseln.',
    easier: 'Streck nur die Beine, die Arme bleiben oben.',
  ),
  bridge(
    'Brücken',
    Unit.reps,
    start: 10,
    pace: 2.8,
    hint: 'Leg dich auf den Rücken und stell die Füße auf. Heb den Po hoch, '
        'bis dein Körper gerade ist.',
    easier: 'Heb den Po nur ein kleines Stück.',
  ),
  frog(
    'Froschsprünge',
    Unit.reps,
    start: 6,
    pace: 2.4,
    hint: 'Geh tief in die Hocke und spring hoch wie ein Frosch. '
        'Lande weich auf den Füßen.',
    easier: 'Mach dich hoch und lang, ohne zu springen.',
  ),
  flamingo(
    'Flamingo',
    Unit.secondsPerSide,
    start: 15,
    pace: 1,
    hint: 'Steh auf einem Bein und breite die Arme aus. '
        'Schau auf einen festen Punkt.',
    easier: 'Halt dich mit einer Hand an der Wand fest.',
  );

  const Exercise(
    this.label,
    this.unit, {
    required this.start,
    required this.pace,
    required this.hint,
    required this.easier,
  });

  final String label;
  final Unit unit;

  /// Vorschlag für die Anzahl oder die Sekunden.
  final int start;

  /// Ungefähre Sekunden je Wiederholung, für die Dauer des Plans.
  final double pace;

  /// So geht die Übung (wird vorgelesen).
  final String hint;
  final String easier;

  static Exercise? byName(Object? name) => values.asNameMap()[name];

  bool get timed => unit != Unit.reps;

  static const _reps = [
    3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 15, 16, 18, 20, 25, 30, 35, 40, //
    45, 50,
  ];
  static const _seconds = [10, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90, 120];

  /// Diese Mengen kann man einstellen.
  List<int> get amounts => timed ? _seconds : _reps;

  bool allows(int amount) => amounts.contains(amount);

  /// Die nächste größere oder kleinere Menge; null am Ende der Auswahl.
  int? more(int amount) => amounts.where((a) => a > amount).firstOrNull;
  int? less(int amount) => amounts.where((a) => a < amount).lastOrNull;

  /// Ungefähr zwei Drittel; null, wenn es nicht leichter geht.
  int? lighter(int amount) {
    final wish = amount * 2 / 3;
    return amounts.where((a) => a <= wish).lastOrNull ?? less(amount);
  }

  double secondsFor(int amount) =>
      amount * pace * (unit == Unit.secondsPerSide ? 2 : 1);

  /// Kurz für Kacheln, z. B. „10 ×“ oder „20 s“.
  String short(int amount) => switch (unit) {
        Unit.reps => '$amount ×',
        Unit.seconds => '$amount s',
        Unit.secondsPerSide => '2 × $amount s',
      };

  /// Zum Vorlesen, z. B. „10 Kniebeugen“.
  String spoken(int amount) => switch (unit) {
        Unit.reps => '$amount $label',
        Unit.seconds => '$amount Sekunden $label',
        Unit.secondsPerSide => '$label, $amount Sekunden auf jedem Bein',
      };
}
