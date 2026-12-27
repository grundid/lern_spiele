import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'hunt_game.dart';
import 'hunt_levels.dart';
import 'hunt_progress.dart';

const huntBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0F2D4A), Color(0xFF136F63)],
);

const _gold = Color(0xFFFFC107);
const _paper = Color(0xFFFFF8E7);
const _ink = Color(0xFF263238);

/// Farbe der Levelkarten.
Color _levelColor(HuntLevel level) => level.isMaster
    ? const Color(0xFFB8860B)
    : HSVColor.fromAHSV(1, (190 + level.number * 17) % 360, 0.55, 0.65)
        .toColor();

// ===================================================================
// Levelauswahl
// ===================================================================

/// Zahlenjagd: Levelauswahl. Alle Level sind offen.
class HuntLevelScreen extends StatelessWidget {
  const HuntLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final HuntProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: huntBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) => _buildLayout(context, c),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BuildContext context, BoxConstraints c) {
    final w = c.maxWidth;
    final h = c.maxHeight;
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    final gap = unit * 3;
    final titleSize = unit * 7.5;
    final subtitleSize = unit * 3;
    final headerHeight = titleSize * 1.25 + subtitleSize * 1.4 + unit * 3;
    final gridW = w - 2 * pad;
    final gridH = h - 2 * pad - headerHeight;
    final count = huntLevels.length;

    var bestCols = 5;
    var bestSize = 0.0;
    for (var cols = 2; cols <= count; cols++) {
      final rows = (count / cols).ceil();
      final size = min(
        (gridW - gap * (cols - 1)) / cols,
        (gridH - gap * (rows - 1)) / rows,
      );
      if (size > bestSize) {
        bestSize = size;
        bestCols = cols;
      }
    }
    final rows = (count / bestCols).ceil();
    final cardW =
        min((gridW - gap * (bestCols - 1)) / bestCols, bestSize * 1.3);
    final cardH = min((gridH - gap * (rows - 1)) / rows, bestSize * 1.1);

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            children: [
              Text(
                'Zahlenjagd',
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Spring von 0 aus über die Hundertertafel bis zur Zielzahl!',
                style: TextStyle(fontSize: subtitleSize, color: Colors.white70),
              ),
              SizedBox(height: unit * 3),
              Expanded(
                child: Center(
                  child: Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final level in huntLevels)
                        _LevelCard(
                          level: level,
                          width: cardW,
                          height: cardH,
                          stars: progress.starsFor(level.number),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => HuntGameScreen(
                                level: level,
                                progress: progress,
                                sound: sound,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: pad * 0.4,
          left: pad * 0.4,
          child: IconButton(
            tooltip: 'Zurück zu den Spielen',
            iconSize: unit * 6,
            color: Colors.white70,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        Positioned(
          top: pad * 0.4,
          right: pad * 0.4,
          child: AudioToggles(sound: sound, size: unit * 6),
        ),
      ],
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.width,
    required this.height,
    required this.stars,
    required this.onTap,
  });

  final HuntLevel level;
  final double width;
  final double height;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = min(width, height) / 100;
    final radius = BorderRadius.circular(u * 14);
    return Material(
      color: _levelColor(level),
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: height,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: u * 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: u * 42,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: level.isMaster
                        ? Icon(Icons.emoji_events_rounded,
                            size: u * 40, color: Colors.white)
                        : Text(
                            level.badge,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: u * 34,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
                Text(
                  level.isMaster ? 'Master' : 'Level ${level.number}',
                  style: TextStyle(
                    fontSize: u * 11,
                    fontWeight:
                        level.isMaster ? FontWeight.w900 : FontWeight.normal,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: u * 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Icon(
                        i < stars ? Icons.star : Icons.star_border,
                        color: Colors.amber,
                        size: u * 15,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ===================================================================
// Spielfeld
// ===================================================================

/// Lage der Hundertertafel im Feld: 10 × 10 Zahlen, links neben der 1 das
/// Startfeld 0.
class HuntBoard {
  HuntBoard(this.size) {
    // Ringsum etwas Platz für den Papierrand lassen.
    cell = min(
        size.width / (_columns + _margin), size.height / (10 + 2 * _margin));
    final left = (size.width - (_columns + _margin) * cell) / 2;
    origin = Offset(
      left + (1 + _startGap) * cell,
      (size.height - 10 * cell) / 2,
    );
  }

  static const _startGap = 0.3;
  static const _columns = 11 + _startGap;
  static const _margin = 0.15;

  final Size size;
  late final double cell;
  late final Offset origin;

  Rect get grid => origin & Size.square(cell * 10);

  /// Feld der Zahl [n] (0 = Startfeld).
  Rect rectOf(int n) {
    if (n == 0) {
      return Rect.fromLTWH(
          origin.dx - (1 + _startGap) * cell, origin.dy, cell, cell);
    }
    final row = (n - 1) ~/ 10;
    final col = (n - 1) % 10;
    return Rect.fromLTWH(
        origin.dx + col * cell, origin.dy + row * cell, cell, cell);
  }

  /// Zahl unter [p] (1–100) oder null.
  int? numberAt(Offset p) {
    final local = p - origin;
    if (local.dx < 0 || local.dy < 0) return null;
    final col = local.dx ~/ cell;
    final row = local.dy ~/ cell;
    if (col > 9 || row > 9) return null;
    return row * 10 + col + 1;
  }
}

class HuntGameScreen extends StatefulWidget {
  const HuntGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
    this.seed,
  });

  final HuntLevel level;
  final HuntProgress progress;
  final SoundService sound;

  /// Für Tests: feste Zufallszahlen.
  final int? seed;

  @override
  State<HuntGameScreen> createState() => _HuntGameScreenState();
}

class _HuntGameScreenState extends State<HuntGameScreen>
    with SingleTickerProviderStateMixin {
  late HuntGame _game;
  late final Ticker _ticker;
  double _time = 0;
  final List<Timer> _timers = [];

  /// Zeitpunkt, zu dem die aktuelle Zahl erreicht wurde.
  double _reachedAt = -10;

  /// Beginn der aktuellen Aufgabe (für den Timer-Strahl).
  double _taskStart = 0;

  /// Zuletzt falsch angetippte Zahl.
  int? _wrong;
  double _wrongAt = -10;

  /// Zwischen zwei Runden: „Ziel erreicht!“.
  bool _roundDone = false;

  @override
  void initState() {
    super.initState();
    _game = _newGame();
    _ticker = createTicker(_tick)..start();
    widget.sound.music(on: true);
  }

  @override
  void dispose() {
    _cancelTimers();
    _ticker.dispose();
    widget.sound.music(on: false);
    super.dispose();
  }

  HuntGame _newGame() => HuntGame(
        level: widget.level,
        rng: widget.seed == null ? null : Random(widget.seed),
      );

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _tick(Duration elapsed) {
    setState(() => _time = elapsed.inMicroseconds / 1e6);
    if (_timerRunning && _timeLeft <= 0) _onTimeout();
  }

  bool get _timerRunning => !_roundDone && !_game.finished && !_game.lost;

  /// Verbleibende Zeit der aktuellen Aufgabe in Sekunden.
  double get _timeLeft => widget.level.secondsPerTask - (_time - _taskStart);

  void _onTimeout() {
    if (_game.timeUp() != HuntTap.timeUp) return;
    widget.sound.music(on: false);
    widget.sound.play(Sfx.wrong);
    setState(() {});
  }

  void _down(PointerDownEvent e, HuntBoard board) {
    if (_roundDone || _game.finished || _game.lost) return;
    final n = board.numberAt(e.localPosition);
    if (n == null) return;
    final result = _game.tap(n);
    final sound = widget.sound;
    switch (result) {
      case HuntTap.ignored:
      case HuntTap.timeUp:
        return;
      case HuntTap.wrong:
        sound.play(Sfx.wrong);
        setState(() {
          _wrong = n;
          _wrongAt = _time;
        });
        return;
      case HuntTap.correct:
      case HuntTap.roundDone:
      case HuntTap.finished:
        sound.play(Sfx.correct);
        setState(() {
          _reachedAt = _time;
          _wrong = null;
        });
    }
    _afterStep(result);
  }

  /// Nach einem geschafften Schritt (richtig getippt oder Zeit um).
  void _afterStep(HuntTap result) {
    final sound = widget.sound;
    _taskStart = _time;
    if (result == HuntTap.roundDone) {
      setState(() => _roundDone = true);
      sound.play(Sfx.star);
      _timers.add(Timer(const Duration(milliseconds: 1800), () {
        if (!mounted) return;
        setState(() {
          _roundDone = false;
          _game.nextRound();
          _reachedAt = -10;
          _wrong = null;
          _taskStart = _time;
        });
      }));
    } else if (result == HuntTap.finished) {
      widget.progress.completeLevel(widget.level.number, _game.stars);
      _timers.add(Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        setState(() {});
        sound.music(on: false);
        sound.play(Sfx.levelDone);
        for (var i = 0; i < _game.stars; i++) {
          _timers.add(Timer(
            Duration(milliseconds: 1100 + i * 280),
            () => sound.play(Sfx.star),
          ));
        }
      }));
    }
  }

  void _restart() {
    _cancelTimers();
    setState(() {
      _game = _newGame();
      _roundDone = false;
      _wrong = null;
      _reachedAt = -10;
      _taskStart = _time;
    });
    widget.sound.music(on: true);
  }

  void _nextLevel() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => HuntGameScreen(
          level: huntLevels[widget.level.number],
          progress: widget.progress,
          sound: widget.sound,
        ),
      ),
    );
  }

  bool get _showFinished => _game.finished && _time - _reachedAt > 0.8;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: huntBackground),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              final unit = min(c.maxWidth, c.maxHeight) / 100;
              final panelW = min(c.maxWidth * 0.3, unit * 44);
              return Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.all(unit * 3),
                    child: Row(
                      children: [
                        SizedBox(width: panelW, child: _buildPanel(unit)),
                        SizedBox(width: unit * 3),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, area) =>
                                _buildBoard(area.biggest, unit),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: unit * 1.2,
                    left: unit * 1.2,
                    child: IconButton(
                      tooltip: 'Zur Übersicht',
                      iconSize: unit * 6,
                      color: Colors.white70,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                  if (_showFinished) _buildFinished(unit),
                  if (_game.lost) _buildLost(unit),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBoard(Size size, double unit) {
    final barHeight = unit * 3;
    final barGap = unit * 2.5;
    final board = HuntBoard(Size(size.width, size.height - barHeight - barGap));
    final game = _game;
    final barLeft = board.rectOf(0).left;
    final barTop = board.grid.bottom + board.cell * 0.12 + barGap * 0.6;
    final fraction = _timerRunning
        ? (_timeLeft / widget.level.secondsPerTask).clamp(0.0, 1.0)
        : 0.0;
    final barColor = fraction > 0.5
        ? const Color(0xFF66BB6A)
        : Color.lerp(
            const Color(0xFFE53935), const Color(0xFFFFC107), fraction * 2)!;
    return Listener(
      onPointerDown: (e) => _down(e, board),
      child: Stack(
        children: [
          // Timer-Strahl: läuft pro Aufgabe von voll nach leer.
          Positioned(
            left: barLeft,
            top: barTop,
            width: board.grid.right - barLeft,
            height: barHeight,
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(barHeight / 2),
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: Colors.white24),
                    ),
                    FractionallySizedBox(
                      widthFactor: fraction,
                      heightFactor: 1,
                      child: ColoredBox(color: barColor),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _BoardPainter(
                board: board,
                path: List.of(game.path),
                target: game.target,
                hint: game.showHint && !_roundDone ? game.expected : null,
                wrong: _wrong,
                wrongAge: _time - _wrongAt,
                popAge: _time - _reachedAt,
                time: _time,
              ),
            ),
          ),
          if (_roundDone)
            Positioned.fromRect(
              rect: board.grid,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: unit * 5, vertical: unit * 2.5),
                    decoration: BoxDecoration(
                      color: _gold,
                      borderRadius: BorderRadius.circular(unit * 4),
                      boxShadow: const [
                        BoxShadow(blurRadius: 16, color: Colors.black38),
                      ],
                    ),
                    child: Text(
                      'Ziel erreicht!',
                      style: TextStyle(
                        fontSize: unit * 6,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPanel(double unit) {
    final game = _game;
    final level = widget.level;
    final label = TextStyle(fontSize: unit * 3.2, color: Colors.white70);
    final done = _roundDone || game.finished;
    final tip = game.showHint && !done
        ? 'Das richtige Feld leuchtet grün.'
        : level.tip ?? 'Tippe die Zahl an, bei der du landest.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: unit * 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            level.isMaster ? 'Master' : 'Level ${level.number}',
            maxLines: 1,
            style: TextStyle(
              fontSize: unit * 6,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
        SizedBox(height: unit * 2),
        Row(
          children: [
            Text('Ziel', style: label),
            SizedBox(width: unit * 2),
            Container(
              padding: EdgeInsets.symmetric(
                  horizontal: unit * 2.5, vertical: unit * 0.6),
              decoration: BoxDecoration(
                color: _gold,
                borderRadius: BorderRadius.circular(unit * 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.flag_rounded, size: unit * 5, color: _ink),
                  SizedBox(width: unit),
                  Text(
                    '${game.target}',
                    style: TextStyle(
                      fontSize: unit * 6,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: unit * 3),
        // Die Aufgabe: groß die Zahl, die addiert wird.
        Container(
          padding: EdgeInsets.symmetric(vertical: unit * 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(unit * 4),
            border: Border.all(color: Colors.white24, width: unit * 0.4),
          ),
          child: Column(
            children: [
              Text(
                done ? '✓' : '+ ${game.addend}',
                style: TextStyle(
                  fontSize: unit * 13,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  done
                      ? '${game.target} erreicht!'
                      : '${game.position} + ${game.addend} = ?',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: unit * 4.5,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFE082),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: unit * 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < level.roundCount; i++)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: unit * 0.8),
                child: Icon(
                  i < game.round || (i == game.round && done)
                      ? Icons.flag_circle_rounded
                      : Icons.circle_outlined,
                  size: unit * 6,
                  color: i < game.round || (i == game.round && done)
                      ? _gold
                      : Colors.white38,
                ),
              ),
          ],
        ),
        SizedBox(height: unit * 2),
        Expanded(
          child: Center(
            child: Text(
              tip,
              textAlign: TextAlign.center,
              overflow: TextOverflow.fade,
              style: TextStyle(
                fontSize: unit * 3.2,
                fontWeight: FontWeight.bold,
                color: game.showHint && !done
                    ? const Color(0xFFA5D6A7)
                    : Colors.white,
              ),
            ),
          ),
        ),
        SizedBox(height: unit * 2),
        _panelButton(unit, Icons.refresh_rounded, 'Neu', _restart),
      ],
    );
  }

  Widget _panelButton(
          double unit, IconData icon, String text, VoidCallback onTap) =>
      FilledButton.tonalIcon(
        onPressed: onTap,
        icon: Icon(icon, size: unit * 4.5),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            maxLines: 1,
            style: TextStyle(fontSize: unit * 3.2, fontWeight: FontWeight.bold),
          ),
        ),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.symmetric(
            horizontal: unit * 1.5,
            vertical: unit * 1.8,
          ),
        ),
      );

  Widget _button(double unit, String label, VoidCallback onTap) => Padding(
        padding: EdgeInsets.symmetric(vertical: unit),
        child: SizedBox(
          width: unit * 45,
          height: unit * 9,
          child: FilledButton(
            onPressed: onTap,
            child: Text(
              label,
              style:
                  TextStyle(fontSize: unit * 3.6, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );

  Widget _buildLost(double unit) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black54,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.timer_off_rounded,
                  size: unit * 14, color: const Color(0xFFFFE082)),
              SizedBox(height: unit * 2),
              Text(
                'Die Zeit ist um!',
                style: TextStyle(
                  fontSize: unit * 7,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: unit),
              Text(
                'Versuch es gleich nochmal.',
                style: TextStyle(fontSize: unit * 3.6, color: Colors.white),
              ),
              SizedBox(height: unit * 3),
              _button(unit, 'Nochmal', _restart),
              _button(unit, 'Zur Übersicht', () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFinished(double unit) {
    final hasNext = widget.level.number < huntLevels.length;
    final errors = _game.errors;
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black54,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Geschafft!',
                style: TextStyle(
                  fontSize: unit * 7,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: unit * 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < _game.stars ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: unit * 10,
                    ),
                ],
              ),
              SizedBox(height: unit),
              Text(
                errors == 0
                    ? 'Alle Zielzahlen ohne Fehler erreicht!'
                    : errors == 1
                        ? 'Alle Zielzahlen erreicht – mit 1 Fehler.'
                        : 'Alle Zielzahlen erreicht – mit $errors Fehlern.',
                style: TextStyle(fontSize: unit * 3.6, color: Colors.white),
              ),
              SizedBox(height: unit * 3),
              if (hasNext) _button(unit, 'Nächstes Level', _nextLevel),
              _button(unit, 'Nochmal', _restart),
              _button(unit, 'Zur Übersicht', () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================================================================
// Zeichnen
// ===================================================================

TextPainter _text(String s, double size, Color color,
    {FontWeight weight = FontWeight.w700}) {
  return TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(fontSize: size, fontWeight: weight, color: color),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
}

void _paintCentered(Canvas canvas, TextPainter tp, Offset center) =>
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));

const _selected = Color(0xFF26A69A);
const _current = Color(0xFF00695C);
const _passed = Color(0xFFB2DFDB);

/// Hundertertafel: Zielzahl gelb, alle bisher erreichten Zahlen grün, die
/// Zahlen dazwischen hellgrün, die aktuelle Zahl dunkler umrandet. Die zuletzt erreichte Zahl ploppt kurz auf.
class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.board,
    required this.path,
    required this.target,
    required this.hint,
    required this.wrong,
    required this.wrongAge,
    required this.popAge,
    required this.time,
  });

  final HuntBoard board;
  final List<int> path;
  final int target;
  final int? hint;
  final int? wrong;
  final double wrongAge;

  /// Sekunden, seit die aktuelle Zahl erreicht wurde.
  final double popAge;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = board.cell;
    final grid = board.grid;
    final visited = path.toSet();
    final current = path.last;
    final fontSize = cell * 0.4;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
          grid.inflate(cell * 0.12), Radius.circular(cell * 0.25)),
      Paint()..color = _paper,
    );

    // Die aktuelle Zahl zuletzt zeichnen, damit sie beim Aufploppen oben
    // liegt.
    final order = [
      for (var n = 0; n <= 100; n++)
        if (n != current) n,
      current,
    ];
    for (final n in order) {
      final isStart = n == 0;
      final reached = visited.contains(n);
      var r = board.rectOf(n).deflate(cell * 0.05);
      if (n == current && popAge < 0.35) {
        final t = popAge / 0.35;
        r = Rect.fromCenter(
          center: r.center,
          width: r.width * (1 + 0.18 * sin(pi * t)),
          height: r.height * (1 + 0.18 * sin(pi * t)),
        );
      }
      final rr = RRect.fromRectAndRadius(
          r, Radius.circular(isStart ? r.width / 2 : cell * 0.12));
      // Zahlen zwischen den Sprüngen: schon überquert, aber nicht erreicht.
      final passed = !reached && n > 0 && n < current;
      final fill = reached
          ? _selected
          : passed
              ? _passed
              : n == target
                  ? _gold
                  : isStart
                      ? _passed
                      : Colors.white;
      canvas.drawRRect(rr, Paint()..color = fill);
      if (n == wrong && wrongAge < 1.2) {
        final a = (1 - wrongAge / 1.2).clamp(0.0, 1.0);
        canvas.drawRRect(
          rr,
          Paint()..color = const Color(0xFFE53935).withValues(alpha: a * 0.8),
        );
      }
      if (n == hint) {
        final pulse = 0.5 + 0.5 * sin(time * 6);
        canvas.drawRRect(
          rr,
          Paint()
            ..color =
                const Color(0xFF66BB6A).withValues(alpha: 0.35 + 0.4 * pulse),
        );
        canvas.drawRRect(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.08
            ..color = const Color(0xFF2E7D32),
        );
      }
      if (n == target) {
        canvas.drawRRect(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.07
            ..color = const Color(0xFFE65100),
        );
      } else if (n == current) {
        canvas.drawRRect(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.08
            ..color = _current,
        );
      }
      final bold = reached || n == target;
      _paintCentered(
        canvas,
        _text(
          '$n',
          fontSize * (r.width / (cell * 0.9)),
          reached
              ? Colors.white
              : n == target || isStart
                  ? _ink
                  : const Color(0xFF455A64),
          weight: bold ? FontWeight.w900 : FontWeight.w700,
        ),
        r.center,
      );
    }
    final start = board.rectOf(0);
    _paintCentered(
      canvas,
      _text('Start', cell * 0.2, Colors.white, weight: FontWeight.w800),
      start.bottomCenter + Offset(0, cell * 0.22),
    );
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}

// ===================================================================
// Bild fürs Hauptmenü
// ===================================================================

class HuntArt extends StatelessWidget {
  const HuntArt({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF12405A),
      child: CustomPaint(painter: _ArtPainter(), size: Size.infinite),
    );
  }
}

class _ArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final cell = s * 0.82 / 10;
    final origin =
        Offset((size.width - cell * 10) / 2, (size.height - cell * 10) / 2);
    Rect rectOf(int n) => Rect.fromLTWH(
          origin.dx + ((n - 1) % 10) * cell,
          origin.dy + ((n - 1) ~/ 10) * cell,
          cell,
          cell,
        );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          (origin & Size.square(cell * 10)).inflate(cell * 0.2),
          Radius.circular(cell * 0.4)),
      Paint()..color = _paper,
    );
    const path = [7, 19, 26, 38, 45];
    for (var n = 1; n <= 100; n++) {
      final fill = path.contains(n)
          ? _selected
          : n == 64
              ? _gold
              : Colors.white;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            rectOf(n).deflate(cell * 0.08), Radius.circular(cell * 0.15)),
        Paint()..color = fill,
      );
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => false;
}
