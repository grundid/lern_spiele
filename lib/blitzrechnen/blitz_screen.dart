import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'blitz_game.dart';
import 'blitz_levels.dart';
import 'blitz_progress.dart';

const blitzBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF1A1446), Color(0xFF4A148C)],
);

const _gold = Color(0xFFFFC107);
const _bolt = Color(0xFFFFD54F);
const _ink = Color(0xFF263238);
const _right = Color(0xFF43A047);
const _wrongRed = Color(0xFFE53935);

const _tabular = [FontFeature.tabularFigures()];

Color _levelColor(BlitzLevel level) => level.master
    ? const Color(0xFFB8860B)
    : HSVColor.fromAHSV(
        1,
        (level.big ? 300 : 250) + level.numberInSection * 9.0,
        0.5,
        0.62,
      ).toColor();

// ===================================================================
// Levelauswahl
// ===================================================================

/// Blitzrechnen: Levelauswahl in zwei Abschnitten. Alle Level sind offen.
class BlitzLevelScreen extends StatelessWidget {
  const BlitzLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final BlitzProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: blitzBackground),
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
    final gap = unit * 2.5;
    final titleSize = unit * 7.5;
    final subtitleSize = unit * 3;
    final sectionSize = unit * 4;
    final headerHeight = titleSize * 1.25 + subtitleSize * 1.4 + unit * 3;
    final areaH = h - 2 * pad - headerHeight - 2 * (sectionSize * 1.6);
    const perRow = 6;
    final cardW = min(
        (w - 2 * pad - gap * (perRow - 1)) / perRow, (areaH - gap) / 2 * 1.1);
    final cardH = min((areaH - gap) / 2, cardW * 1.05);

    Widget section(bool big) {
      final levels = blitzLevels.where((l) => l.big == big).toList();
      return Column(
        children: [
          Text(
            levels.first.section,
            style: TextStyle(
              fontSize: sectionSize,
              height: 1.6,
              fontWeight: FontWeight.w800,
              color: _bolt,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < levels.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                _LevelCard(
                  level: levels[i],
                  width: cardW,
                  height: cardH,
                  stars: progress.starsFor(levels[i].number),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BlitzGameScreen(
                        level: levels[i],
                        progress: progress,
                        sound: sound,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      );
    }

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            children: [
              Text(
                'Blitzrechnen',
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Alle 100 Aufgaben – so schnell du kannst!',
                style: TextStyle(fontSize: subtitleSize, color: Colors.white70),
              ),
              SizedBox(height: unit * 3),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    section(false),
                    SizedBox(height: gap),
                    section(true),
                  ],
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

  final BlitzLevel level;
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
            padding: EdgeInsets.symmetric(horizontal: u * 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: u * 40,
                  child: FittedBox(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          level.master
                              ? Icons.emoji_events_rounded
                              : Icons.bolt_rounded,
                          size: u * 30,
                          color: level.master ? Colors.white : _bolt,
                        ),
                        Text(
                          '${level.seconds} s',
                          style: TextStyle(
                            fontSize: u * 30,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    level.title,
                    style: TextStyle(
                      fontSize: u * 12,
                      fontWeight:
                          level.master ? FontWeight.w900 : FontWeight.normal,
                      color: Colors.white,
                    ),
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
// Spiel
// ===================================================================

/// Rückmeldung nach einer Antwort, solange sie zu sehen ist.
enum _Feedback { none, correct, wrong, timeUp }

class BlitzGameScreen extends StatefulWidget {
  const BlitzGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
    this.seed,
  });

  final BlitzLevel level;
  final BlitzProgress progress;
  final SoundService sound;

  /// Für Tests: feste Zufallszahlen.
  final int? seed;

  @override
  State<BlitzGameScreen> createState() => _BlitzGameScreenState();
}

class _BlitzGameScreenState extends State<BlitzGameScreen>
    with SingleTickerProviderStateMixin {
  late BlitzGame _game;
  late final Ticker _ticker;
  double _time = 0;
  double _taskStart = 0;
  final List<Timer> _timers = [];

  _Feedback _feedback = _Feedback.none;

  /// Die zuletzt angetippte Antwort (für die Färbung).
  int? _chosen;

  /// Die gebrauchte Zeit, sobald geantwortet wurde (bleibt kurz stehen).
  double? _frozen;
  bool _showFinished = false;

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

  BlitzGame _newGame() => BlitzGame(
        level: widget.level,
        rng: widget.seed == null ? null : Random(widget.seed),
      );

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  bool get _timerRunning => _feedback == _Feedback.none && !_game.finished;

  double get _timeLeft => widget.level.seconds - (_time - _taskStart);

  /// Gebrauchte Sekunden für die aktuelle Aufgabe.
  double get _elapsed => _timerRunning
      ? (_time - _taskStart).clamp(0.0, widget.level.seconds.toDouble())
      : _frozen ?? widget.level.seconds.toDouble();

  void _tick(Duration elapsed) {
    setState(() => _time = elapsed.inMicroseconds / 1e6);
    if (_timerRunning && _timeLeft <= 0) {
      _game.timeUp();
      _frozen = widget.level.seconds.toDouble();
      widget.sound.play(Sfx.wrong);
      _show(_Feedback.timeUp, null, const Duration(milliseconds: 1800));
    }
  }

  void _tap(int value) {
    if (!_timerRunning) return;
    final elapsed = _elapsed;
    final result = _game.answer(value);
    if (result != BlitzAnswer.ignored) _frozen = elapsed;
    switch (result) {
      case BlitzAnswer.ignored:
        return;
      case BlitzAnswer.wrong:
        widget.sound.play(Sfx.wrong);
        _show(_Feedback.wrong, value, const Duration(milliseconds: 1800));
      case BlitzAnswer.correct:
        widget.sound.play(Sfx.correct);
        _show(_Feedback.correct, value, const Duration(milliseconds: 1000));
      case BlitzAnswer.finished:
        widget.sound.play(Sfx.correct);
        setState(() {
          _feedback = _Feedback.correct;
          _chosen = value;
        });
        _finish();
    }
  }

  /// Rückmeldung zeigen, danach die nächste Aufgabe.
  void _show(_Feedback feedback, int? chosen, Duration duration) {
    setState(() {
      _feedback = feedback;
      _chosen = chosen;
    });
    _timers.add(Timer(duration, () {
      if (!mounted) return;
      setState(() {
        _game.next();
        _feedback = _Feedback.none;
        _chosen = null;
        _frozen = null;
        _taskStart = _time;
      });
    }));
  }

  void _finish() {
    final sound = widget.sound;
    widget.progress.completeLevel(widget.level.number, _game.stars);
    _timers.add(Timer(const Duration(milliseconds: 700), () {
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
  }

  void _restart() {
    _cancelTimers();
    setState(() {
      _game = _newGame();
      _feedback = _Feedback.none;
      _chosen = null;
      _frozen = null;
      _showFinished = false;
      _taskStart = _time;
    });
    widget.sound.music(on: true);
  }

  void _nextLevel() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => BlitzGameScreen(
          level: blitzLevels[widget.level.number],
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
        decoration: const BoxDecoration(gradient: blitzBackground),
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
                        SizedBox(width: unit * 4),
                        Expanded(child: _buildTask(unit)),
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

  Widget _buildPanel(double unit) {
    final game = _game;
    final level = widget.level;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: unit * 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            level.title,
            maxLines: 1,
            style: TextStyle(
              fontSize: unit * 6,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
        Text(
          level.section,
          style: TextStyle(fontSize: unit * 3.2, color: Colors.white70),
        ),
        SizedBox(height: unit * 3),
        Container(
          padding: EdgeInsets.all(unit * 2.5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(unit * 4),
            border: Border.all(color: Colors.white24, width: unit * 0.4),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.bolt_rounded, size: unit * 7, color: _bolt),
                  Text(
                    '${level.seconds} s',
                    style: TextStyle(
                      fontSize: unit * 6,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Text(
                'pro Aufgabe',
                style: TextStyle(fontSize: unit * 3, color: Colors.white70),
              ),
            ],
          ),
        ),
        SizedBox(height: unit * 4),
        Text(
          '${game.solved} / ${game.total}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: unit * 6,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            fontFeatures: _tabular,
          ),
        ),
        SizedBox(height: unit),
        ClipRRect(
          borderRadius: BorderRadius.circular(unit),
          child: LinearProgressIndicator(
            value: game.solved / game.total,
            minHeight: unit * 2,
            color: _gold,
            backgroundColor: Colors.white24,
          ),
        ),
        SizedBox(height: unit * 2),
        Text(
          game.errors == 0
              ? 'Noch kein Fehler'
              : game.errors == 1
                  ? '1 Fehler'
                  : '${game.errors} Fehler',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: unit * 3.2, color: Colors.white70),
        ),
        const Spacer(),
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

  Widget _buildTask(double unit) {
    final game = _game;
    final task = game.task;
    final missed =
        _feedback == _Feedback.wrong || _feedback == _Feedback.timeUp;
    final elapsed = _elapsed;
    final fraction = (1 - elapsed / widget.level.seconds).clamp(0.0, 1.0);
    final barColor = fraction > 0.5
        ? const Color(0xFF66BB6A)
        : Color.lerp(_wrongRed, _gold, fraction * 2)!;
    final timeColor = switch (_feedback) {
      _Feedback.none => Colors.white,
      _Feedback.correct => const Color(0xFF81C784),
      _Feedback.wrong || _Feedback.timeUp => const Color(0xFFEF9A9A),
    };
    return Column(
      children: [
        SizedBox(height: unit * 4),
        // Die Aufgabe; nach einem Fehler mit der Lösung.
        SizedBox(
          height: unit * 22,
          child: FittedBox(
            child: Text(
              missed ? '${task.label} = ${task.result}' : '${task.label} = ?',
              style: TextStyle(
                fontSize: unit * 18,
                fontWeight: FontWeight.w900,
                color: missed ? const Color(0xFFA5D6A7) : Colors.white,
                fontFeatures: _tabular,
              ),
            ),
          ),
        ),
        SizedBox(
          height: unit * 6,
          child: Center(
            child: Text(
              _feedback == _Feedback.timeUp
                  ? 'Die Zeit ist um – die Aufgabe kommt gleich nochmal.'
                  : _feedback == _Feedback.wrong
                      ? 'Merk sie dir – sie kommt gleich nochmal.'
                      : '',
              style: TextStyle(
                fontSize: unit * 3.4,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFFE082),
              ),
            ),
          ),
        ),
        SizedBox(height: unit * 1.5),
        Expanded(
          child: Column(
            children: [
              for (var row = 0; row < 2; row++) ...[
                if (row > 0) SizedBox(height: unit * 3),
                Expanded(
                  child: Row(
                    children: [
                      for (var col = 0; col < 2; col++) ...[
                        if (col > 0) SizedBox(width: unit * 3),
                        Expanded(
                          child:
                              _answerButton(game.options[row * 2 + col], unit),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: unit * 3),
        // Timer-Strahl mit der gebrauchten Zeit.
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(unit * 1.5),
                child: SizedBox(
                  height: unit * 3,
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
            SizedBox(
              width: unit * 24,
              child: Text(
                '${elapsed.toStringAsFixed(1).replaceAll('.', ',')} s',
                textAlign: TextAlign.right,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: unit * 5,
                  fontWeight: FontWeight.w900,
                  color: timeColor,
                  fontFeatures: _tabular,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _answerButton(int value, double unit) {
    final correct = value == _game.task.result;
    Color color = Colors.white;
    Color text = _ink;
    if (_feedback != _Feedback.none) {
      if (correct && (_feedback != _Feedback.correct || value == _chosen)) {
        color = _right;
        text = Colors.white;
      } else if (value == _chosen) {
        color = _wrongRed;
        text = Colors.white;
      } else {
        color = Colors.white38;
      }
    }
    final radius = BorderRadius.circular(unit * 4);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black26)],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: () => _tap(value),
          child: Center(
            child: Text(
              '$value',
              style: TextStyle(
                fontSize: unit * 11,
                fontWeight: FontWeight.w900,
                color: text,
                fontFeatures: _tabular,
              ),
            ),
          ),
        ),
      ),
    );
  }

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
    final hasNext = widget.level.number < blitzLevels.length &&
        blitzLevels[widget.level.number].big == widget.level.big;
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
                    ? 'Alle 100 Aufgaben ohne Fehler!'
                    : errors == 1
                        ? 'Alle 100 Aufgaben – mit 1 Fehler.'
                        : 'Alle 100 Aufgaben – mit $errors Fehlern.',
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
// Bild fürs Hauptmenü
// ===================================================================

class BlitzArt extends StatelessWidget {
  const BlitzArt({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: blitzBackground),
      child: LayoutBuilder(
        builder: (context, c) {
          final s = c.biggest.shortestSide;
          return Stack(
            children: [
              Positioned(
                right: -s * 0.08,
                top: -s * 0.05,
                child: Icon(Icons.bolt_rounded, size: s * 0.75, color: _bolt),
              ),
              Positioned(
                left: s * 0.08,
                bottom: s * 0.1,
                child: Text(
                  '7×8',
                  style: TextStyle(
                    fontSize: s * 0.3,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    shadows: const [
                      Shadow(blurRadius: 8, color: Colors.black45),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
