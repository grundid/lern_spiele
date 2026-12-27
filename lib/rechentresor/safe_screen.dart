import 'dart:async';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'safe_game.dart';
import 'safe_levels.dart';
import 'safe_progress.dart';

const safeBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF1C2833), Color(0xFF3E5468)],
);

const _gold = Color(0xFFFFC107);
const _paper = Color(0xFFFFFDF5);
const _ink = Color(0xFF263238);
const _blueInk = Color(0xFF1565C0);
const _karo = Color(0xFFBBD5EC);
const _green = Color(0xFF43A047);

const _tabular = [FontFeature.tabularFigures()];

/// Farbe der Levelkarten.
Color _levelColor(SafeLevel level) => level.master
    ? const Color(0xFFB8860B)
    : HSVColor.fromAHSV(1, (200 + level.number * 19) % 360, 0.45, 0.6)
        .toColor();

/// Stellenwerte für die Kopfzeile: Einer, Zehner, Hunderter, Tausender …
const _placeNames = ['E', 'Z', 'H', 'T', 'ZT'];

// ===================================================================
// Levelauswahl
// ===================================================================

/// Rechentresor: Levelauswahl. Alle Level sind offen.
class SafeLevelScreen extends StatelessWidget {
  const SafeLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final SafeProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: safeBackground),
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
    final count = safeLevels.length;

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
                'Rechentresor',
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Dreh die Zahlenräder und knack den Tresor – '
                'schriftlich addieren!',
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
                      for (final level in safeLevels)
                        _LevelCard(
                          level: level,
                          width: cardW,
                          height: cardH,
                          stars: progress.starsFor(level.number),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SafeGameScreen(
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

  final SafeLevel level;
  final double width;
  final double height;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = min(width, height) / 100;
    final radius = BorderRadius.circular(u * 14);
    final digitStyle = TextStyle(
      fontSize: u * 13,
      height: 1.05,
      fontWeight: FontWeight.w900,
      color: Colors.white,
      fontFeatures: _tabular,
    );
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
                  height: u * 46,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: level.master
                        ? Icon(Icons.emoji_events_rounded,
                            size: u * 40, color: Colors.white)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (var i = 0; i < level.example.length; i++)
                                Text(
                                  '${i == 0 ? '' : '+ '}${level.example[i]}',
                                  style: digitStyle,
                                ),
                            ],
                          ),
                  ),
                ),
                Text(
                  level.master ? 'Master' : 'Level ${level.number}',
                  style: TextStyle(
                    fontSize: u * 11,
                    fontWeight:
                        level.master ? FontWeight.w900 : FontWeight.normal,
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
// Rechenblatt
// ===================================================================

/// Lage der Kästchen auf dem Rechenblatt. Alles liegt auf dem Karoraster:
/// ein Kästchen pro Ziffer. Von oben nach unten: Kopfzeile mit den
/// Stellenwerten, die Zahlen, die Überträge, die Zahlenräder (drei Kästchen
/// hoch), der Strich auf einer Gitterlinie und das Ergebnis. Spalte 0 sind
/// die Einer (ganz rechts); links davon ist eine Spalte frei für das
/// Pluszeichen und die vorderste Ergebnisziffer.
class SafeSheet {
  SafeSheet(this.size, {required this.rows, required this.columns}) {
    final unitsH = 2 * _pad + _headH + rows + _carryH + _wheelH + 1;
    final unitsW = columns + 1 + 2 * _pad;
    cell = min(size.width / unitsW, size.height / unitsH);
    final w = unitsW * cell;
    final h = unitsH * cell;
    paper = Rect.fromLTWH((size.width - w) / 2, (size.height - h) / 2, w, h);
    right = paper.right - _pad * cell;
    top = paper.top + _pad * cell;
  }

  /// Rand ringsum: ein halbes Kästchen.
  static const _pad = 0.5;
  static const _headH = 1;
  static const _carryH = 1;
  static const _wheelH = 3;

  final Size size;
  final int rows;
  final int columns;

  /// Größe eines Kästchens.
  late final double cell;
  late final Rect paper;
  late final double right;
  late final double top;

  double colLeft(int col) => right - (col + 1) * cell;

  Rect _box(int col, num row, [num height = 1]) =>
      Rect.fromLTWH(colLeft(col), top + row * cell, cell, height * cell);

  Rect head(int col) => _box(col, 0);

  Rect digit(int row, int col) => _box(col, _headH + row);

  Rect carry(int col) => _box(col, _headH + rows);

  Rect wheel(int col) => _box(col, _headH + rows + _carryH, _wheelH);

  double get lineY => top + (_headH + rows + _carryH + _wheelH) * cell;

  Rect result(int col) => _box(col, _headH + rows + _carryH + _wheelH);

  /// Ganze Spalte von der Kopfzeile bis zum Ergebnis.
  Rect column(int col) =>
      Rect.fromLTRB(colLeft(col), top, colLeft(col) + cell, result(col).bottom);
}

// ===================================================================
// Spiel
// ===================================================================

class SafeGameScreen extends StatefulWidget {
  const SafeGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
    this.seed,
  });

  final SafeLevel level;
  final SafeProgress progress;
  final SoundService sound;

  /// Für Tests: feste Zufallszahlen.
  final int? seed;

  @override
  State<SafeGameScreen> createState() => _SafeGameScreenState();
}

class _SafeGameScreenState extends State<SafeGameScreen>
    with SingleTickerProviderStateMixin {
  late SafeGame _game;
  late List<FixedExtentScrollController> _wheels;
  late final AnimationController _fly;
  final List<Timer> _timers = [];

  /// Spalte, deren Ziffern gerade nach unten und zum Übertrag wandern.
  int? _flyCol;
  int _flyValue = 0;

  /// Zwischen zwei Aufgaben: „Tresor offen!“.
  bool _roundDone = false;
  bool _showFinished = false;

  @override
  void initState() {
    super.initState();
    _game = _newGame();
    _wheels = _newWheels();
    _fly = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _afterFly();
      });
    widget.sound.music(on: true);
  }

  @override
  void dispose() {
    _cancelTimers();
    _fly.dispose();
    for (final c in _wheels) {
      c.dispose();
    }
    widget.sound.music(on: false);
    super.dispose();
  }

  SafeGame _newGame() => SafeGame(
        level: widget.level,
        rng: widget.seed == null ? null : Random(widget.seed),
      );

  List<FixedExtentScrollController> _newWheels() =>
      [for (var i = 0; i < _game.columns; i++) FixedExtentScrollController()];

  void _resetWheels() {
    final old = _wheels;
    _wheels = _newWheels();
    // Erst nach dem nächsten Bild freigeben, wenn die alten Räder weg sind.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in old) {
        c.dispose();
      }
    });
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  bool get _busy => _flyCol != null || _roundDone || _game.finished;

  /// Ein Rad hat beim Drehen eine Raste weiter gedreht.
  void _ticked(int col) {
    if (col == _game.column && !_busy) widget.sound.play(Sfx.tick);
  }

  /// Ein Rad ist stehen geblieben.
  void _settled(int col) {
    if (col != _game.column || _busy) return;
    final value = _wheels[col].selectedItem % (_game.wheelMax + 1);
    final result = _game.settle(value);
    switch (result) {
      case SafeTry.ignored:
        return;
      case SafeTry.correct:
      case SafeTry.roundDone:
      case SafeTry.finished:
        widget.sound.play(Sfx.unlock);
        // Die Ziffern sind erst sichtbar, wenn sie losfliegen.
        _fly.value = 0;
        setState(() {
          _flyCol = col;
          _flyValue = value;
        });
        _timers.add(Timer(const Duration(milliseconds: 350), () {
          if (mounted) _fly.forward(from: 0);
        }));
    }
  }

  /// Die Ziffern sind angekommen.
  void _afterFly() {
    final sound = widget.sound;
    setState(() => _flyCol = null);
    if (_game.finished) {
      widget.progress.completeLevel(widget.level.number, _game.stars);
      sound.play(Sfx.star);
      _timers.add(Timer(const Duration(milliseconds: 1200), () {
        if (!mounted) return;
        setState(() => _showFinished = true);
        sound.music(on: false);
        sound.play(Sfx.levelDone);
        for (var i = 0; i < _game.stars; i++) {
          _timers.add(Timer(
            Duration(milliseconds: 1100 + i * 280),
            () => sound.play(Sfx.star),
          ));
        }
      }));
    } else if (_game.roundDone) {
      sound.play(Sfx.star);
      setState(() => _roundDone = true);
      _timers.add(Timer(const Duration(milliseconds: 2000), () {
        if (!mounted) return;
        setState(() {
          _roundDone = false;
          _game.nextRound();
          _resetWheels();
        });
      }));
    }
  }

  void _restart() {
    _cancelTimers();
    _fly.reset();
    setState(() {
      _game = _newGame();
      _resetWheels();
      _flyCol = null;
      _roundDone = false;
      _showFinished = false;
    });
    widget.sound.music(on: true);
  }

  void _nextLevel() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SafeGameScreen(
          level: safeLevels[widget.level.number],
          progress: widget.progress,
          sound: widget.sound,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: safeBackground),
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
                                _buildSheet(area.biggest, unit),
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
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSheet(Size size, double unit) {
    final game = _game;
    final sheet =
        SafeSheet(size, rows: game.numbers.length, columns: game.columns);
    final active = game.roundDone ? null : game.column;
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _SheetPainter(
              sheet: sheet,
              game: game,
              active: _busy ? null : active,
              hidden: _flyCol,
            ),
          ),
        ),
        for (var col = 0; col < game.columns; col++)
          Positioned.fromRect(
            rect: sheet.wheel(col).deflate(sheet.cell * 0.05),
            child: _buildWheel(col, sheet.cell),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _FlyPainter(
                sheet: sheet,
                animation: _fly,
                col: _flyCol,
                value: _flyValue,
                last: _flyCol != null && _flyCol == game.columns - 1,
              ),
            ),
          ),
        ),
        if (_roundDone)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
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
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_open_rounded,
                            size: unit * 7, color: _ink),
                        SizedBox(width: unit * 2),
                        Text(
                          'Tresor offen!',
                          style: TextStyle(
                            fontSize: unit * 6,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWheel(int col, double cell) {
    final game = _game;
    final isActive = col == game.column && !game.roundDone;
    final isDone = col < game.column;
    final enabled = isActive && !_busy;
    final clicked = col == _flyCol;
    final frame = clicked
        ? _gold
        : isDone
            ? _green
            : isActive
                ? const Color(0xFFFFB300)
                : const Color(0xFF78909C);
    final count = game.wheelMax + 1;
    final itemExtent = cell * 0.8;
    final radius = BorderRadius.circular(cell * 0.18);
    return IgnorePointer(
      ignoring: !enabled,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: isActive || isDone ? 1 : 0.4,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: frame, width: cell * 0.06),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF78909C),
                Color(0xFFF5F7F8),
                Color(0xFFF5F7F8),
                Color(0xFF78909C),
              ],
              stops: [0, 0.3, 0.7, 1],
            ),
            boxShadow: [
              if (isActive)
                BoxShadow(
                  color: frame.withValues(alpha: 0.6),
                  blurRadius: cell * 0.25,
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: NotificationListener<ScrollEndNotification>(
              onNotification: (_) {
                _settled(col);
                return false;
              },
              child: CupertinoPicker(
                key: ValueKey('wheel-${game.round}-$col'),
                scrollController: _wheels[col],
                itemExtent: itemExtent,
                looping: true,
                diameterRatio: 1.3,
                squeeze: 1.1,
                backgroundColor: Colors.transparent,
                onSelectedItemChanged: (_) => _ticked(col),
                selectionOverlay: Container(
                  decoration: BoxDecoration(
                    color: frame.withValues(alpha: 0.16),
                    border: Border.symmetric(
                      horizontal: BorderSide(
                        color: frame.withValues(alpha: 0.8),
                        width: cell * 0.03,
                      ),
                    ),
                  ),
                ),
                children: [
                  for (var v = 0; v < count; v++)
                    Center(
                      child: Text(
                        '$v',
                        style: TextStyle(
                          fontSize: cell * 0.48,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPanel(double unit) {
    final game = _game;
    final level = widget.level;
    final done = _roundDone || game.roundDone || game.finished;
    final tip = done ? '${game.numbers.join(' + ')} = ${game.sum}' : level.tip;
    final place =
        game.column < _placeNames.length ? _placeName(game.column) : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: unit * 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            level.master ? 'Master' : 'Level ${level.number}',
            maxLines: 1,
            style: TextStyle(
              fontSize: unit * 6,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
        SizedBox(height: unit * 3),
        Container(
          padding:
              EdgeInsets.symmetric(vertical: unit * 2, horizontal: unit * 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(unit * 4),
            border: Border.all(color: Colors.white24, width: unit * 0.4),
          ),
          child: Column(
            children: [
              Icon(
                done ? Icons.lock_open_rounded : Icons.lock_rounded,
                size: unit * 10,
                color: done ? _gold : Colors.white,
              ),
              SizedBox(height: unit),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  done ? 'Geknackt!' : 'Dreh das Rad bei den $place',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: unit * 4,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFE082),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: unit * 3),
        // Fortschritt: geknackte Tresore von allen Aufgaben des Levels.
        Builder(builder: (context) {
          final cracked = game.round + (done ? 1 : 0);
          return Column(
            children: [
              Text(
                'Tresor ${min(game.round + 1, level.rounds)} von ${level.rounds}',
                style: TextStyle(
                  fontSize: unit * 3.6,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: unit * 1.2),
              ClipRRect(
                borderRadius: BorderRadius.circular(unit),
                child: LinearProgressIndicator(
                  value: cracked / level.rounds,
                  minHeight: unit * 2,
                  color: _gold,
                  backgroundColor: Colors.white24,
                ),
              ),
            ],
          );
        }),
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
                color: Colors.white,
              ),
            ),
          ),
        ),
        SizedBox(height: unit * 2),
        FilledButton.tonalIcon(
          onPressed: _restart,
          icon: Icon(Icons.refresh_rounded, size: unit * 4.5),
          label: Text(
            'Neu',
            style: TextStyle(fontSize: unit * 3.2, fontWeight: FontWeight.bold),
          ),
          style: FilledButton.styleFrom(
            padding: EdgeInsets.symmetric(
              horizontal: unit * 1.5,
              vertical: unit * 1.8,
            ),
          ),
        ),
      ],
    );
  }

  static String _placeName(int col) => const [
        'Einern',
        'Zehnern',
        'Hundertern',
        'Tausendern',
        'Zehntausendern',
      ][col];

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

  Widget _buildFinished(double unit) {
    final hasNext = widget.level.number < safeLevels.length;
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
                'Alle Tresore geknackt!',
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
    {FontWeight weight = FontWeight.w800}) {
  return TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color,
        fontFeatures: _tabular,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
}

void _paintCentered(Canvas canvas, TextPainter tp, Offset center) =>
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));

/// Rechenblatt: kariertes Papier, Stellenwerte, die Zahlen, Überträge,
/// Strich und Ergebnis. Die aktive Spalte ist gelb hinterlegt.
class _SheetPainter extends CustomPainter {
  _SheetPainter({
    required this.sheet,
    required this.game,
    required this.active,
    required this.hidden,
  });

  final SafeSheet sheet;
  final SafeGame game;
  final int? active;

  /// Spalte, deren Ergebnisziffer und Übertrag gerade unterwegs sind.
  final int? hidden;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = sheet.cell;
    final paper = sheet.paper;
    canvas.drawRRect(
      RRect.fromRectAndRadius(paper, Radius.circular(cell * 0.25)),
      Paint()
        ..color = Colors.black38
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.15),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(paper, Radius.circular(cell * 0.25)),
      Paint()..color = _paper,
    );

    // Karos: ein Kästchen pro Ziffer, ausgerichtet an den Spalten.
    canvas.save();
    canvas.clipRRect(
        RRect.fromRectAndRadius(paper, Radius.circular(cell * 0.25)));
    final karo = Paint()
      ..color = _karo
      ..strokeWidth = max(1, cell * 0.015);
    for (var x = sheet.right; x > paper.left; x -= cell) {
      canvas.drawLine(Offset(x, paper.top), Offset(x, paper.bottom), karo);
    }
    for (var x = sheet.right + cell; x < paper.right; x += cell) {
      canvas.drawLine(Offset(x, paper.top), Offset(x, paper.bottom), karo);
    }
    for (var y = sheet.top; y < paper.bottom; y += cell) {
      canvas.drawLine(Offset(paper.left, y), Offset(paper.right, y), karo);
    }
    canvas.restore();

    // Aktive Spalte hervorheben.
    final a = active;
    if (a != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            sheet.column(a).deflate(cell * 0.03), Radius.circular(cell * 0.15)),
        Paint()..color = const Color(0x40FFC107),
      );
    }

    // Stellenwerte.
    for (var col = 0; col < game.columns && col < _placeNames.length; col++) {
      _paintCentered(
        canvas,
        _text(_placeNames[col], cell * 0.3,
            col == a ? const Color(0xFFE65100) : const Color(0xFF90A4AE),
            weight: FontWeight.w900),
        sheet.head(col).center,
      );
    }

    // Die Zahlen.
    for (var row = 0; row < game.numbers.length; row++) {
      for (var col = 0; col < game.columns; col++) {
        final d = game.digit(row, col);
        if (d == null) continue;
        _paintCentered(
          canvas,
          _text('$d', cell * 0.62, _ink,
              weight: col == a ? FontWeight.w900 : FontWeight.w700),
          sheet.digit(row, col).center,
        );
      }
      if (row > 0) {
        _paintCentered(
          canvas,
          _text('+', cell * 0.62, _ink),
          sheet.digit(row, game.columns).center,
        );
      }
    }

    // Überträge (klein).
    for (var col = 1; col < game.columns; col++) {
      final c = game.carries[col];
      if (c == null || c == 0 || col - 1 == hidden) continue;
      _paintCentered(
        canvas,
        _text('$c', cell * 0.4, _blueInk, weight: FontWeight.w900),
        sheet.carry(col).center,
      );
    }

    // Strich unter der Rechnung.
    final line = Paint()
      ..color = _ink
      ..strokeWidth = cell * 0.06
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(sheet.colLeft(game.columns) + cell * 0.1, sheet.lineY),
      Offset(sheet.right - cell * 0.1, sheet.lineY),
      line,
    );

    // Ergebnis.
    for (var col = 0; col <= game.columns; col++) {
      final d = game.result[col];
      if (d == null) continue;
      if (col == hidden) continue;
      if (hidden != null && col == hidden! + 1 && col == game.columns) {
        continue;
      }
      _paintCentered(
        canvas,
        _text('$d', cell * 0.62, _blueInk, weight: FontWeight.w900),
        sheet.result(col).center,
      );
    }
  }

  @override
  bool shouldRepaint(_SheetPainter old) => true;
}

/// Die Ziffern wandern vom Rad nach unten ins Ergebnis und als Übertrag in
/// die nächste Spalte.
class _FlyPainter extends CustomPainter {
  _FlyPainter({
    required this.sheet,
    required this.animation,
    required this.col,
    required this.value,
    required this.last,
  }) : super(repaint: animation);

  final SafeSheet sheet;
  final Animation<double> animation;
  final int? col;
  final int value;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    final c = col;
    // Vor dem Abflug (Wert 0) ist noch nichts zu sehen.
    if (c == null || animation.value == 0) return;
    final cell = sheet.cell;
    final t = Curves.easeInOutCubic.transform(animation.value);
    final from = sheet.wheel(c).center;

    // Einerziffer: nach unten ins Ergebnis.
    final onesTo = sheet.result(c).center;
    _paintCentered(
      canvas,
      _text('${value % 10}', cell * (0.5 + 0.12 * t), _blueInk,
          weight: FontWeight.w900),
      Offset.lerp(from, onesTo, t)!,
    );

    // Zehnerziffer: zum Übertrag (oder in der letzten Spalte ins Ergebnis).
    if (value >= 10) {
      final tensTo =
          last ? sheet.result(c + 1).center : sheet.carry(c + 1).center;
      final endSize = last ? 0.62 : 0.4;
      // Leicht nach oben gebogen, damit sie nicht über das Rad rutscht.
      final p =
          Offset.lerp(from, tensTo, t)! + Offset(0, -sin(pi * t) * cell * 0.4);
      _paintCentered(
        canvas,
        _text('${value ~/ 10}', cell * (0.5 + (endSize - 0.5) * t), _blueInk,
            weight: FontWeight.w900),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_FlyPainter old) => true;
}

// ===================================================================
// Bild fürs Hauptmenü
// ===================================================================

class SafeArt extends StatelessWidget {
  const SafeArt({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF243444),
      child: CustomPaint(painter: _ArtPainter(), size: Size.infinite),
    );
  }
}

class _ArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final cell = s * 0.2;
    final paper = Rect.fromCenter(
        center: size.center(Offset.zero),
        width: cell * 3.6,
        height: cell * 4.4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(paper, Radius.circular(cell * 0.25)),
      Paint()..color = _paper,
    );
    final right = paper.right - cell * 0.3;
    Offset at(int col, double row) => Offset(
        right - (col + 0.5) * cell, paper.top + cell * (0.3 + row + 0.5));
    const rows = ['38', '47'];
    for (var r = 0; r < rows.length; r++) {
      for (var i = 0; i < 2; i++) {
        _paintCentered(
            canvas, _text(rows[r][1 - i], cell * 0.62, _ink), at(i, r * 0.85));
      }
    }
    _paintCentered(canvas, _text('+', cell * 0.62, _ink), at(2, 0.85));
    // Ein Zahlenrad unter den Einern.
    final wheel = Rect.fromCenter(
        center: at(0, 2.05), width: cell * 0.9, height: cell * 1.15);
    canvas.drawRRect(
      RRect.fromRectAndRadius(wheel, Radius.circular(cell * 0.15)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF78909C), Color(0xFFF5F7F8), Color(0xFF78909C)],
        ).createShader(wheel),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(wheel, Radius.circular(cell * 0.15)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.06
        ..color = _gold,
    );
    _paintCentered(canvas, _text('15', cell * 0.45, _ink), wheel.center);
    _paintCentered(canvas, _text('1', cell * 0.35, _blueInk), at(1, 1.6));
    canvas.drawLine(
      Offset(right - 2.9 * cell, paper.bottom - cell * 1.05),
      Offset(right, paper.bottom - cell * 1.05),
      Paint()
        ..color = _ink
        ..strokeWidth = cell * 0.06,
    );
    _paintCentered(canvas, _text('5', cell * 0.62, _blueInk), at(0, 3.1));
  }

  @override
  bool shouldRepaint(_ArtPainter old) => false;
}
