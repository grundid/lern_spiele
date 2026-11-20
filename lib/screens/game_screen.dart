import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../audio/sound_service.dart';
import '../game/canyon_game.dart';
import '../game/canyon_painter.dart';
import '../logic/game_session.dart';

/// Spielbildschirm: Schlucht, Aufgabe oben, Steuerung durch Tippen/Halten
/// auf der linken oder rechten Bildschirmhälfte (oder Pfeiltasten).
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.sessionBuilder,
    required this.sound,
  });

  final GameSession Function() sessionBuilder;
  final SoundService sound;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late CanyonGame _game;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final Map<int, int> _pointers = {};
  final Set<LogicalKeyboardKey> _keys = {};
  final FocusNode _focus = FocusNode();
  final List<Timer> _soundTimers = [];
  final GlobalKey _taskCardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _game = _newGame();
    _ticker = createTicker(_onTick)..start();
  }

  CanyonGame _newGame() =>
      CanyonGame(widget.sessionBuilder())..onEvent = _onGameEvent;

  void _onGameEvent(GameEvent event) {
    final sound = widget.sound;
    switch (event) {
      case GameEvent.taskShown:
        // Hinten anstellen, damit eine gerade vorgelesene Lösung nicht
        // abgeschnitten wird.
        sound.say(_game.gate!.task.spokenQuestion);
      case GameEvent.correct:
        sound.play(Sfx.correct);
      case GameEvent.wrong:
        sound.play(Sfx.wrong);
        final task = _game.lastTask;
        if (task != null) {
          _soundTimers.add(Timer(
            const Duration(milliseconds: 400),
            () => sound.say(task.spokenSolution, interrupt: true),
          ));
        }
      case GameEvent.aimChanged:
        sound.play(Sfx.aim);
      case GameEvent.boost:
        sound.play(Sfx.boost);
      case GameEvent.finished:
        sound.play(Sfx.levelDone);
        // Ein „Pling“ pro Stern nach der Fanfare.
        final stars = _game.session is LevelSession ? _game.session.stars : 0;
        for (var i = 0; i < stars; i++) {
          _soundTimers.add(Timer(
            Duration(milliseconds: 1100 + i * 280),
            () => sound.play(Sfx.star),
          ));
        }
    }
  }

  void _cancelSoundTimers() {
    for (final t in _soundTimers) {
      t.cancel();
    }
    _soundTimers.clear();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    _game.update(dt);
    widget.sound.engine(
      on: _game.phase == GamePhase.running,
      intensity: _game.boosting ? 1 : _game.lateralVelocity.abs() / 2.8,
    );
  }

  void _updateSteer() {
    var s = 0;
    if (_pointers.containsValue(-1) ||
        _keys.contains(LogicalKeyboardKey.arrowLeft)) {
      s -= 1;
    }
    if (_pointers.containsValue(1) ||
        _keys.contains(LogicalKeyboardKey.arrowRight)) {
      s += 1;
    }
    _game.steer = s;
  }

  bool _hitsTaskCard(Offset globalPosition) {
    final box = _taskCardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final local = box.globalToLocal(globalPosition);
    return (Offset.zero & box.size).contains(local);
  }

  void _repeatTask() {
    final gate = _game.gate;
    if (gate == null) return;
    widget.sound.say(gate.task.spokenQuestion, interrupt: true);
  }

  void _restart() {
    setState(() {
      _pointers.clear();
      _cancelSoundTimers();
      _game = _newGame();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _cancelSoundTimers();
    widget.sound.engine(on: false);
    widget.sound.stopSpeaking();
    _game.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent) {
            _keys.add(event.logicalKey);
            if (event.logicalKey == LogicalKeyboardKey.space ||
                event.logicalKey == LogicalKeyboardKey.arrowUp) {
              _game.boost();
            }
          } else if (event is KeyUpEvent) {
            _keys.remove(event.logicalKey);
          }
          _updateSteer();
          return KeyEventResult.handled;
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            int side(Offset p) => p.dx < constraints.maxWidth / 2 ? -1 : 1;
            final steering = Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                // Antippen der Aufgabe liest sie vor und lenkt nicht.
                if (_hitsTaskCard(e.position)) return;
                _pointers[e.pointer] = side(e.localPosition);
                _updateSteer();
              },
              onPointerMove: (e) {
                if (!_pointers.containsKey(e.pointer)) return;
                _pointers[e.pointer] = side(e.localPosition);
                _updateSteer();
              },
              onPointerUp: (e) {
                _pointers.remove(e.pointer);
                _updateSteer();
              },
              onPointerCancel: (e) {
                _pointers.remove(e.pointer);
                _updateSteer();
              },
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: CanyonPainter(_game)),
                  ),
                  Positioned.fill(
                    child: ListenableBuilder(
                      listenable: _game,
                      builder: (context, _) => _Hud(
                        game: _game,
                        taskCardKey: _taskCardKey,
                        onRepeatTask: _repeatTask,
                        onRestart: _restart,
                        onExit: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                ],
              ),
            );
            // Der Boost-Knopf liegt über der Lenkfläche, damit ein Tippen
            // darauf nicht gleichzeitig lenkt.
            return Stack(
              children: [
                Positioned.fill(child: steering),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Center(
                        child: ListenableBuilder(
                          listenable: _game,
                          builder: (context, _) => _BoostButton(game: _game),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Großer Knopf unten in der Mitte: legt die anvisierte Antwort fest und
/// fliegt schnell durch den Ring.
class _BoostButton extends StatelessWidget {
  const _BoostButton({required this.game});
  final CanyonGame game;

  @override
  Widget build(BuildContext context) {
    final enabled = game.canBoost;
    final active = game.boosting;
    final visible = enabled || active;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: visible ? 1 : 0,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Semantics(
          button: true,
          label: 'Boost',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => game.boost(),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 200,
              height: 96,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(48),
                gradient: LinearGradient(
                  colors: active
                      ? const [Color(0xFFFF5722), Color(0xFFFFB300)]
                      : const [Color(0xFFFFB300), Color(0xFFFFD54F)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFB300)
                        .withValues(alpha: active ? 0.8 : 0.4),
                    blurRadius: active ? 32 : 16,
                  ),
                ],
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.rocket_launch_rounded,
                      size: 44, color: Color(0xFF3E2723)),
                  SizedBox(width: 10),
                  Text(
                    'Boost',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF3E2723),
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
}

class _Hud extends StatelessWidget {
  const _Hud({
    required this.game,
    required this.taskCardKey,
    required this.onRepeatTask,
    required this.onRestart,
    required this.onExit,
  });

  final CanyonGame game;
  final GlobalKey taskCardKey;
  final VoidCallback onRepeatTask;
  final VoidCallback onRestart;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final gate = game.gate;
    final feedback = game.feedback;
    return Stack(
      children: [
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RoundButton(icon: Icons.pause, onTap: game.pause),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [
                          GestureDetector(
                            key: taskCardKey,
                            onTap: onRepeatTask,
                            child: _TaskCard(
                              text:
                                  gate == null ? ' ' : '${gate.task.label} = ?',
                              speakable: gate != null,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: game.session.progress,
                              minHeight: 12,
                              backgroundColor: Colors.white24,
                              color: Colors.amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 72),
                  ],
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _SteerHint(
                        icon: Icons.arrow_back_rounded, active: game.steer < 0),
                    _SteerHint(
                        icon: Icons.arrow_forward_rounded,
                        active: game.steer > 0),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (feedback != null)
          Align(
            alignment: const Alignment(0, -0.35),
            child: _FeedbackBubble(feedback: feedback),
          ),
        if (game.phase == GamePhase.paused)
          _Overlay(
            title: 'Pause',
            children: [
              _MenuButton(label: 'Weiterfliegen', onTap: game.resume),
              _MenuButton(label: 'Beenden', onTap: onExit),
            ],
          ),
        if (game.phase == GamePhase.finished)
          _Overlay(
            title: game.session is LevelSession
                ? 'Level geschafft!'
                : 'Training beendet!',
            children: [
              if (game.session is LevelSession)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Icon(
                        i < game.session.stars ? Icons.star : Icons.star_border,
                        color: Colors.amber,
                        size: 56,
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              Text(
                'Richtig: ${game.session.correctCount}   '
                'Falsch: ${game.session.wrongCount}',
                style: const TextStyle(fontSize: 22, color: Colors.white),
              ),
              const SizedBox(height: 16),
              _MenuButton(label: 'Nochmal', onTap: onRestart),
              _MenuButton(label: 'Zur Übersicht', onTap: onExit),
            ],
          ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.text, required this.speakable});
  final String text;
  final bool speakable;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          if (speakable) ...[
            const SizedBox(width: 14),
            const Icon(Icons.volume_up_rounded,
                size: 36, color: Colors.white54),
          ],
        ],
      ),
    );
  }
}

class _FeedbackBubble extends StatelessWidget {
  const _FeedbackBubble({required this.feedback});
  final AnswerFeedback feedback;

  @override
  Widget build(BuildContext context) {
    final color = feedback.correct ? Colors.green : Colors.redAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        feedback.correct ? feedback.text : 'Fast! ${feedback.text}',
        style: const TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SteerHint extends StatelessWidget {
  const _SteerHint({required this.icon, required this.active});
  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: active ? 0.4 : 0.15),
      ),
      child: Icon(icon, size: 56, color: Colors.white),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black45,
      shape: const CircleBorder(),
      child: IconButton(
        iconSize: 36,
        color: Colors.white,
        icon: Icon(icon),
        onPressed: onTap,
      ),
    );
  }
}

class _Overlay extends StatelessWidget {
  const _Overlay({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black54,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        width: 300,
        height: 64,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            textStyle:
                const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}
