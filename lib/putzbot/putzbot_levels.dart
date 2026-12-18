import 'dart:math';

import 'package:flutter/material.dart';

import 'bot_model.dart';

/// Wie der Spieler den Roboter steuert.
enum PutzMode {
  /// Fernsteuerung: Jeder Knopf wirkt sofort.
  remote,

  /// Programm: erst Befehle sammeln, dann abspielen.
  program,
}

/// Ein Level: Spielfeld, erlaubte Befehle und was Putzbot dazu erklärt.
class PutzLevel {
  const PutzLevel({
    required this.world,
    required this.number,
    required this.title,
    required this.board,
    required this.solution,
    required this.tutor,
    this.commands = _basic,
    this.mode = PutzMode.program,
    this.capacity = 12,
  });

  static const _basic = [
    BotCommand.forward,
    BotCommand.turnLeft,
    BotCommand.turnRight,
    BotCommand.suck,
  ];

  /// Nummer der Welt und des Levels darin (beide ab 1).
  final int world;
  final int number;
  final String title;
  final BotBoard board;

  /// Eine kürzeste Lösung. Ihre Länge ist die Vorgabe für drei Sterne;
  /// ein Test prüft, dass sie das Feld wirklich sauber macht.
  final List<BotCommand> solution;

  /// Was Putzbot zu Beginn erklärt.
  final List<String> tutor;

  /// Befehle in der Befehlsleiste.
  final List<BotCommand> commands;
  final PutzMode mode;

  /// Plätze im Programm.
  final int capacity;

  /// Eindeutiger Schlüssel zum Speichern, z. B. „1-3“.
  String get id => '$world-$number';

  /// Befehle für drei Sterne.
  int get par => solution.length;

  /// Sterne für einen geschafften Durchlauf mit [used] Befehlen.
  ///
  /// Programm: so kurz wie die Musterlösung = 3, bis zu 2 mehr = 2.
  /// Fernsteuerung: genau so viele Knöpfe = 3, bis zu 4 mehr = 2.
  int starsFor(int used) {
    final extra = used - par;
    if (extra <= 0) return 3;
    return extra <= (mode == PutzMode.remote ? 4 : 2) ? 2 : 1;
  }
}

/// Eine Welt mit einem Programmier-Konzept.
class PutzWorld {
  const PutzWorld({
    required this.number,
    required this.title,
    required this.concept,
    required this.color,
    this.levels = const [],
  });

  final int number;
  final String title;

  /// Was man in dieser Welt lernt (kurz).
  final String concept;
  final Color color;

  /// Leer = Welt ist geplant, aber noch nicht gebaut.
  final List<PutzLevel> levels;

  bool get available => levels.isNotEmpty;
}

const _f = BotCommand.forward;
const _j = BotCommand.jump;
const _l = BotCommand.turnLeft;
const _r = BotCommand.turnRight;
const _s = BotCommand.suck;

const _withJump = [_f, _j, _l, _r, _s];

// ---------------------------------------------------------------------------
// Welt 1 – Fernsteuerung
// ---------------------------------------------------------------------------

/// Befehle aus Buchstaben: F vor, J hüpfen, L links, R rechts, S saugen.
List<BotCommand> _p(String s) => [
      for (final c in s.split(''))
        switch (c) {
          'F' => _f,
          'J' => _j,
          'L' => _l,
          'R' => _r,
          _ => _s,
        },
    ];

/// Ein Level der Fernsteuerung.
PutzLevel _remote(
  int number,
  String title, {
  required List<String> heights,
  required List<String> trash,
  required String solution,
  required List<String> tutor,
  int x = 0,
  int y = 0,
  BotDir dir = BotDir.se,
  bool jump = false,
}) =>
    PutzLevel(
      world: 1,
      number: number,
      title: title,
      mode: PutzMode.remote,
      commands: jump ? _withJump : PutzLevel._basic,
      board: BotBoard.parse(
        heights: heights,
        trash: trash,
        startX: x,
        startY: y,
        startDir: dir,
      ),
      solution: _p(solution),
      tutor: tutor,
    );

final _world1 = [
  // Vor und Saugen.
  _remote(
    1,
    'Geradeaus',
    heights: ['1111'],
    trash: ['...c'],
    solution: 'FFFS',
    tutor: [
      'Hallo! Ich bin Putzbot. Hilfst du mir, den Park sauber zu machen?',
      'Ich mache sofort, was du drückst. Mit „Vor“ fahre ich ein Feld '
          'weiter.',
      'Stehe ich auf dem Müll? Dann drück „Saugen“!',
    ],
  ),
  _remote(
    2,
    'Zwei Sachen',
    heights: ['11111'],
    trash: ['.p..c'],
    solution: 'FSFFFS',
    tutor: [
      'Hier liegt mehr Müll herum.',
      'Halte überall an, wo etwas liegt, und sauge es auf.',
    ],
  ),
  _remote(
    3,
    'Lange Bahn',
    heights: ['1111111'],
    trash: ['..b...c'],
    solution: 'FFSFFFFS',
    tutor: [
      'Eine lange Bahn! Zähl die Felder, bevor du losfährst.',
    ],
  ),
  // Rechts.
  _remote(
    4,
    'Um die Ecke',
    heights: ['111', '..1', '..1'],
    trash: ['...', '...', '..b'],
    solution: 'FFRFFS',
    tutor: [
      'Jetzt geht es um die Ecke! Mit „Rechts“ drehe ich mich nach rechts.',
      'Aber Achtung: Es ist mein Rechts, nicht deins! Stell dir vor, du '
          'stehst an meiner Stelle.',
    ],
  ),
  _remote(
    5,
    'Ich schau dich an',
    heights: ['...1', '...1', '1111'],
    trash: ['....', '....', 'b..c'],
    x: 3,
    dir: BotDir.sw,
    solution: 'FFSRFFFS',
    tutor: [
      'Jetzt schaue ich zu dir.',
      'Wenn ich mich nach rechts drehe, geht es auf deiner Seite nach '
          'links! Heb mal deine rechte Hand und dreh dich so wie ich.',
    ],
  ),
  _remote(
    6,
    'Zweimal rechts',
    heights: ['111', '..1', '111'],
    trash: ['...', '..p', 'c..'],
    solution: 'FFRFSFRFFS',
    tutor: [
      'Hier muss ich zweimal nach rechts abbiegen.',
      'Schau vor jeder Ecke, wohin ich gerade schaue.',
    ],
  ),
  // Links.
  _remote(
    7,
    'Von hinten',
    heights: ['111', '..1', '..1'],
    trash: ['c.p', '...', '...'],
    x: 2,
    y: 2,
    dir: BotDir.ne,
    solution: 'FFSLFFS',
    tutor: [
      'Jetzt lernst du „Links“.',
      'Ich drehe dir den Rücken zu. Dann ist mein Links auch dein Links!',
    ],
  ),
  _remote(
    8,
    'Andersrum',
    heights: ['1..', '1..', '111'],
    trash: ['...', '...', 'c.f'],
    dir: BotDir.sw,
    solution: 'FFSLFFS',
    tutor: [
      'Jetzt schaue ich wieder zu dir.',
      'Wohin geht mein Links? Dreh dich wie ich, dann merkst du es.',
    ],
  ),
  _remote(
    9,
    'Zweimal links',
    heights: ['111', '1..', '111'],
    trash: ['...', 'b..', '..c'],
    x: 2,
    dir: BotDir.nw,
    solution: 'FFLFSFLFFS',
    tutor: [
      'Diesmal biege ich zweimal nach links ab.',
    ],
  ),
  // Links und rechts gemischt.
  _remote(
    10,
    'Schlange',
    heights: ['11..', '.11.', '..11'],
    trash: ['....', '.p..', '...c'],
    solution: 'FRFLSFRFLFS',
    tutor: [
      'Eine Schlange! Mal geht es links, mal rechts.',
      'Fahr den Weg vorher mit dem Finger ab.',
    ],
  ),
  _remote(
    11,
    'Großer Platz',
    heights: ['11111', '11111', '11111', '11111', '11111'],
    trash: ['..c..', '.....', '.....', '..b.p', '.....'],
    solution: 'FFRSFFFLSFFS',
    tutor: [
      'Ein großer Platz! Hier gibt es viele Wege.',
      'Findest du den kürzesten? Dann bekommst du drei Sterne.',
    ],
  ),
  _remote(
    12,
    'Im Garten',
    heights: ['11111', '1.1.1', '11111', '1.1.1', '11111'],
    trash: ['....c', '.....', '..b..', '.....', 'f....'],
    solution: 'FFFFRSFFRFFSFFLFFS',
    tutor: [
      'Im Garten sind Löcher in der Wiese. Da kann ich nicht hinfahren.',
      'Plane deinen Weg um die Löcher herum.',
    ],
  ),
  // Hüpfen.
  _remote(
    13,
    'Stufen',
    heights: ['1123'],
    trash: ['..cp'],
    jump: true,
    solution: 'FJSJS',
    tutor: [
      'Siehst du die Stufen? Mit „Vor“ komme ich da nicht hoch.',
      'Mit „Hüpfen“ springe ich eine Stufe hoch – oder auch wieder runter!',
    ],
  ),
  _remote(
    14,
    'Hoch und runter',
    heights: ['1122111'],
    trash: ['...c..p'],
    jump: true,
    solution: 'FJFSJFFS',
    tutor: [
      'Erst hoch, dann wieder runter.',
      'Auch zum Runterkommen brauche ich „Hüpfen“.',
    ],
  ),
  _remote(
    15,
    'Hügel-Park',
    heights: ['12321', '1...1', '11111'],
    trash: ['..c..', '.....', '.p..b'],
    jump: true,
    solution: 'JJSJJRFFRSFFFS',
    tutor: [
      'Das große Finale: ein Park mit Hügel!',
      'Hier brauchst du alles: fahren, hüpfen, drehen und saugen.',
    ],
  ),
];

// ---------------------------------------------------------------------------
// Welt 2 – Erste Programme
// ---------------------------------------------------------------------------

/// Programmplätze: etwas Luft über der kürzesten Lösung, in ganzen Reihen
/// zu vier Plätzen.
int _capacityFor(int par) => max(8, ((par + 3) / 4).ceil() * 4);

/// Was Putzbot zu den bekannten Feldern aus Welt 1 sagt, wenn sie jetzt
/// vorher geplant werden.
const _replayTutor = [
  [
    'Jetzt wird es spannend: Ab jetzt planst du vorher!',
    'Tippe die Befehle der Reihe nach in mein Programm. Dann drück auf '
        'Start, und ich fahre alles ab.',
    'Falsch getippt? Tippe einen Befehl im Programm an, dann ist er weg.',
  ],
  [
    'Kennst du dieses Feld noch? Diesmal planst du den ganzen Weg vorher.',
  ],
  [
    'Zähl die Felder genau. Jedes „Vor“ ist ein Feld.',
  ],
  [
    'Wo muss ich mich drehen? Stell dir vor, du fährst den Weg selbst.',
  ],
  [
    'Achtung: Ich schaue zu dir. Mein Rechts ist auf deiner linken Seite.',
  ],
  [
    'Zwei Ecken! Fahr den Weg erst mit dem Finger ab, dann tippe die '
        'Befehle.',
  ],
  [
    'Ich drehe dir den Rücken zu. Dann ist mein Links auch dein Links.',
  ],
  [
    'Ich schaue zu dir. Wohin geht mein Links?',
  ],
  [
    'Zweimal links. Schau nach jedem Befehl, wohin ich gerade schaue.',
  ],
  [
    'Eine Schlange! Links und rechts wechseln sich ab.',
  ],
  [
    'Ein großer Platz. Plane den kürzesten Weg zu allen drei Sachen.',
  ],
  [
    'Im Garten sind Löcher. Plane deinen Weg drumherum.',
  ],
  [
    'Stufen! Hoch komme ich nur mit „Hüpfen“.',
  ],
  [
    'Erst hoch, dann runter. Auch runter geht es mit „Hüpfen“.',
  ],
  [
    'Der Hügel-Park! Hier brauchst du alles, was du kannst.',
  ],
];

/// Ein neues Programm-Level in Welt 2.
PutzLevel _program(
  int number,
  String title, {
  required List<String> heights,
  required List<String> trash,
  required String solution,
  required List<String> tutor,
  int x = 0,
  int y = 0,
  BotDir dir = BotDir.se,
  bool jump = false,
}) {
  final cmds = _p(solution);
  return PutzLevel(
    world: 2,
    number: number,
    title: title,
    commands: jump ? _withJump : PutzLevel._basic,
    capacity: _capacityFor(cmds.length),
    board: BotBoard.parse(
      heights: heights,
      trash: trash,
      startX: x,
      startY: y,
      startDir: dir,
    ),
    solution: cmds,
    tutor: tutor,
  );
}

final _world2 = [
  // 1–15: die Felder aus Welt 1, jetzt mit Programm.
  for (final (i, l) in _world1.indexed)
    PutzLevel(
      world: 2,
      number: i + 1,
      title: l.title,
      board: l.board,
      solution: l.solution,
      commands: l.commands,
      capacity: _capacityFor(l.par),
      tutor: _replayTutor[i],
    ),
  // 16–30: neue Felder, immer schwieriger.
  _program(
    16,
    'Abwärts',
    heights: ['311', '..1', '..1'],
    trash: ['.p.', '...', '..c'],
    jump: true,
    solution: 'JSFRFFS',
    tutor: [
      'Ab jetzt kommen neue Felder!',
      'Ich stehe ganz oben. Runter komme ich mit „Hüpfen“.',
    ],
  ),
  _program(
    17,
    'Zickzack',
    heights: ['11.', '.11', '..1'],
    trash: ['...', '.p.', '..b'],
    solution: 'FRFLSFRFS',
    tutor: [
      'Zickzack! Überleg dir genau, wann ich mich drehen muss.',
    ],
  ),
  _program(
    18,
    'Auf und ab',
    heights: ['1212121'],
    trash: ['.c.p..b'],
    jump: true,
    solution: 'JSJJSJJJS',
    tutor: [
      'Hoch, runter, hoch, runter! Wie oft muss ich hüpfen?',
    ],
  ),
  _program(
    19,
    'Kehrtwende',
    heights: ['11111'],
    trash: ['c...p'],
    x: 2,
    solution: 'FFSLLFFFFS',
    tutor: [
      'Müll an beiden Enden!',
      'Wenn ich mich zweimal drehe, schaue ich in die andere Richtung.',
    ],
  ),
  _program(
    20,
    'Rundweg',
    heights: ['111', '1.1', '111'],
    trash: ['..c', '...', 'p.b'],
    solution: 'FFRSFFRSFFS',
    tutor: [
      'Einmal im Kreis um das Loch herum.',
    ],
  ),
  _program(
    21,
    'Der Park',
    heights: ['1122', '1.12', '1111'],
    trash: ['..p.', '...b', '.c..'],
    jump: true,
    solution: 'FJSFRFSJRFFS',
    tutor: [
      'Hier musst du fahren, hüpfen und drehen.',
      'Nimm dir Zeit und plane Schritt für Schritt.',
    ],
  ),
  _program(
    22,
    'Berg',
    heights: ['121', '232', '121'],
    trash: ['c.p', '.b.', 'f..'],
    jump: true,
    solution: 'SJJRSJRJSJLJS',
    tutor: [
      'Ein Berg! Ganz oben liegt auch etwas.',
      'Tipp: Gleich am Anfang liegt schon Müll unter mir.',
    ],
  ),
  _program(
    23,
    'Turm',
    heights: ['1111', '1234', '1111'],
    trash: ['....', '...c', 'b..p'],
    jump: true,
    solution: 'FRJLJJRSJRSFFFS',
    tutor: [
      'Auf dem Turm liegt eine Dose. Wie komme ich hinauf?',
    ],
  ),
  _program(
    24,
    'Hochplateau',
    heights: ['11111', '12221', '12221', '11111'],
    trash: ['.....', '..c..', '...p.', 'b....'],
    jump: true,
    solution: 'FFRJLSFRFSJRFFFS',
    tutor: [
      'In der Mitte ist eine Ebene weiter oben.',
    ],
  ),
  _program(
    25,
    'Zwei Hügel',
    heights: ['1211121', '1.....1', '1111111'],
    trash: ['.c...p.', '.......', '...b...'],
    jump: true,
    solution: 'JSJFFJSJRFFRFFFS',
    tutor: [
      'Zwei Hügel und ein langer Rückweg.',
    ],
  ),
  _program(
    26,
    'Sackgasse',
    heights: ['1111', '1..1', '1..1'],
    trash: ['...p', 'c...', '...b'],
    x: 1,
    solution: 'FFRFFLLSFFLSFFFLFS',
    tutor: [
      'Achtung, Sackgassen! Manchmal muss ich umdrehen.',
    ],
  ),
  _program(
    27,
    'Gartenweg',
    heights: ['1111111', '1.1.1.1', '1111111'],
    trash: ['...c...', '.......', 'b.....p'],
    solution: 'FFFSFFFRFFRSFFFFFFS',
    tutor: [
      'Ein langer Gartenweg mit vielen Beeten.',
    ],
  ),
  _program(
    28,
    'Spirale',
    heights: ['11111', '....1', '111.1', '1...1', '11111'],
    trash: ['....c', '.....', 'p....', '.....', '..b..'],
    solution: 'FFFFRSFFFFRFFSFFRFFS',
    tutor: [
      'Eine Spirale! Immer rundherum bis zur Mitte.',
    ],
  ),
  _program(
    29,
    'Labyrinth',
    heights: ['1111', '...1', '1111', '1...', '1111'],
    trash: ['..c.', '....', 'p...', '....', '...b'],
    solution: 'FFSFRFFRFFFLSFFLFFFS',
    tutor: [
      'Ein Labyrinth! Folge dem Weg und vergiss keinen Müll.',
    ],
  ),
  _program(
    30,
    'Meisterstück',
    heights: ['1122211', '1.....1', '1112111'],
    trash: ['...c...', '.......', 'b..p..f'],
    jump: true,
    solution: 'FJFSFJFRFFRSFFJSJFFS',
    tutor: [
      'Das Meisterstück von Welt 2!',
      'Wenn du das schaffst, bist du ein echter Programmierer.',
    ],
  ),
];

/// Alle Welten. Welten ohne Level sind geplant und noch gesperrt.
final putzbotWorlds = [
  PutzWorld(
    number: 1,
    title: 'Fernsteuerung',
    concept: 'Befehle, links und rechts',
    color: const Color(0xFF42A5F5),
    levels: _world1,
  ),
  PutzWorld(
    number: 2,
    title: 'Erste Programme',
    concept: 'Erst planen, dann abspielen',
    color: const Color(0xFF26A69A),
    levels: _world2,
  ),
  const PutzWorld(
    number: 3,
    title: 'Fehlersuche',
    concept: 'Fehler finden und reparieren',
    color: Color(0xFFEF5350),
  ),
  const PutzWorld(
    number: 4,
    title: 'Schleifen',
    concept: 'Wiederholen statt abschreiben',
    color: Color(0xFFFFA726),
  ),
  const PutzWorld(
    number: 5,
    title: 'Bedingungen',
    concept: 'Wenn … dann …',
    color: Color(0xFFAB47BC),
  ),
  const PutzWorld(
    number: 6,
    title: 'Prozeduren',
    concept: 'Eigene Bausteine bauen',
    color: Color(0xFF5C6BC0),
  ),
  const PutzWorld(
    number: 7,
    title: 'Funktionen',
    concept: 'Bausteine mit Zahlen',
    color: Color(0xFF8D6E63),
  ),
  const PutzWorld(
    number: 8,
    title: 'Bibliotheken',
    concept: 'Bausteine sammeln und teilen',
    color: Color(0xFF78909C),
  ),
  const PutzWorld(
    number: 9,
    title: 'Sensoren',
    concept: 'Schauen und messen',
    color: Color(0xFF29B6F6),
  ),
  const PutzWorld(
    number: 10,
    title: 'Bilderkennung',
    concept: 'Lernen aus Beispielen',
    color: Color(0xFFEC407A),
  ),
  const PutzWorld(
    number: 11,
    title: 'KI-Agent',
    concept: 'Ziele statt Befehle',
    color: Color(0xFF263238),
  ),
];

/// Alle spielbaren Level in Reihenfolge.
List<PutzLevel> get putzbotLevels =>
    [for (final w in putzbotWorlds) ...w.levels];

/// Das Level nach [level] (auch in der nächsten Welt), sonst null.
PutzLevel? nextPutzLevel(PutzLevel level) {
  final all = putzbotLevels;
  final i = all.indexWhere((l) => l.id == level.id);
  return i >= 0 && i + 1 < all.length ? all[i + 1] : null;
}
