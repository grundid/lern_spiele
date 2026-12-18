/// Putzbot: Spielfeld, Befehle und die Bewegungsregeln des Roboters.
library;

/// Blickrichtung des Roboters in der isometrischen Ansicht.
///
/// x wächst nach rechts unten, y nach links unten:
/// [se] = rechts unten, [sw] = links unten, [nw] = links oben,
/// [ne] = rechts oben.
enum BotDir { se, sw, nw, ne }

extension BotDirX on BotDir {
  int get dx => const [1, 0, -1, 0][index];
  int get dy => const [0, 1, 0, -1][index];

  /// Aus Sicht des Roboters nach links gedreht.
  BotDir get turnedLeft => BotDir.values[(index + 3) % 4];

  /// Aus Sicht des Roboters nach rechts gedreht.
  BotDir get turnedRight => BotDir.values[(index + 1) % 4];
}

/// Die Befehle, aus denen der Spieler ein Programm baut.
enum BotCommand { forward, jump, turnLeft, turnRight, suck }

/// Müllsorten auf dem Spielfeld.
enum TrashKind { can, paper, banana, bottle }

/// Ein Feld auf dem Spielbrett.
typedef Cell = (int, int);

/// Ein Spielfeld: Feldhöhen, Müll und Startposition des Roboters.
class BotBoard {
  const BotBoard({
    required this.heights,
    this.trash = const {},
    this.startX = 0,
    this.startY = 0,
    this.startDir = BotDir.se,
  });

  /// Liest ein Spielfeld aus Textzeilen.
  ///
  /// [heights]: eine Zeile pro y, ein Zeichen pro x; Ziffern 1–9 sind die
  /// Höhe, `.` heißt „kein Feld“.
  /// [trash]: gleiche Form; `c` Dose, `p` Papier, `b` Bananenschale,
  /// `f` Flasche, alles andere ist sauber.
  factory BotBoard.parse({
    required List<String> heights,
    List<String> trash = const [],
    int startX = 0,
    int startY = 0,
    BotDir startDir = BotDir.se,
  }) {
    final h = <Cell, int>{};
    for (var y = 0; y < heights.length; y++) {
      for (var x = 0; x < heights[y].length; x++) {
        final v = int.tryParse(heights[y][x]);
        if (v != null && v > 0) h[(x, y)] = v;
      }
    }
    const kinds = {
      'c': TrashKind.can,
      'p': TrashKind.paper,
      'b': TrashKind.banana,
      'f': TrashKind.bottle,
    };
    final t = <Cell, TrashKind>{};
    for (var y = 0; y < trash.length; y++) {
      for (var x = 0; x < trash[y].length; x++) {
        final kind = kinds[trash[y][x]];
        if (kind != null && h.containsKey((x, y))) t[(x, y)] = kind;
      }
    }
    return BotBoard(
      heights: h,
      trash: t,
      startX: startX,
      startY: startY,
      startDir: startDir,
    );
  }

  final Map<Cell, int> heights;
  final Map<Cell, TrashKind> trash;
  final int startX;
  final int startY;
  final BotDir startDir;

  /// Höhe des Feldes, 0 wenn es dort kein Feld gibt.
  int heightAt(int x, int y) => heights[(x, y)] ?? 0;
}

/// Position und Blickrichtung des Roboters.
class BotPose {
  const BotPose(this.x, this.y, this.dir);

  final int x;
  final int y;
  final BotDir dir;

  @override
  bool operator ==(Object other) =>
      other is BotPose && other.x == x && other.y == y && other.dir == dir;

  @override
  int get hashCode => Object.hash(x, y, dir);

  @override
  String toString() => 'BotPose($x, $y, ${dir.name})';
}

/// Was beim Ausführen eines Befehls passiert ist.
enum StepKind {
  /// Ein Feld vorgefahren.
  move,

  /// Auf ein höheres oder tieferes Feld gesprungen.
  jump,

  /// Vorfahren ging nicht (Kante oder andere Höhe).
  bump,

  /// Springen ging nicht, der Roboter hüpft auf der Stelle.
  hop,

  /// Gedreht.
  turn,

  /// Müll eingesaugt.
  suck,

  /// Gesaugt, aber hier lag kein Müll.
  suckEmpty,
}

class BotStep {
  const BotStep(this.kind, this.from, this.to, {this.trash});

  final StepKind kind;
  final BotPose from;
  final BotPose to;

  /// Der eingesaugte Müll (nur bei [StepKind.suck]).
  final TrashKind? trash;
}

/// Der Zustand eines laufenden Spiels: wo der Roboter steht und welcher
/// Müll noch herumliegt.
class BotWorld {
  BotWorld(this.board)
      : pose = BotPose(board.startX, board.startY, board.startDir),
        trash = Map.of(board.trash);

  final BotBoard board;
  BotPose pose;
  final Map<Cell, TrashKind> trash;

  bool get clean => trash.isEmpty;

  /// Führt einen Befehl aus und beschreibt, was passiert ist.
  BotStep apply(BotCommand command) {
    final from = pose;
    final h = board.heightAt(from.x, from.y);
    final tx = from.x + from.dir.dx;
    final ty = from.y + from.dir.dy;
    final th = board.heightAt(tx, ty);
    final ahead = BotPose(tx, ty, from.dir);

    final step = switch (command) {
      BotCommand.forward => th > 0 && th == h
          ? BotStep(StepKind.move, from, ahead)
          : BotStep(StepKind.bump, from, from),
      BotCommand.jump => th > 0 && (th == h + 1 || th < h)
          ? BotStep(StepKind.jump, from, ahead)
          : BotStep(StepKind.hop, from, from),
      BotCommand.turnLeft => BotStep(
          StepKind.turn, from, BotPose(from.x, from.y, from.dir.turnedLeft)),
      BotCommand.turnRight => BotStep(
          StepKind.turn, from, BotPose(from.x, from.y, from.dir.turnedRight)),
      BotCommand.suck => _suck(from),
    };
    pose = step.to;
    return step;
  }

  BotStep _suck(BotPose at) {
    final kind = trash.remove((at.x, at.y));
    return kind == null
        ? BotStep(StepKind.suckEmpty, at, at)
        : BotStep(StepKind.suck, at, at, trash: kind);
  }
}
