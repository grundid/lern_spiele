import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import 'body.dart';
import 'body_source.dart';
import 'move_progress.dart';
import 'skeleton.dart';
import 'voice.dart';

enum MotionStage { starting, placing, countdown, playing, done, problem }

/// Grundlage für Spiele vor der Kamera: Kamera starten, das Kind richtig
/// hinstellen, herunterzählen, spielen, Sterne vergeben. Los geht es von
/// allein, denn das Gerät ist dann außer Reichweite.
abstract class MotionGameScreen extends StatefulWidget {
  const MotionGameScreen({
    super.key,
    required this.round,
    required this.sound,
    required this.source,
  });

  /// So viele Übungen hat die Runde.
  final int round;
  final SoundService sound;
  final BodySource source;

  MoveProgress get progress;
}

abstract class MotionGameState<W extends MotionGameScreen> extends State<W>
    with WidgetsBindingObserver {
  /// So lange muss das Kind ruhig und ganz im Bild stehen (Sekunden).
  static const _standStill = 1.0;

  static const _needed = [
    Joint.nose,
    Joint.leftShoulder,
    Joint.rightShoulder,
    Joint.leftWrist,
    Joint.rightWrist,
    Joint.leftAnkle,
    Joint.rightAnkle,
  ];

  StreamSubscription<BodyFrame>? _frames;
  Timer? _timer;
  String _problem = '';
  IconData _problemIcon = Icons.videocam_off_rounded;
  int _count = 3;
  int _good = 0;
  int _stars = 0;
  double? _placedSince;
  double _lastSeen = 0;
  double _messageUntil = 0;
  String _message = 'Die Kamera startet …';
  bool _happy = false;

  /// Nach dem Vorlesen des Ergebnisses hört das Spiel auf Befehle.
  bool _listen = false;
  bool _placed = false;

  /// So viele Übungen hat die laufende Runde.
  late int round = widget.round;
  MotionStage stage = MotionStage.starting;
  BodyFrame? frame;
  Size screen = Size.zero;

  // Was jedes Spiel selbst festlegt.

  Gradient get background;

  /// Bild während des Hinstellens: Das Kind muss die richtige Haltung haben.
  /// Liefert, was noch fehlt, oder null.
  String? placeProblem(BodyFrame f);

  /// Nach dem Herunterzählen, auch wenn eine Runde nach einer Unterbrechung
  /// weitergeht.
  void onStart(double time);

  /// Ein Kamerabild während des Spiels.
  void onPlay(BodyFrame f);

  /// Alles auf Anfang für eine neue Runde.
  void onAgain();

  /// Punktestand und Spielfeld während des Spiels.
  Widget buildPlaying(double unit);

  /// Ergebnis einer Runde, z. B. „4 von 5 waren sauber!“.
  String resultText(int good, int total);

  /// Platz über der Nase, den das Spiel braucht, in Rumpflängen.
  double get headroom => 0.8;

  /// Das Kamerabild samt Strichmännchen, sonst vollständig eingepasst.
  Widget buildCamera(Widget camera) => camera;

  /// Hinter der Schrift, vor der Kamera.
  Widget? buildScene() => null;

  bool get showSkeleton => true;

  /// Beim Spielen oben statt unten schreiben, damit der Boden frei bleibt.
  bool get messageOnTop => false;

  /// Steht das Kind richtig? Wird bei jeder Änderung gemeldet.
  void onPlaced(bool placed) {}

  /// Worauf der Start noch wartet, obwohl das Kind richtig steht.
  String? get hold => null;

  /// Steht da, wenn es gerade nichts zu melden gibt.
  String get idleText => 'Weiter so!';

  /// Wird am Ende vorgelesen, danach hört das Spiel zu.
  String doneSpeech() {
    final next = widget.progress.nextTier;
    return [
      'Geschafft! ${resultText(_good, round)}',
      if (next != null) 'Möchtest du die Stufe ${next.label} ausprobieren?',
      if (VoiceEar.instance.works)
        next != null
            ? 'Sag ja oder nein.'
            : widget.progress.after(round) != null
                ? 'Sag nochmal oder weiter.'
                : 'Sag nochmal oder fertig.',
    ].join(' ');
  }

  // Für die Spiele.

  /// Sterne der letzten Runde.
  int get stars => _stars;

  /// Hört das Spiel gerade auf Befehle?
  bool get listening => _listen;

  /// Ist das Kind gerade länger nicht zu sehen?
  bool missing(double time, [double seconds = 1]) => time - _lastSeen > seconds;

  /// Zeigt [text] für kurze Zeit an, [happy] in Grün.
  void show(String text, {required bool happy, required double time}) {
    _message = text;
    _happy = happy;
    _messageUntil = time + 1.2;
  }

  void finish(int good) {
    _good = good;
    stage = MotionStage.done;
    _stars = widget.progress.finishRound(round, good);
    widget.source.stop();
    widget.sound.music(on: false);
    widget.sound.play(Sfx.levelDone);
    _announce();
  }

  /// Liest das Ergebnis vor und hört erst danach zu, sonst würde das Spiel
  /// sich selbst verstehen.
  Future<void> _announce() async {
    _listen = false;
    await widget.sound.sayAndWait(doneSpeech());
    if (mounted && stage == MotionStage.done) setState(() => _listen = true);
  }

  /// Startet eine Runde, ohne dass jemand zum Gerät muss.
  void _play(MoveTier tier, int next) {
    widget.progress.riseTo(tier);
    round = next;
    restart();
  }

  /// Noch eine Runde mit denselben Einstellungen.
  void restart() {
    widget.sound.stopSpeaking();
    onAgain();
    _placed = false;
    _listen = false;
    stage = MotionStage.starting;
    _message = 'Die Kamera startet …';
    _start();
  }

  /// Bricht das Spiel ab und sagt, warum.
  void fail(String text, IconData icon) {
    _timer?.cancel();
    widget.source.stop();
    widget.sound.music(on: false);
    _problem = text;
    _problemIcon = icon;
    stage = MotionStage.problem;
    widget.sound.say(text, interrupt: true);
  }

  bool onWish(MotionWish<MoveTier> wish) {
    if (stage != MotionStage.done) return false;
    final progress = widget.progress;
    final next = progress.nextTier;
    if (wish.tier != null || wish.round != null) {
      final tier = wish.tier ?? progress.tier;
      final wanted = wish.round;
      if (wanted != null && !progress.roundsFor(tier).contains(wanted)) {
        return false;
      }
      setState(() => _play(tier, wanted ?? progress.nearestRound(tier, round)));
      return true;
    }
    switch (wish.word) {
      case MotionWord.again:
        setState(() => _play(progress.tier, round));
      case MotionWord.next || MotionWord.yes when next != null:
        setState(() => _play(next, progress.nearestRound(next, round)));
      case MotionWord.next:
        final after = progress.after(round);
        if (after == null) return false;
        setState(() => _play(after.$1, after.$2));
      case MotionWord.no when next != null:
        setState(progress.stay);
      case MotionWord.done:
        Navigator.of(context).pop();
      case MotionWord.yes || MotionWord.no || null:
        return false;
    }
    return true;
  }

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
    if (stage == MotionStage.done || stage == MotionStage.problem) return;
    if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      widget.source.stop();
      widget.sound.music(on: false);
      // Danach muss sich das Kind erst wieder hinstellen.
      setState(() => stage = MotionStage.starting);
    } else if (state == AppLifecycleState.resumed &&
        stage == MotionStage.starting) {
      _start();
    }
  }

  Future<void> _start() async {
    final problem = await widget.source.start();
    if (!mounted) return;
    if (stage != MotionStage.starting) {
      if (stage == MotionStage.problem) widget.source.stop();
      return;
    }
    setState(() {
      _problem = problem?.text ?? '';
      if (problem == null) {
        _place();
      } else {
        stage = MotionStage.problem;
      }
    });
    if (problem == null) widget.sound.say(_message, interrupt: true);
  }

  void _setPlaced(bool placed) {
    if (placed == _placed) return;
    _placed = placed;
    onPlaced(placed);
  }

  void _place() {
    stage = MotionStage.placing;
    _setPlaced(false);
    _message = 'Stell dich ganz ins Bild';
    _happy = false;
    _placedSince = null;
  }

  /// Unterbricht das Spiel, bis das Kind wieder richtig steht.
  void placeAgain() {
    _timer?.cancel();
    widget.sound.music(on: false);
    _place();
  }

  void _onFrame(BodyFrame f) {
    if (!mounted) return;
    switch (stage) {
      case MotionStage.placing || MotionStage.countdown || MotionStage.playing:
        setState(() => _advance(f));
      case MotionStage.starting || MotionStage.done || MotionStage.problem:
        break;
    }
  }

  void _advance(BodyFrame f) {
    frame = f;
    if (f.sees(_needed)) _lastSeen = f.time;
    if (stage == MotionStage.countdown) return;

    if (stage == MotionStage.placing) {
      final posture = placeProblem(f);
      final problem = _viewProblem(f) ?? posture;
      _message = problem ?? 'Super, bleib so stehen!';
      _happy = problem == null;
      if (problem != null) {
        // Einzelne schlechte Bilder brechen das Warten nicht ab.
        if (missing(f.time, 0.4) || posture != null) {
          _placedSince = null;
          _setPlaced(false);
        }
        return;
      }
      _placedSince ??= f.time;
      if (f.time - _placedSince! < _standStill) return;
      _setPlaced(true);
      if (hold case final reason?) {
        _message = reason;
      } else {
        _countDown();
      }
      return;
    }

    onPlay(f);
    if (stage == MotionStage.playing && f.time > _messageUntil) {
      _happy = false;
      _message = missing(f.time) ? _whereAreYou(f) : idleText;
    }
  }

  /// Ist das Kind ganz im Bild?
  String? _viewProblem(BodyFrame f) {
    if (missing(f.time, 0.4) || _lastSeen == 0) return _whereAreYou(f);
    final nose = f.at(Joint.nose), torso = f.torso;
    if (nose != null && torso != null && nose.dy + torso * headroom > 1) {
      return 'Geh etwas weiter zurück';
    }
    return null;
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
    stage = MotionStage.countdown;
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
        stage = MotionStage.playing;
        final now = _lastSeen = frame?.time ?? 0;
        show('Los!', happy: true, time: now);
        onStart(now);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: background),
        child: LayoutBuilder(
          builder: (context, c) {
            screen = c.biggest;
            final unit = screen.shortestSide / 100;
            final live = switch (stage) {
              MotionStage.placing ||
              MotionStage.countdown ||
              MotionStage.playing =>
                true,
              _ => false,
            };
            return Stack(
              fit: StackFit.expand,
              children: [
                // Schon beim Starten da, damit die Kamera richtig herum ist.
                if (live || stage == MotionStage.starting)
                  buildCamera(
                    Stack(
                      fit: StackFit.expand,
                      children: [
                        widget.source.preview(),
                        if (live && showSkeleton)
                          CustomPaint(
                            painter: SkeletonPainter(
                              frame,
                              color: _happy
                                  ? const Color(0xFF69F0AE)
                                  : const Color(0xFF4DD0E1),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (live)
                  if (buildScene() case final scene?) scene,
                SafeArea(
                  child: Padding(
                    padding: EdgeInsets.all(unit * 3),
                    child: switch (stage) {
                      MotionStage.done => buildDone(),
                      MotionStage.problem => _problemPanel(),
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
    if (messageOnTop && stage == MotionStage.playing) {
      final wide = screen.width > screen.height;
      return Stack(
        children: [
          Align(alignment: Alignment.topRight, child: buildPlaying(unit)),
          Align(
            alignment: wide ? const Alignment(-1, -0.4) : Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.only(top: wide ? 0 : unit * 18),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: unit * (wide ? 42 : 90)),
                child: _messageBox(unit),
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        if (stage == MotionStage.playing) buildPlaying(unit),
        Expanded(
          child: stage == MotionStage.countdown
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
        _messageBox(unit),
      ],
    );
  }

  Widget _messageBox(double unit) => _message.isEmpty
      ? const SizedBox()
      : Container(
          padding:
              EdgeInsets.symmetric(horizontal: unit * 4, vertical: unit * 2),
          decoration: BoxDecoration(
            color: _happy ? const Color(0xFF69F0AE) : Colors.black54,
            borderRadius: BorderRadius.circular(unit * 4),
          ),
          child: Text(
            _message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: unit * 7,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: _happy ? const Color(0xFF1B3A2A) : Colors.white,
            ),
          ),
        );

  /// Große Zahl und ein Zeichen je Übung: Stern für geschafft, Punkt für
  /// fast.
  /// Mit [flat] steht beides nebeneinander.
  Widget buildScore(double unit, List<bool> results, {bool flat = false}) {
    final size = unit *
        (round > 20
            ? 4
            : round > 10
                ? 5
                : 7);
    return Flex(
      direction: flat ? Axis.horizontal : Axis.vertical,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${results.length}',
          style: TextStyle(
            fontSize: unit * (flat ? 16 : 24),
            height: 1,
            fontWeight: FontWeight.w900,
            color: Colors.amber,
            shadows: const [Shadow(blurRadius: 12)],
          ),
        ),
        SizedBox.square(dimension: unit * (flat ? 2 : 1)),
        Container(
          width: size * min(10, round) + unit * 4,
          padding: EdgeInsets.all(unit),
          decoration: BoxDecoration(
            color: Colors.black45,
            borderRadius: BorderRadius.circular(unit * 3),
          ),
          child: Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < round; i++)
                Icon(
                  i >= results.length
                      ? Icons.circle_outlined
                      : results[i]
                          ? Icons.star_rounded
                          : Icons.circle,
                  size: size,
                  color: i >= results.length
                      ? Colors.white38
                      : results[i]
                          ? Colors.amber
                          : Colors.white70,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget panel(List<Widget> children) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            width: 520,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: const Color(0xF22B1830),
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      );

  Widget button(String label, VoidCallback onPressed, {bool main = true}) =>
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: main ? Colors.amber : Colors.white12,
              foregroundColor: main ? const Color(0xFF2B1830) : Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            onPressed: onPressed,
            child: Text(label, textAlign: TextAlign.center),
          ),
        ),
      );

  static const titleStyle =
      TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: Colors.white);
  static const textStyle = TextStyle(fontSize: 24, color: Colors.white);

  Widget buildStars() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              i < _stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 88,
              color: Colors.amber,
            ),
        ],
      );

  /// Sterne, Ergebnis und wie es weitergeht.
  Widget buildDone() {
    final next = widget.progress.nextTier;
    final after = widget.progress.after(round);
    return panel([
      const Text('Geschafft!', style: titleStyle),
      buildStars(),
      Text(
        resultText(_good, round),
        textAlign: TextAlign.center,
        style: textStyle,
      ),
      if (next != null) ...[
        const SizedBox(height: 12),
        Text(
          'Du bist richtig gut! Möchtest du die Stufe „${next.label}“ '
          'ausprobieren?',
          textAlign: TextAlign.center,
          style: textStyle,
        ),
        button(
          'Ja, ${next.label}!',
          () => onWish(const MotionWish(word: MotionWord.yes)),
        ),
        button('Noch nicht', () => setState(widget.progress.stay), main: false),
      ] else ...[
        if (after != null)
          button(
            after.$1 == widget.progress.tier
                ? 'Weiter mit ${after.$2}'
                : 'Weiter mit ${after.$1.label}',
            () => onWish(const MotionWish(word: MotionWord.next)),
          ),
        button(
          'Nochmal',
          () => onWish(const MotionWish(word: MotionWord.again)),
          main: after == null,
        ),
        button('Fertig', () => Navigator.of(context).pop(), main: false),
      ],
      const SizedBox(height: 14),
      VoiceBar<MoveTier>(
        progress: widget.progress,
        active: _listen,
        hint: next != null
            ? 'Sag „Ja“ oder „Nein“.'
            : 'Sag ${after != null ? '„Weiter“, ' : ''}„Nochmal“, „Fertig“ '
                'oder eine Stufe.',
        onWish: onWish,
      ),
    ]);
  }

  Widget _problemPanel() => panel([
        Icon(_problemIcon, size: 88, color: Colors.amber),
        const SizedBox(height: 12),
        Text(
          _problem,
          textAlign: TextAlign.center,
          style: textStyle,
        ),
        button('Zurück', () => Navigator.of(context).pop()),
      ]);
}
