import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/level_finish.dart';
import 'animals.dart';
import 'tierdoku_game.dart';
import 'tierdoku_levels.dart';
import 'tierdoku_progress.dart';

/// Farben der Bereiche (Pastell, gut unterscheidbar).
const regionColors = [
  Color(0xFFFFADAD),
  Color(0xFFFFD6A5),
  Color(0xFFFDFFB6),
  Color(0xFFCAFFBF),
  Color(0xFF9BF6FF),
  Color(0xFFA0C4FF),
  Color(0xFFBDB2FF),
  Color(0xFFFFC6FF),
];

/// Hintergrund von TierDoku (Wiese bei Nacht).
const tierDokuBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF15322A), Color(0xFF2E6B4F)],
);

/// Spielbildschirm: Rätselfeld, Herzen, Regeln und Hilfe-Schalter.
class TierDokuGameScreen extends StatefulWidget {
  const TierDokuGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
  });

  final TierDokuLevel level;
  final TierDokuProgress progress;
  final SoundService sound;

  @override
  State<TierDokuGameScreen> createState() => _TierDokuGameScreenState();
}

class _TierDokuGameScreenState extends State<TierDokuGameScreen>
    with SingleTickerProviderStateMixin {
  late TierDokuGame _game;
  late final LevelFinish _finish;
  final List<Timer> _timers = [];

  Animal get _animal => widget.progress.animal;

  @override
  void initState() {
    super.initState();
    _game = _newGame();
    _finish = LevelFinish(widget.sound, vsync: this);
    widget.sound.music(on: true);
  }

  TierDokuGame _newGame() =>
      TierDokuGame(widget.level.puzzle, autoCross: widget.progress.autoCross);

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _finish.dispose();
    _game.dispose();
    widget.sound.music(on: false);
    super.dispose();
  }

  void _handle(TapResult result) {
    final sound = widget.sound;
    switch (result) {
      case TapResult.crossed:
      case TapResult.cleared:
        sound.play(Sfx.aim);
      case TapResult.placed:
        sound.play(Sfx.correct);
      case TapResult.mistake:
        sound.play(Sfx.wrong);
        _timers.add(
          Timer(const Duration(milliseconds: 700), _game.clearWrong),
        );
      case TapResult.failed:
        sound.play(Sfx.wrong);
        sound.music(on: false);
      case TapResult.solved:
        sound.play(Sfx.correct);
        sound.music(on: false);
        widget.progress.completeLevel(widget.level.number, _game.stars);
        _finish.start();
      case TapResult.ignored:
        break;
    }
  }

  void _restart() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _finish.reset();
    setState(() {
      _game.dispose();
      _game = _newGame();
    });
    widget.sound.music(on: true);
  }

  void _nextLevel() {
    final next = tierDokuLevels[widget.level.number];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TierDokuGameScreen(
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
        decoration: const BoxDecoration(gradient: tierDokuBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([_game, _finish]),
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) => Stack(
                children: [
                  _buildLayout(c),
                  if (_game.isFailed) _buildFailed(c),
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
      final boardSize = min(h - 2 * pad, w * 0.6);
      return Padding(
        padding: EdgeInsets.all(pad),
        child: Row(
          // Infos links (mit Zurück-Knopf oben links), Spielfeld rechts.
          children: [
            Expanded(child: _buildPanel(unit)),
            SizedBox(width: pad * 1.5),
            _buildBoard(boardSize),
          ],
        ),
      );
    }
    final boardSize = min(w - 2 * pad, h * 0.6);
    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          _buildHeader(unit),
          SizedBox(height: unit * 2),
          _buildBoard(boardSize),
          SizedBox(height: unit * 2),
          Expanded(child: _buildSide(unit)),
        ],
      ),
    );
  }

  Widget _buildBoard(double size) => _Board(
        game: _game,
        size: size,
        animal: _animal,
        finish: _finish,
        onResult: _handle,
      );

  /// Spielregeln, am Ende an derselben Stelle das Ergebnis.
  Widget _buildSide(double unit) => _finish.showResult
      ? _buildSolved()
      : SingleChildScrollView(child: _buildInfo(unit));

  Widget _buildPanel(double unit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(unit),
        SizedBox(height: unit * 3),
        Expanded(child: _buildSide(unit)),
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
          child: Text(
            'Level ${widget.level.number}',
            style: TextStyle(
              fontSize: unit * 6,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
        for (var i = 0; i < TierDokuGame.maxMistakes; i++)
          Icon(
            i < _game.hearts
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: const Color(0xFFFF5370),
            size: unit * 6,
          ),
      ],
    );
  }

  Widget _buildInfo(double unit) {
    final emoji = _animal.emoji;
    final text = TextStyle(fontSize: unit * 3.4, color: Colors.white);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$emoji ${_game.animalsPlaced} von ${_game.size}',
          style: TextStyle(
            fontSize: unit * 5,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        SizedBox(height: unit * 2),
        Text(
          'In jede Zeile, jede Spalte und jede Farbe gehört genau '
          'ein $emoji. Die Tiere dürfen sich nicht berühren – auch nicht '
          'schräg.',
          style: text,
        ),
        SizedBox(height: unit * 2),
        Text(
          'Tippen: ✕ · nochmal tippen: $emoji · lange drücken: ✕ weg',
          style: text.copyWith(color: Colors.white70),
        ),
        SizedBox(height: unit * 2),
        Row(
          children: [
            Switch(
              value: _game.autoCross,
              onChanged: (v) {
                widget.progress.autoCross = v;
                _game.setAutoCross(v);
              },
            ),
            SizedBox(width: unit),
            Expanded(
              child: Text(
                'Hilfe-Kreuze: Felder neben und hinter einem Tier '
                'automatisch ankreuzen',
                style: text,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _overlay(BoxConstraints c, String title, List<Widget> children) {
    final unit = min(c.maxWidth, c.maxHeight) / 100;
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black54,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: unit * 7,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: unit * 2),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(BoxConstraints c, String label, VoidCallback onTap) {
    final unit = min(c.maxWidth, c.maxHeight) / 100;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: unit),
      child: SizedBox(
        width: unit * 45,
        height: unit * 9,
        child: FilledButton(
          onPressed: onTap,
          child: Text(
            label,
            style: TextStyle(fontSize: unit * 3.6, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildSolved() {
    final hasNext = widget.level.number < tierDokuLevels.length;
    return FinishPanel(
      key: _finish.panelKey,
      title: 'Geschafft! ${_animal.emoji}',
      award: FinishStars(stars: _game.stars, sound: widget.sound),
      actions: [
        if (hasNext) (label: 'Nächstes Level', onTap: _nextLevel),
        (label: 'Nochmal', onTap: _restart),
        (label: 'Zur Übersicht', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _buildFailed(BoxConstraints c) {
    final unit = min(c.maxWidth, c.maxHeight) / 100;
    return _overlay(c, 'Oh nein!', [
      Text(
        'Keine Herzen mehr. Versuch es gleich nochmal!',
        style: TextStyle(fontSize: unit * 3.6, color: Colors.white),
      ),
      SizedBox(height: unit * 3),
      _button(c, 'Nochmal', _restart),
      _button(c, 'Zur Übersicht', () => Navigator.of(context).pop()),
    ]);
  }
}

/// Das Rätselfeld mit Antippen (Kreuz/Tier) und langem Drücken (Kreuz weg).
class _Board extends StatelessWidget {
  const _Board({
    required this.game,
    required this.size,
    required this.animal,
    required this.finish,
    required this.onResult,
  });

  final TierDokuGame game;
  final double size;
  final Animal animal;
  final LevelFinish finish;
  final void Function(TapResult) onResult;

  (int, int) _cell(Offset p) {
    final n = game.size;
    final cell = size / n;
    return (
      (p.dy / cell).floor().clamp(0, n - 1),
      (p.dx / cell).floor().clamp(0, n - 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapUp: (d) {
        if (game.isSolved) return finish.skip();
        final (r, c) = _cell(d.localPosition);
        onResult(game.tap(r, c));
      },
      onLongPressStart: (d) {
        final (r, c) = _cell(d.localPosition);
        onResult(game.clear(r, c));
      },
      child: CustomPaint(
        size: Size.square(size),
        painter: _BoardPainter(game, animal, finish),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.game, this.animal, this.finish)
      : super(repaint: finish.glow);

  final TierDokuGame game;
  final Animal animal;

  /// Am Ende hüpfen die Tiere Zeile für Zeile.
  final LevelFinish finish;

  static final Map<String, TextPainter> _emoji = {};

  @override
  void paint(Canvas canvas, Size size) {
    final n = game.size;
    final cell = size.width / n;
    final regions = game.puzzle.regions;
    final radius = Radius.circular(cell * 0.25);
    final outer = RRect.fromRectAndRadius(Offset.zero & size, radius);

    canvas.save();
    canvas.clipRRect(outer);

    // Farbflächen
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
        canvas.drawRect(
          rect,
          Paint()..color = regionColors[regions[r][c] % regionColors.length],
        );
      }
    }

    // Dünne Gitterlinien
    final thin = Paint()
      ..color = Colors.black.withValues(alpha: 0.15)
      ..strokeWidth = max(1, cell * 0.02);
    for (var i = 1; i < n; i++) {
      canvas.drawLine(Offset(i * cell, 0), Offset(i * cell, size.height), thin);
      canvas.drawLine(Offset(0, i * cell), Offset(size.width, i * cell), thin);
    }

    // Dicke Grenzen zwischen Bereichen
    final thick = Paint()
      ..color = const Color(0xFF263238)
      ..strokeWidth = max(2, cell * 0.07)
      ..strokeCap = StrokeCap.round;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (c + 1 < n && regions[r][c] != regions[r][c + 1]) {
          canvas.drawLine(
            Offset((c + 1) * cell, r * cell),
            Offset((c + 1) * cell, (r + 1) * cell),
            thick,
          );
        }
        if (r + 1 < n && regions[r][c] != regions[r + 1][c]) {
          canvas.drawLine(
            Offset(c * cell, (r + 1) * cell),
            Offset((c + 1) * cell, (r + 1) * cell),
            thick,
          );
        }
      }
    }

    // Inhalte: Kreuze, Tiere, Fehler
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final center = Offset((c + 0.5) * cell, (r + 0.5) * cell);
        final mark = game.marks[r][c];
        if (game.wrongCell == (r, c)) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell, r * cell, cell, cell),
            Paint()..color = const Color(0xFFFF1744).withValues(alpha: 0.55),
          );
          _drawEmoji(canvas, center, cell, opacity: 0.5);
        } else if (mark == CellMark.animal) {
          final hop = finish.glowOf(r, n);
          _drawEmoji(canvas, center - Offset(0, cell * 0.14 * hop), cell,
              scale: 1 + 0.15 * hop);
        } else if (game.showsCross(r, c)) {
          final own = mark == CellMark.cross;
          final d = cell * (own ? 0.16 : 0.12);
          final p = Paint()
            ..color = const Color(0xFF263238).withValues(alpha: own ? 0.8 : 0.3)
            ..strokeWidth = cell * (own ? 0.07 : 0.05)
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(center + Offset(-d, -d), center + Offset(d, d), p);
          canvas.drawLine(center + Offset(-d, d), center + Offset(d, -d), p);
        }
      }
    }
    canvas.restore();

    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFF263238)
        ..strokeWidth = max(3, cell * 0.1),
    );
  }

  void _drawEmoji(Canvas canvas, Offset center, double cell,
      {double opacity = 1, double scale = 1}) {
    final fontSize = cell * 0.62;
    final key = '${animal.emoji}@${fontSize.toStringAsFixed(1)}@$opacity';
    final tp = _emoji.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: animal.emoji,
          style: TextStyle(
            fontSize: fontSize,
            color: Colors.black.withValues(alpha: opacity),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(scale);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
