import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound_service.dart';
import '../widgets/level_finish.dart';
import 'blob_painter.dart';
import 'magnet_game.dart';
import 'magnet_levels.dart';
import 'magnet_progress.dart';

/// Spielbildschirm des Mengenmagnets: links Ziel und Fortschritt, rechts
/// das Spielfeld mit den Kugelmengen.
class MagnetGameScreen extends StatefulWidget {
  const MagnetGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
    this.seed,
  });

  final MagnetLevel level;
  final MagnetProgress progress;
  final SoundService sound;

  /// Für Tests: fester Zufall.
  final int? seed;

  @override
  State<MagnetGameScreen> createState() => _MagnetGameScreenState();
}

class _Popup {
  _Popup(this.text, this.at, this.start);
  final String text;
  final Offset at;
  final double start;
}

class _MagnetGameScreenState extends State<MagnetGameScreen>
    with TickerProviderStateMixin {
  MagnetGame? _game;
  late final LevelFinish _finish;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _time = 0;
  int? _pointer;
  final _popups = <_Popup>[];

  @override
  void initState() {
    super.initState();
    _finish = LevelFinish(widget.sound, vsync: this);
    _ticker = createTicker(_tick)..start();
    widget.sound.music(on: true);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _finish.dispose();
    widget.sound.stopSpeaking();
    widget.sound.music(on: false);
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final game = _game;
    if (game == null) return;
    _time += dt;
    game.step(dt);
    for (final e in game.takeEvents()) {
      _onEvent(e);
    }
    // Erst feiern, wenn die letzte Verschmelzung zu Ende ist.
    if (game.finished && game.fusions.isEmpty) _finish.start();
    _popups.removeWhere((p) => _time - p.start > 2.2);
    setState(() {});
  }

  void _onEvent(MagnetEvent e) {
    final sound = widget.sound;
    final game = _game!;
    switch (e.type) {
      case MagnetEventType.grab:
        sound.play(Sfx.aim);
      case MagnetEventType.merge:
        sound.play(Sfx.correct);
        _popups.add(_Popup(
          '${e.a} + ${e.b} = ${game.level.sum}',
          e.at!,
          _time,
        ));
        sound.say('${e.a} und ${e.b} sind ${game.level.sum}', interrupt: true);
      case MagnetEventType.finished:
        _pointer = null;
        widget.progress.completeLevel(widget.level.number, game.stars);
        sound.music(on: false);
      case MagnetEventType.gameOver:
        _pointer = null;
        sound.music(on: false);
        sound.play(Sfx.wrong);
      case MagnetEventType.repel:
      case MagnetEventType.spawn:
        break;
    }
  }

  void _restart() {
    _finish.reset();
    final field = _game?.field;
    setState(() {
      _popups.clear();
      _pointer = null;
      _game = field == null ? null : _newGame(field);
    });
    widget.sound.music(on: true);
  }

  MagnetGame _newGame(Size field) => MagnetGame(
        level: widget.level,
        field: field,
        rng: widget.seed == null ? null : Random(widget.seed),
      );

  void _nextLevel() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => MagnetGameScreen(
          level: magnetLevels[widget.level.number],
          progress: widget.progress,
          sound: widget.sound,
        ),
      ),
    );
  }

  // ------------------------------------------------------------- Bedienung

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    if (_game?.grab(e.localPosition) != null) _pointer = e.pointer;
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer == _pointer) _game?.dragTo(e.localPosition);
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _game?.release();
  }

  // ---------------------------------------------------------------- Aufbau

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: magnetBackground),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              final unit = min(c.maxWidth, c.maxHeight) / 100;
              final game = _game;
              return TweenAnimationBuilder<double>(
                tween: Tween(end: _finish.showResult ? 1 : 0),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeInOut,
                builder: (context, t, _) {
                  final play = _playRects(c.biggest, unit);
                  final result = _resultRects(c.biggest, unit);
                  return Stack(
                    children: [
                      if (game != null && !_finish.showResult)
                        Positioned.fromRect(
                          rect: play.side,
                          child: _buildPanel(game, unit),
                        ),
                      Positioned.fromRect(
                        rect: Rect.lerp(play.field, result.field, t)!,
                        child: _buildField(play.field.size),
                      ),
                      if (game != null && _finish.showResult)
                        Positioned.fromRect(
                          rect: result.side,
                          child: _buildFinished(game),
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
                      if (game != null && game.gameOver) _buildGameOver(unit),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  /// Beim Spielen: links Ziel und Fortschritt, rechts das Feld.
  ({Rect side, Rect field}) _playRects(Size size, double unit) {
    final pad = unit * 3;
    final all = (Offset.zero & size).deflate(pad);
    final w = min(size.width * 0.28, unit * 42);
    return (
      side: Rect.fromLTWH(all.left, all.top, w, all.height),
      field: Rect.fromLTRB(all.left + w + pad, all.top, all.right, all.bottom),
    );
  }

  /// Am Ende: Ist es neben dem Feld zu eng für das Ergebnis, wird das Feld
  /// etwas kleiner; auf schmalen Handys steht das Ergebnis darunter.
  ({Rect side, Rect field}) _resultRects(Size size, double unit) {
    final pad = unit * 3;
    // Oben links bleibt der Zurück-Knopf frei.
    final top = unit * 1.2 + max(48.0, unit * 6 + 16);
    final all = (Offset.zero & size).deflate(pad);
    if (size.width < 600) {
      final h = all.height * 0.36;
      return (
        side: Rect.fromLTWH(all.left, all.bottom - h, all.width, h),
        field: Rect.fromLTRB(all.left, top, all.right, all.bottom - h - pad),
      );
    }
    final play = _playRects(size, unit);
    final w = max(play.side.width, min(size.width * 0.42, 300.0));
    return (
      side: Rect.fromLTWH(all.left, top, w, all.bottom - top),
      field: Rect.fromLTRB(all.left + w + pad, all.top, all.right, all.bottom),
    );
  }

  Widget _buildField(Size size) {
    var game = _game;
    if (game == null) {
      game = _newGame(size);
      _game = game;
      // Panel braucht das Spiel – nach diesem Frame neu aufbauen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else if (game.field != size && _finish.isPlaying) {
      game.resize(size);
    }
    // Am Ende wird das Feld nur verkleinert gezeigt, nicht umgebaut.
    return GestureDetector(
      onTap: _finish.isPlaying ? null : _finish.skip,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: game.field,
          child: Listener(
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: _up,
            onPointerCancel: _up,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: MagnetFieldPainter(
                      game: game,
                      time: _time,
                      glowOf: _finish.glowOf,
                    ),
                  ),
                ),
                for (final p in _popups) _popupWidget(p, game.ballR),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _popupWidget(_Popup p, double ballR) {
    final t = ((_time - p.start) / 2.2).clamp(0.0, 1.0);
    final opacity = t < 0.15 ? t / 0.15 : (1 - (t - 0.6) / 0.4).clamp(0.0, 1.0);
    final rise = ballR * 5 * Curves.easeOut.transform(t);
    return Positioned(
      left: p.at.dx - ballR * 12,
      top: p.at.dy - ballR * 2 - rise,
      width: ballR * 24,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity,
          child: Text(
            p.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ballR * 2.6,
              fontWeight: FontWeight.w900,
              color: const Color(0xFFFFE082),
              shadows: const [Shadow(blurRadius: 8, color: Colors.black)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPanel(MagnetGame game, double unit) {
    final level = widget.level;
    final fill = game.fill.clamp(0.0, 1.0);
    final fillColor = Color.lerp(
      const Color(0xFF66BB6A),
      const Color(0xFFFF5252),
      Curves.easeIn.transform(fill),
    )!;
    final label = TextStyle(fontSize: unit * 3.2, color: Colors.white70);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: unit * 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Level ${level.number}',
            maxLines: 1,
            style: TextStyle(
              fontSize: unit * 6,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
        SizedBox(height: unit * 3),
        Text('Bilde immer', style: label),
        SizedBox(height: unit),
        Container(
          width: unit * 20,
          height: unit * 20,
          padding: EdgeInsets.all(unit * 2.2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.08),
            border: Border.all(
              color: const Color(0xFFFFE082),
              width: unit * 0.7,
            ),
          ),
          child: Semantics(
            label: 'Menge ${level.sum}',
            child: TargetBlob(count: level.sum),
          ),
        ),
        SizedBox(height: unit * 3),
        Text('Paare  ${game.pairsDone} / ${level.pairs}', style: label),
        SizedBox(height: unit),
        _bar(unit, game.pairsDone / level.pairs, const Color(0xFFFFE082)),
        SizedBox(height: unit * 3),
        Text('Platz im Feld', style: label),
        SizedBox(height: unit),
        _bar(unit, fill, fillColor),
        Expanded(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Text(
              'Halte eine Menge fest – sie wird magnetisch und zieht eine '
              'passende Menge an.',
              overflow: TextOverflow.fade,
              style: TextStyle(fontSize: unit * 2.8, color: Colors.white54),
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
              horizontal: unit * 2.5,
              vertical: unit * 1.8,
            ),
          ),
        ),
      ],
    );
  }

  /// Balken über die ganze Breite, bis [value] (0–1) gefüllt.
  Widget _bar(double unit, double value, Color color) => ClipRRect(
        borderRadius: BorderRadius.circular(unit),
        child: Container(
          width: double.infinity,
          height: unit * 3,
          color: Colors.white12,
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            heightFactor: 1,
            child: ColoredBox(color: color),
          ),
        ),
      );

  Widget _overlay(double unit, List<Widget> children) => Positioned.fill(
        child: ColoredBox(
          color: Colors.black54,
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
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

  Widget _title(double unit, String text) => Text(
        text,
        style: TextStyle(
          fontSize: unit * 7,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      );

  Widget _buildFinished(MagnetGame game) {
    final hasNext = widget.level.number < magnetLevels.length;
    return FinishPanel(
      key: _finish.panelKey,
      title: 'Geschafft!',
      award: FinishStars(stars: game.stars, sound: widget.sound),
      note: '${game.pairsDone} Paare zu ${game.level.sum} gebildet',
      actions: [
        if (hasNext) (label: 'Nächstes Level', onTap: _nextLevel),
        (label: 'Nochmal', onTap: _restart),
        (label: 'Zur Übersicht', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _buildGameOver(double unit) {
    return _overlay(unit, [
      _title(unit, 'Das Feld ist voll!'),
      SizedBox(height: unit * 2),
      Text(
        'Versuch es gleich nochmal.',
        style: TextStyle(fontSize: unit * 3.6, color: Colors.white),
      ),
      SizedBox(height: unit * 3),
      _button(unit, 'Nochmal', _restart),
      _button(unit, 'Zur Übersicht', () => Navigator.of(context).pop()),
    ]);
  }
}
