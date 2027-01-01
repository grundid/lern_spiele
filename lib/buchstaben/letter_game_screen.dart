import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/level_finish.dart';
import 'letter_game.dart';
import 'letter_levels.dart';
import 'letter_progress.dart';

/// Hintergrund der Buchstabensuche (Menü und Spiel).
const letterBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF2B1B3D), Color(0xFF7A3B2E)],
);

/// Markierung gefundener Großbuchstaben.
const upperColor = Color(0xFFFFB74D);

/// Markierung gefundener Kleinbuchstaben.
const lowerColor = Color(0xFF4FC3F7);

/// Spielbildschirm der Buchstabensuche: links der gesuchte Buchstabe mit
/// Zählern, rechts das Buchstabenfeld.
class LetterGameScreen extends StatefulWidget {
  const LetterGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
  });

  final LetterLevel level;
  final LetterProgress progress;
  final SoundService sound;

  @override
  State<LetterGameScreen> createState() => _LetterGameScreenState();
}

class _LetterGameScreenState extends State<LetterGameScreen>
    with SingleTickerProviderStateMixin {
  late LetterGame _game;
  late final LevelFinish _finish;

  /// Zuletzt falsch angetipptes Feld (blinkt kurz rot).
  int? _wrong;
  Timer? _wrongTimer;

  LetterLevel get level => widget.level;

  @override
  void initState() {
    super.initState();
    _game = LetterGame(level);
    _finish = LevelFinish(widget.sound, vsync: this);
    widget.sound.music(on: true);
    _announce();
  }

  @override
  void dispose() {
    _wrongTimer?.cancel();
    _finish.dispose();
    _game.dispose();
    widget.sound.music(on: false);
    widget.sound.stopSpeaking();
    super.dispose();
  }

  void _announce() => widget.sound.say(
        'Finde alle großen und kleinen ${level.name}!',
        interrupt: true,
      );

  void _onTap(int i) {
    if (_game.isFinished) return _finish.skip();
    final sound = widget.sound;
    switch (_game.tap(i)) {
      // Der Name wird nur beim ersten gefundenen großen bzw. kleinen
      // Buchstaben gesprochen, danach gibt es nur den Ton.
      case LetterTap.upper:
        sound.play(Sfx.correct);
        if (_game.upperFound == 1) {
          sound.say('großes ${level.name}', interrupt: true);
        }
      case LetterTap.lower:
        sound.play(Sfx.correct);
        if (_game.lowerFound == 1) {
          sound.say('kleines ${level.name}', interrupt: true);
        }
      case LetterTap.wrong:
        sound.play(Sfx.wrong);
        final c = _game.grid[i];
        final big = c != c.toLowerCase();
        sound.say(
          'Das ist ein ${big ? 'großes' : 'kleines'} '
          '${letterNames[c.toLowerCase()]}.',
          interrupt: true,
        );
        _wrongTimer?.cancel();
        setState(() => _wrong = i);
        _wrongTimer = Timer(const Duration(milliseconds: 700), () {
          if (mounted) setState(() => _wrong = null);
        });
      case LetterTap.already:
        break;
    }
    if (_game.isFinished) _onFinished();
  }

  void _onFinished() {
    widget.progress.completeLevel(level.number, _game.stars);
    widget.sound.music(on: false);
    _finish.start();
  }

  void _restart() {
    setState(() {
      _game.dispose();
      _game = LetterGame(level);
      _wrong = null;
    });
    _finish.reset();
    widget.sound.music(on: true);
    _announce();
  }

  void _nextLevel() {
    final next = letterLevels.firstWhere((l) => l.number == level.number + 1);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LetterGameScreen(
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
        decoration: const BoxDecoration(gradient: letterBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([_game, _finish]),
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) => _buildLayout(c),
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
    final grid = _LetterGrid(
      game: _game,
      size: landscape ? min(h - 2 * pad, w * 0.6) : min(w - 2 * pad, h * 0.6),
      wrong: _wrong,
      finish: _finish,
      onTap: _onTap,
    );
    return Padding(
      padding: EdgeInsets.all(pad),
      child: landscape
          ? Row(
              // Zielbuchstabe links (Zurück-Knopf oben links), Feld rechts.
              children: [
                Expanded(child: _buildPanel(unit)),
                SizedBox(width: pad * 1.5),
                grid,
              ],
            )
          : Column(
              children: [
                Expanded(child: _buildPanel(unit)),
                SizedBox(height: pad),
                grid,
              ],
            ),
    );
  }

  Widget _buildPanel(double unit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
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
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Buchstabe ${level.upper}',
                  style: TextStyle(
                    fontSize: unit * 6,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: unit * 2),
        if (_finish.showResult)
          Expanded(child: _buildFinished())
        else
          ..._buildTarget(unit),
      ],
    );
  }

  /// Der gesuchte Buchstabe und wie viele davon schon gefunden sind.
  List<Widget> _buildTarget(double unit) => [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: GestureDetector(
              onTap: _announce,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BigLetter(
                      letter: level.upper, color: upperColor, unit: unit),
                  SizedBox(width: unit * 3),
                  _BigLetter(
                      letter: level.lower, color: lowerColor, unit: unit),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: unit * 2),
        _Counter(
          letter: level.upper,
          color: upperColor,
          found: _game.upperFound,
          total: _game.perCase,
          unit: unit,
        ),
        SizedBox(height: unit * 2),
        _Counter(
          letter: level.lower,
          color: lowerColor,
          found: _game.lowerFound,
          total: _game.perCase,
          unit: unit,
        ),
        SizedBox(height: unit * 3),
      ];

  Widget _buildFinished() {
    final hasNext = letterLevels.any((l) => l.number == level.number + 1);
    return FinishPanel(
      key: _finish.panelKey,
      title: 'Alle ${level.upper} und ${level.lower} gefunden!',
      award: FinishStars(stars: _game.stars, sound: widget.sound),
      note: _game.mistakes == 0
          ? 'Ganz ohne Fehler!'
          : 'Daneben getippt: ${_game.mistakes}',
      actions: [
        if (hasNext) (label: 'Nächster Buchstabe', onTap: _nextLevel),
        (label: 'Nochmal', onTap: _restart),
        (label: 'Zur Übersicht', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Großer Zielbuchstabe im Panel.
class _BigLetter extends StatelessWidget {
  const _BigLetter({
    required this.letter,
    required this.color,
    required this.unit,
  });

  final String letter;
  final Color color;
  final double unit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: unit * 30,
      height: unit * 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E7),
        borderRadius: BorderRadius.circular(unit * 5),
        border: Border.all(color: color, width: unit * 1.2),
      ),
      child: GrundLetter(
        letter,
        box: unit * 30,
        fontSize: unit * 20,
        color: const Color(0xFF263238),
      ),
    );
  }
}

/// Zähler „A: ●●●○○○“ für große bzw. kleine Buchstaben.
class _Counter extends StatelessWidget {
  const _Counter({
    required this.letter,
    required this.color,
    required this.found,
    required this.total,
    required this.unit,
  });

  final String letter;
  final Color color;
  final int found;
  final int total;
  final double unit;

  @override
  Widget build(BuildContext context) {
    final dot = unit * 3.3;
    return Row(
      children: [
        Container(
          width: unit * 9,
          height: unit * 9,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: GrundLetter(
            letter,
            box: unit * 9,
            fontSize: unit * 6.6,
            color: const Color(0xFF263238),
          ),
        ),
        SizedBox(width: unit * 2),
        Expanded(
          child: Wrap(
            spacing: unit * 0.9,
            runSpacing: unit * 0.9,
            children: [
              for (var i = 0; i < total; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < found ? color : Colors.white12,
                    border: Border.all(color: color, width: unit * 0.4),
                  ),
                ),
            ],
          ),
        ),
        Text(
          '$found / $total',
          style: TextStyle(
            fontSize: unit * 3.4,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

/// Das Buchstabenfeld. Jedes Feld lässt sich einzeln antippen.
class _LetterGrid extends StatelessWidget {
  const _LetterGrid({
    required this.game,
    required this.size,
    required this.wrong,
    required this.finish,
    required this.onTap,
  });

  final LetterGame game;
  final double size;
  final int? wrong;
  final LevelFinish finish;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final cell = size / max(game.rows, game.cols);
    return Container(
      width: cell * game.cols,
      height: cell * game.rows,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E7),
        borderRadius: BorderRadius.circular(cell * 0.4),
      ),
      child: Column(
        children: [
          for (var r = 0; r < game.rows; r++)
            Row(
              children: [
                for (var c = 0; c < game.cols; c++)
                  _cell(r * game.cols + c, cell),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(int i, double cell) {
    final found = game.found.contains(i);
    final Color? fill = found
        ? (game.isUpper(i) ? upperColor : lowerColor)
        : (i == wrong ? const Color(0xFFEF5350) : null);
    final letter = GrundLetter(
      game.grid[i],
      box: cell * 0.86,
      fontSize: cell * 0.68,
      color: const Color(0xFF263238),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => onTap(i),
      child: SizedBox(
        width: cell,
        height: cell,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: cell * 0.86,
            height: cell * 0.86,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill?.withValues(alpha: 0.85) ?? Colors.transparent,
            ),
            // Am Ende leuchten die gefundenen Buchstaben der Reihe nach auf.
            child: !found
                ? letter
                : AnimatedBuilder(
                    animation: finish.glow,
                    builder: (context, child) => Transform.scale(
                      scale: 1 + 0.45 * finish.glowOf(i, game.grid.length),
                      child: child,
                    ),
                    child: letter,
                  ),
          ),
        ),
      ),
    );
  }
}
