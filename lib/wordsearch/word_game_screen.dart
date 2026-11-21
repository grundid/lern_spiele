import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import 'word_game.dart';
import 'word_levels.dart';
import 'word_progress.dart';
import 'word_puzzle.dart';

/// Farben für gefundene Wörter (der Reihe nach).
const wordColors = [
  Color(0xFFFF8A80),
  Color(0xFFFFD180),
  Color(0xFFFFF176),
  Color(0xFFB9F6CA),
  Color(0xFF80D8FF),
  Color(0xFFB388FF),
  Color(0xFFFF80AB),
  Color(0xFFA7FFEB),
];

/// Hintergrund der Wortsuche (Menü und Spiel).
const wordBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0B2440), Color(0xFF1E5A6E)],
);

/// Spielbildschirm der Wortsuche: Buchstabenfeld und Wortliste.
/// Wörter werden durch Wischen vom ersten zum letzten Buchstaben markiert –
/// oder durch Antippen von erstem und letztem Buchstaben.
class WordGameScreen extends StatefulWidget {
  const WordGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
  });

  final WordLevel level;
  final WordProgress progress;
  final SoundService sound;

  @override
  State<WordGameScreen> createState() => _WordGameScreenState();
}

class _WordGameScreenState extends State<WordGameScreen>
    with SingleTickerProviderStateMixin {
  late WordGame _game;
  late final AnimationController _pulse;
  final List<Timer> _timers = [];
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _game = WordGame(widget.level);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    widget.sound.music(on: true);
    _clock = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _game.tick(const Duration(seconds: 1)),
    );
  }

  @override
  void dispose() {
    _clock.cancel();
    for (final t in _timers) {
      t.cancel();
    }
    _pulse.dispose();
    _game.dispose();
    widget.sound.music(on: false);
    widget.sound.stopSpeaking();
    super.dispose();
  }

  void _onSelectionDone() {
    final cells = _game.selection;
    final result = _game.finishSelection();
    final sound = widget.sound;
    if (result != null) {
      sound.play(Sfx.correct);
      sound.say(result.placement.word, interrupt: true);
      if (_game.isFinished) _onFinished();
    } else if (cells.length > 1) {
      sound.play(Sfx.aim);
    }
  }

  void _onFinished() {
    widget.progress.completeLevel(widget.level.number, _game.stars);
    widget.sound.music(on: false);
    _timers.add(Timer(const Duration(milliseconds: 700), () {
      widget.sound.play(Sfx.levelDone);
      for (var i = 0; i < _game.stars; i++) {
        _timers.add(Timer(
          Duration(milliseconds: 1100 + i * 280),
          () => widget.sound.play(Sfx.star),
        ));
      }
    }));
  }

  void _hint() {
    final p = _game.hint();
    if (p == null) return;
    widget.sound.play(Sfx.aim);
    _pulse.repeat(reverse: true);
    _timers.add(Timer(const Duration(seconds: 4), () {
      _game.clearHint();
      _pulse.stop();
    }));
  }

  void _restart() {
    setState(() {
      _game.dispose();
      _game = WordGame(widget.level);
    });
    widget.sound.music(on: true);
  }

  void _nextLevel() {
    final next = wordLevels.firstWhere(
      (l) => l.number == widget.level.number + 1,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => WordGameScreen(
          level: next,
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
        decoration: const BoxDecoration(gradient: wordBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: _game,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) => Stack(
                children: [
                  _buildLayout(c),
                  if (_game.isFinished) _buildFinished(c),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BoxConstraints c) {
    final w = c.maxWidth;
    final h = c.maxHeight;
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    final landscape = w > h * 1.1;

    if (landscape) {
      final gridSize = min(h - 2 * pad, w * 0.6);
      return Padding(
        padding: EdgeInsets.all(pad),
        child: Row(
          // Wortliste links (mit Zurück-Knopf oben links), Feld rechts.
          children: [
            Expanded(child: _buildPanel(unit)),
            SizedBox(width: pad * 1.5),
            _WordGrid(
                game: _game,
                size: gridSize,
                pulse: _pulse,
                onDone: _onSelectionDone),
          ],
        ),
      );
    }
    final gridSize = min(w - 2 * pad, h * 0.6);
    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          _buildHeader(unit),
          SizedBox(height: unit * 2),
          _WordGrid(
              game: _game,
              size: gridSize,
              pulse: _pulse,
              onDone: _onSelectionDone),
          SizedBox(height: unit * 2),
          Expanded(child: _buildWordList(unit)),
          _buildHintButton(unit),
        ],
      ),
    );
  }

  Widget _buildPanel(double unit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(unit),
        SizedBox(height: unit * 3),
        Expanded(child: _buildWordList(unit)),
        SizedBox(height: unit * 2),
        _buildHintButton(unit),
      ],
    );
  }

  Widget _buildHeader(double unit) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Zur Übersicht',
          iconSize: unit * 6,
          color: Colors.white70,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        SizedBox(width: unit),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.level.theme,
                style: TextStyle(
                  fontSize: unit * 6,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                '${_game.found.length} von ${_game.puzzle.placements.length} '
                'Wörtern gefunden',
                style: TextStyle(fontSize: unit * 3, color: Colors.white70),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWordList(double unit) {
    final foundBy = {for (final f in _game.found) f.placement.word: f};
    return SingleChildScrollView(
      child: Wrap(
        spacing: unit * 1.5,
        runSpacing: unit * 1.5,
        children: [
          for (final p in _game.puzzle.placements)
            _WordChip(
              word: p.word,
              unit: unit,
              color: foundBy[p.word] == null
                  ? null
                  : wordColors[foundBy[p.word]!.colorIndex % wordColors.length],
            ),
        ],
      ),
    );
  }

  /// Der Tipp-Knopf erscheint erst nach einer Minute Suche ohne Erfolg;
  /// bis dahin bleibt sein Platz frei.
  Widget _buildHintButton(double unit) {
    final available = _game.hintAvailable;
    return SizedBox(
      height: unit * 9,
      child: IgnorePointer(
        ignoring: !available,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 400),
          opacity: available ? 1 : 0,
          child: FilledButton.icon(
            onPressed: available ? _hint : null,
            icon: Icon(Icons.lightbulb_rounded, size: unit * 4.5),
            label: Text(
              'Tipp',
              style:
                  TextStyle(fontSize: unit * 3.6, fontWeight: FontWeight.bold),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFFB300),
              foregroundColor: const Color(0xFF3E2723),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFinished(BoxConstraints c) {
    final unit = min(c.maxWidth, c.maxHeight) / 100;
    final hasNext = wordLevels.any((l) => l.number == widget.level.number + 1);
    Widget button(String label, VoidCallback onTap) => Padding(
          padding: EdgeInsets.symmetric(vertical: unit),
          child: SizedBox(
            width: unit * 45,
            height: unit * 9,
            child: FilledButton(
              onPressed: onTap,
              child: Text(
                label,
                style: TextStyle(
                    fontSize: unit * 3.6, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        );
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black54,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Alle Wörter gefunden!',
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
                _game.hintsUsed == 0
                    ? 'Ganz ohne Tipp!'
                    : 'Tipps benutzt: ${_game.hintsUsed}',
                style: TextStyle(fontSize: unit * 3.6, color: Colors.white),
              ),
              SizedBox(height: unit * 3),
              if (hasNext) button('Nächstes Level', _nextLevel),
              button('Nochmal', _restart),
              button('Zur Übersicht', () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }
}

class _WordChip extends StatelessWidget {
  const _WordChip({required this.word, required this.unit, this.color});

  final String word;
  final double unit;

  /// Farbe des gefundenen Worts, null = noch offen.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final found = color != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: EdgeInsets.symmetric(horizontal: unit * 2, vertical: unit * 0.8),
      decoration: BoxDecoration(
        color: color ?? Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(unit * 3),
      ),
      child: Text(
        word,
        style: TextStyle(
          fontSize: unit * 3.4,
          fontWeight: FontWeight.bold,
          color: found ? const Color(0xFF263238) : Colors.white,
          decoration: found ? TextDecoration.lineThrough : null,
          decorationThickness: 2.5,
        ),
      ),
    );
  }
}

/// Das Buchstabenfeld mit Markier-Gesten.
class _WordGrid extends StatefulWidget {
  const _WordGrid({
    required this.game,
    required this.size,
    required this.pulse,
    required this.onDone,
  });

  final WordGame game;
  final double size;
  final Animation<double> pulse;
  final VoidCallback onDone;

  @override
  State<_WordGrid> createState() => _WordGridState();
}

class _WordGridState extends State<_WordGrid> {
  /// Beim Antippen: erster Buchstabe, auf den zweiten Tipp wird gewartet.
  Cell? _tapAnchor;

  WordGame get game => widget.game;
  int get n => game.puzzle.size;
  double get cell => widget.size / n;

  Cell _cellAt(Offset p) => (
        row: (p.dy / cell).floor().clamp(0, n - 1),
        col: (p.dx / cell).floor().clamp(0, n - 1),
      );

  /// Rastet die Markierung auf die nächste der 8 Richtungen ein.
  Cell _snap(Cell start, Offset p) {
    final cx = (start.col + 0.5) * cell;
    final cy = (start.row + 0.5) * cell;
    final dx = p.dx - cx;
    final dy = p.dy - cy;
    if (dx * dx + dy * dy < cell * cell * 0.16) return start;
    const dirs = [
      (0, 1), (1, 1), (1, 0), (1, -1), //
      (0, -1), (-1, -1), (-1, 0), (-1, 1),
    ];
    final octant = ((atan2(dy, dx) / (pi / 4)).round() % 8 + 8) % 8;
    final (dr, dc) = dirs[octant];
    final unitLen = sqrt((dr * dr + dc * dc).toDouble()) * cell;
    final proj = (dx * dc + dy * dr) / sqrt((dr * dr + dc * dc).toDouble());
    var len = (proj / unitLen).round();
    // Im Feld bleiben.
    while (len > 0) {
      final r = start.row + dr * len;
      final c = start.col + dc * len;
      if (r >= 0 && r < n && c >= 0 && c < n) break;
      len--;
    }
    return (row: start.row + dr * len, col: start.col + dc * len);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (d) {
        _tapAnchor = null;
        game.startSelection(_cellAt(d.localPosition));
      },
      onPanUpdate: (d) {
        final start = game.selectStart;
        if (start != null) game.updateSelection(_snap(start, d.localPosition));
      },
      onPanEnd: (_) => widget.onDone(),
      onPanCancel: () {
        if (_tapAnchor == null) game.cancelSelection();
      },
      onTapUp: (d) {
        final c = _cellAt(d.localPosition);
        final anchor = _tapAnchor;
        if (anchor == null) {
          _tapAnchor = c;
          game.startSelection(c);
        } else if (anchor == c) {
          _tapAnchor = null;
          game.cancelSelection();
        } else if (WordPuzzle.line(anchor, c).length > 1) {
          _tapAnchor = null;
          game.updateSelection(c);
          widget.onDone();
        } else {
          // Nicht in einer Linie: neuer Anfang.
          _tapAnchor = c;
          game.startSelection(c);
        }
      },
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _GridPainter(game, widget.pulse),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.game, this.pulse)
      : super(repaint: Listenable.merge([game, pulse]));

  final WordGame game;
  final Animation<double> pulse;

  /// Gelayoutete Buchstaben, über Neuaufbauten hinweg wiederverwendet.
  static final Map<String, TextPainter> _letters = {};

  @override
  void paint(Canvas canvas, Size size) {
    final n = game.puzzle.size;
    final cell = size.width / n;
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.5)),
      Paint()..color = const Color(0xFFFFF8E7),
    );

    Offset center(Cell c) => Offset((c.col + 0.5) * cell, (c.row + 0.5) * cell);

    void capsule(List<Cell> cells, Color color) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = cell * 0.78
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(center(cells.first), center(cells.last), paint);
    }

    for (final f in game.found) {
      capsule(
        f.cells,
        wordColors[f.colorIndex % wordColors.length].withValues(alpha: 0.85),
      );
    }

    final hint = game.hintCell;
    if (hint != null) {
      canvas.drawCircle(
        center(hint),
        cell * (0.38 + 0.1 * pulse.value),
        Paint()..color = const Color(0xFFFFB300).withValues(alpha: 0.75),
      );
    }

    final sel = game.selection;
    if (sel.isNotEmpty) {
      capsule(sel, const Color(0xFF29B6F6).withValues(alpha: 0.55));
    }

    final fontSize = cell * 0.56;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final letter = game.puzzle.grid[r][c];
        final tp = _letters.putIfAbsent(
          '$letter@${fontSize.toStringAsFixed(1)}',
          () => TextPainter(
            text: TextSpan(
              text: letter,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF263238),
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout(),
        );
        tp.paint(
          canvas,
          center((row: r, col: c)) - Offset(tp.width / 2, tp.height / 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.game != game;
}
