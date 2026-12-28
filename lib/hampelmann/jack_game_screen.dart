import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../bewegung/body.dart';
import '../bewegung/body_source.dart';
import '../bewegung/skeleton.dart';
import 'jack_art.dart';
import 'jack_counter.dart';
import 'jack_progress.dart';

enum _Stage { starting, placing, countdown, playing, done, problem }

/// Eine Runde Hampelmänner vor der Kamera. Los geht es von allein, sobald
/// das Kind ganz im Bild steht, denn das Gerät ist dann außer Reichweite.
class JackGameScreen extends StatefulWidget {
  const JackGameScreen({
    super.key,
    required this.round,
    required this.progress,
    required this.sound,
    required this.source,
  });

  /// So viele Hampelmänner hat die Runde.
  final int round;
  final JackProgress progress;
  final SoundService sound;
  final BodySource source;

  @override
  State<JackGameScreen> createState() => _JackGameScreenState();
}

class _JackGameScreenState extends State<JackGameScreen>
    with WidgetsBindingObserver {
  /// So lange muss das Kind ruhig und ganz im Bild stehen.
  static const _standStill = 1.0;

  /// Tipps werden höchstens so oft vorgelesen (Sekunden).
  static const _tipPause = 4.0;

  static const _needed = [
    Joint.nose,
    Joint.leftShoulder,
    Joint.rightShoulder,
    Joint.leftWrist,
    Joint.rightWrist,
    Joint.leftAnkle,
    Joint.rightAnkle,
  ];

  late final JackTier _tier = widget.progress.tier;
  late JackCounter _counter = JackCounter(_tier);
  StreamSubscription<BodyFrame>? _frames;
  Timer? _timer;

  _Stage _stage = _Stage.starting;
  BodyProblem? _problem;
  BodyFrame? _frame;
  final List<bool> _jacks = [];
  String _message = 'Die Kamera startet …';
  bool _good = false;
  int _count = 3;
  int _stars = 0;

  double? _placedSince;
  double _lastSeen = 0;
  double _messageUntil = 0;
  double _lastTip = -99;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _frames = widget.source.frames.listen(_onFrame);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _frames?.cancel();
    widget.source.stop();
    widget.sound.stopSpeaking();
    widget.sound.music(on: false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_stage == _Stage.done || _stage == _Stage.problem) return;
    if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      widget.source.stop();
      widget.sound.music(on: false);
      // Danach muss sich das Kind erst wieder hinstellen.
      setState(() => _stage = _Stage.starting);
    } else if (state == AppLifecycleState.resumed &&
        _stage == _Stage.starting) {
      _start();
    }
  }

  Future<void> _start() async {
    final problem = await widget.source.start();
    if (!mounted) return;
    setState(() {
      _problem = problem;
      _stage = problem == null ? _Stage.placing : _Stage.problem;
      _message = 'Stell dich ganz ins Bild';
      _placedSince = null;
    });
    if (problem == null) widget.sound.say(_message, interrupt: true);
  }

  void _again() {
    _jacks.clear();
    _counter = JackCounter(_tier);
    _start();
  }

  void _onFrame(BodyFrame f) {
    if (!mounted) return;
    switch (_stage) {
      case _Stage.placing || _Stage.countdown || _Stage.playing:
        setState(() => _advance(f));
      case _Stage.starting || _Stage.done || _Stage.problem:
        break;
    }
  }

  void _advance(BodyFrame f) {
    _frame = f;
    if (f.sees(_needed)) _lastSeen = f.time;
    if (_stage == _Stage.countdown) return;

    final jack = _counter.feed(f);
    if (_stage == _Stage.placing) {
      final problem = _placeProblem(f);
      _message = problem ?? 'Super, bleib so stehen!';
      _good = problem == null;
      if (problem != null) {
        // Einzelne schlechte Bilder brechen das Warten nicht ab.
        if (f.time - _lastSeen > 0.4 || !_counter.closedNow) {
          _placedSince = null;
        }
        return;
      }
      _placedSince ??= f.time;
      if (f.time - _placedSince! >= _standStill) _countDown();
      return;
    }

    if (jack != null) {
      _onJack(jack, f.time);
    } else if (f.time > _messageUntil) {
      _good = false;
      _message = f.time - _lastSeen > 1 ? _whereAreYou(f) : 'Weiter so!';
    }
  }

  /// Was beim Hinstellen noch fehlt, oder null.
  String? _placeProblem(BodyFrame f) {
    if (f.time - _lastSeen > 0.4 || _lastSeen == 0) return _whereAreYou(f);
    final nose = f.at(Joint.nose), torso = f.torso;
    // Über dem Kopf muss Platz für die Arme sein.
    if (nose != null && torso != null && nose.dy + torso * 0.8 > 1) {
      return 'Geh etwas weiter zurück';
    }
    return _counter.closedNow ? null : 'Füße zusammen, Arme runter';
  }

  String _whereAreYou(BodyFrame f) {
    if (f.points.isEmpty) return 'Ich sehe dich nicht';
    final feet = f.points.containsKey(Joint.leftAnkle) ||
        f.points.containsKey(Joint.rightAnkle);
    return feet
        ? 'Stell dich ganz ins Bild'
        : 'Ich sehe deine Füße nicht. Geh weiter zurück';
  }

  void _countDown() {
    _stage = _Stage.countdown;
    _count = 3;
    _message = 'Gleich geht es los!';
    widget.sound.say('3', interrupt: true);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _count--);
      if (_count > 0) {
        widget.sound.say('$_count', interrupt: true);
        return;
      }
      timer.cancel();
      widget.sound.say('Los!', interrupt: true);
      widget.sound.music(on: true);
      setState(() {
        _stage = _Stage.playing;
        _message = 'Los!';
        _good = true;
        _counter = JackCounter(_tier);
        _lastSeen = _frame?.time ?? 0;
        _messageUntil = _lastSeen + 1;
      });
    });
  }

  void _onJack(Jack jack, double time) {
    _messageUntil = time + 1.2;
    _good = jack.clean;
    _message = jack.clean ? 'Super!' : jack.flaws.first.tip;
    if (jack.counts) {
      _jacks.add(jack.clean);
      widget.sound.play(jack.clean ? Sfx.star : Sfx.tick);
    }
    if (_jacks.length >= widget.round) {
      _finish();
      return;
    }
    // Einen Tipp statt der Zahl, aber nicht bei jedem Sprung.
    if (!jack.clean && time - _lastTip > _tipPause) {
      _lastTip = time;
      widget.sound.say(_message, interrupt: true);
    } else if (jack.counts) {
      widget.sound.say('${_jacks.length}', interrupt: true);
    }
  }

  void _finish() {
    final clean = _jacks.where((c) => c).length;
    _stage = _Stage.done;
    _stars = widget.progress.finishRound(widget.round, clean);
    widget.source.stop();
    widget.sound.music(on: false);
    widget.sound.play(Sfx.levelDone);
    widget.sound.say('Geschafft! ${_result(clean)}', interrupt: true);
  }

  String _result(int clean) => clean == widget.round
      ? 'Alle ${widget.round} waren sauber!'
      : clean == 0
          ? 'Du hast ${widget.round} Hampelmänner gemacht!'
          : '$clean von ${widget.round} waren sauber!';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: jackBackground),
        child: LayoutBuilder(
          builder: (context, c) {
            final unit = min(c.maxWidth, c.maxHeight) / 100;
            final camera = switch (_stage) {
              _Stage.placing || _Stage.countdown || _Stage.playing => true,
              _ => false,
            };
            return Stack(
              fit: StackFit.expand,
              children: [
                // Schon beim Starten da, damit die Kamera richtig herum ist.
                if (camera || _stage == _Stage.starting)
                  widget.source.preview(),
                if (camera)
                  CustomPaint(
                    painter: SkeletonPainter(
                      _frame,
                      color: _good
                          ? const Color(0xFF69F0AE)
                          : const Color(0xFF4DD0E1),
                    ),
                  ),
                SafeArea(
                  child: Padding(
                    padding: EdgeInsets.all(unit * 3),
                    child: switch (_stage) {
                      _Stage.done => _donePanel(unit),
                      _Stage.problem => _problemPanel(unit),
                      _ => _overlay(unit),
                    },
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: SafeArea(
                    child: Padding(
                      padding: EdgeInsets.all(unit * 2),
                      child: IconButton.filled(
                        tooltip: 'Zurück',
                        iconSize: unit * 6,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black45,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded),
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

  /// Alles groß, weil das Kind zwei bis drei Meter entfernt steht.
  Widget _overlay(double unit) {
    return Column(
      children: [
        if (_stage == _Stage.playing) ...[
          Text(
            '${_jacks.length}',
            style: TextStyle(
              fontSize: unit * 24,
              height: 1,
              fontWeight: FontWeight.w900,
              color: Colors.amber,
              shadows: const [Shadow(blurRadius: 12)],
            ),
          ),
          SizedBox(height: unit),
          _dots(unit),
        ],
        Expanded(
          child: _stage == _Stage.countdown
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$_count',
                    style: TextStyle(
                      fontSize: unit * 60,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      color: Colors.amber,
                      shadows: const [Shadow(blurRadius: 24)],
                    ),
                  ),
                )
              : const SizedBox(),
        ),
        Container(
          padding:
              EdgeInsets.symmetric(horizontal: unit * 4, vertical: unit * 2),
          decoration: BoxDecoration(
            color: _good ? const Color(0xFF69F0AE) : Colors.black54,
            borderRadius: BorderRadius.circular(unit * 4),
          ),
          child: Text(
            _message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: unit * 7,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: _good ? const Color(0xFF1B3A2A) : Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  /// Ein Zeichen je Hampelmann: Stern für sauber, Punkt für fast.
  Widget _dots(double unit) {
    final size = unit * (widget.round > 10 ? 5 : 7);
    return Container(
      width: size * 10 + unit * 4,
      padding: EdgeInsets.all(unit),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(unit * 3),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < widget.round; i++)
            Icon(
              i >= _jacks.length
                  ? Icons.circle_outlined
                  : _jacks[i]
                      ? Icons.star_rounded
                      : Icons.circle,
              size: size,
              color: i >= _jacks.length
                  ? Colors.white38
                  : _jacks[i]
                      ? Colors.amber
                      : Colors.white70,
            ),
        ],
      ),
    );
  }

  Widget _panel(double unit, List<Widget> children) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            width: 520,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: const Color(0xF23A1535),
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      );

  Widget _button(String label, VoidCallback onPressed, {bool main = true}) =>
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: main ? Colors.amber : Colors.white12,
              foregroundColor: main ? const Color(0xFF4A1942) : Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            onPressed: onPressed,
            child: Text(label, textAlign: TextAlign.center),
          ),
        ),
      );

  static const _titleStyle =
      TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: Colors.white);
  static const _textStyle = TextStyle(fontSize: 24, color: Colors.white);

  Widget _donePanel(double unit) {
    final next = widget.progress.nextTier;
    return _panel(unit, [
      const Text('Geschafft!', style: _titleStyle),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              i < _stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 88,
              color: Colors.amber,
            ),
        ],
      ),
      Text(
        _result(_jacks.where((c) => c).length),
        textAlign: TextAlign.center,
        style: _textStyle,
      ),
      if (next != null) ...[
        const SizedBox(height: 12),
        Text(
          'Du bist richtig gut! Möchtest du die Stufe „${next.label}“ '
          'ausprobieren?',
          textAlign: TextAlign.center,
          style: _textStyle,
        ),
        _button('Ja, ${next.label}!', () {
          widget.progress.tier = next;
          Navigator.of(context).pop();
        }),
        _button('Noch nicht', () => setState(widget.progress.stay),
            main: false),
      ] else ...[
        _button('Nochmal', () => setState(_again)),
        _button('Fertig', () => Navigator.of(context).pop(), main: false),
      ],
    ]);
  }

  Widget _problemPanel(double unit) => _panel(unit, [
        const Icon(Icons.videocam_off_rounded, size: 88, color: Colors.amber),
        const SizedBox(height: 12),
        Text(
          _problem?.text ?? '',
          textAlign: TextAlign.center,
          style: _textStyle,
        ),
        _button('Zurück', () => Navigator.of(context).pop()),
      ]);
}
