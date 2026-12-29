import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../audio/sound_service.dart';
import '../bewegung/voice.dart';
import 'circuit_log_screen.dart';
import 'circuit_plan.dart';
import 'circuit_session.dart';
import 'circuit_store.dart';
import 'circuit_widgets.dart';
import 'circuit_words.dart';
import 'figure.dart';

/// Hält den Bildschirm an, auch wenn das Mikrofon aus ist.
Future<void> _keepAwake(bool on) async {
  try {
    await const MethodChannel('lernspiele/wach').invokeMethod<void>('hold', on);
  } on MissingPluginException {
    // Dann eben nicht, z. B. in Tests.
  }
}

/// Führt mit Stimme und großer Anzeige durch das Training.
class CircuitRunScreen extends StatefulWidget {
  const CircuitRunScreen({
    super.key,
    required this.plan,
    required this.store,
    required this.sound,
  });

  final CircuitPlan plan;
  final CircuitStore store;
  final SoundService sound;

  @override
  State<CircuitRunScreen> createState() => _CircuitRunScreenState();
}

class _CircuitRunScreenState extends State<CircuitRunScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// Erst muss das Mikrofon laufen, sonst reißt der Anfang der Ansage ab.
  static const _quietStart = 1.0;

  /// Nach so langer Unterbrechung gehen Mikrofon und Bildschirm aus.
  static const _dozeAfter = 300.0;

  /// Ein Befehl kommt oft als „weiter“ und gleich danach als „weiter bitte“
  /// an; er soll nur einmal gelten.
  static const _commandGap = 1.5;

  late final Ticker _ticker = createTicker(_onTick);
  late CircuitSession _session;
  late DateTime _start;
  double _clock = 0;
  double _lastCommand = -_commandGap;
  double _pausedFor = 0;
  bool _begun = false;
  bool _dozing = false;
  bool _recorded = false;

  /// Bis zum Ende des Plans gekommen?
  bool _complete = false;

  /// Zählt die Ansagen; nur die letzte beendet das Weghören.
  int _speech = 0;
  bool _talking = false;

  bool get _done => _session.phase == CircuitPhase.done;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _newSession();
    _ticker.start();
    _keepAwake(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _speech++;
    widget.sound.stopSpeaking();
    _keepAwake(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _begun && !_done) {
      setState(_session.pause);
      widget.sound.stopSpeaking();
    }
  }

  void _newSession() {
    _session = CircuitSession(
      widget.plan,
      say: _say,
      beep: () => widget.sound.play(Sfx.tick),
      canListen: () => VoiceEar.instance.works,
    );
    _start = DateTime.now();
    _begun = _recorded = _dozing = false;
    _clock = 0;
    _lastCommand = -_commandGap;
  }

  Duration _lastTick = Duration.zero;

  void _onTick(Duration now) {
    final dt = (now - _lastTick).inMicroseconds / 1e6;
    _lastTick = now;
    _clock += dt;
    if (_done) {
      // Auch nach dem Training irgendwann nicht mehr zuhören.
      _pausedFor += dt;
      if (_pausedFor > _dozeAfter && !_dozing) setState(() => _dozing = true);
      return;
    }
    setState(() {
      if (!_begun) {
        if (_clock < _quietStart) return;
        _begun = true;
        _session.begin();
        return;
      }
      _pausedFor = _session.paused ? _pausedFor + dt : 0;
      final doze = _pausedFor > _dozeAfter;
      if (doze != _dozing) {
        _dozing = doze;
        _keepAwake(!doze);
      }
      _session.tick(dt);
      _checkDone();
    });
  }

  Future<void> _say(String text) async {
    final id = ++_speech;
    _talking = _session.talking = true;
    final spoken = await widget.sound.sayAndWait(text);
    // Kurz warten, damit das Mikrofon den Nachhall nicht hört.
    if (spoken) await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted || id != _speech) return;
    setState(() => _talking = _session.talking = false);
  }

  void _checkDone() {
    if (_done && !_recorded) _finish(complete: true);
  }

  /// Hält das Training im Protokoll fest.
  void _finish({required bool complete}) {
    _recorded = true;
    _complete = complete;
    _pausedFor = 0;
    _keepAwake(false);
    _session
      ..phase = CircuitPhase.done
      ..paused = false;
    final sets = _session.results;
    if (sets.isNotEmpty) {
      widget.store.record(CircuitEntry(
        start: _start,
        plan: widget.plan.name,
        seconds: _session.elapsed.round(),
        sets: List.of(sets),
        complete: complete,
      ));
    }
    widget.sound.play(Sfx.levelDone);
    _say([
      complete ? 'Geschafft!' : 'Training beendet.',
      _resultText,
      if (VoiceEar.instance.works) 'Sag nochmal oder fertig.',
    ].join(' '));
  }

  String get _resultText {
    final n = _session.results.length;
    if (n == 0) return 'Beim nächsten Mal klappt es bestimmt.';
    return 'Du hast ${n == 1 ? 'eine Übung' : '$n Übungen'} gemacht und '
        '${circuitMinutes(_session.elapsed.round())} trainiert.';
  }

  /// Der Zurück-Knopf unterbricht erst, danach beendet er das Training.
  void _leave() {
    if (!_begun || (_session.paused && _session.results.isEmpty)) {
      Navigator.of(context).pop();
    } else if (_session.paused) {
      _finish(complete: false);
    } else {
      _session.pause();
    }
  }

  bool _onText(String text) {
    final word = CircuitWord.parse(text);
    if (word == null || !_begun) return false;
    if (_clock - _lastCommand < _commandGap) return false;
    if (!_command(word)) return false;
    _lastCommand = _clock;
    return true;
  }

  /// Liefert false, wenn der Befehl gerade nicht passt.
  bool _command(CircuitWord word) {
    if (_done) {
      switch (word) {
        case CircuitWord.again:
          _keepAwake(true);
          setState(_newSession);
        case CircuitWord.done || CircuitWord.quit:
          Navigator.of(context).pop();
        default:
          return false;
      }
      return true;
    }
    final paused = _session.paused;
    final working = _session.phase == CircuitPhase.work;
    // „Fertig“ gibt es nur in einer Übung, sonst wäre unklar, was gemeint ist.
    if (word == CircuitWord.done && (paused || !working)) return false;
    if (word == CircuitWord.pause && paused) return false;
    setState(() {
      switch (word) {
        case CircuitWord.next || CircuitWord.done:
          _session.next();
        case CircuitWord.pause:
          _session.pause();
        case CircuitWord.skip:
          _session.skip();
        case CircuitWord.again:
          _session.again();
        case CircuitWord.easier:
          _session.easier();
        case CircuitWord.explain:
          _session.explain();
        case CircuitWord.quit:
          _leave();
      }
      _checkDone();
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height;
    final unit = size.shortestSide / 100;
    return PopScope(
      canPop: _done || !_begun,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(_leave);
      },
      child: Scaffold(
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          decoration: BoxDecoration(gradient: _background),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(unit * 2),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_done)
                    _fit(_donePanel(), 560)
                  else
                    Flex(
                      direction: wide ? Axis.horizontal : Axis.vertical,
                      children: [
                        Expanded(
                          flex: wide ? 5 : 4,
                          child: Padding(
                            padding: EdgeInsets.all(unit * 3),
                            child: ExerciseFigure(
                              _session.exercise,
                              animate: !_session.paused && !_session.holding,
                            ),
                          ),
                        ),
                        Expanded(flex: 5, child: _fit(_runPanel(), 600)),
                      ],
                    ),
                  Align(
                    alignment: Alignment.topLeft,
                    child: IconButton.filled(
                      tooltip: _done ? 'Zurück' : 'Unterbrechen',
                      iconSize: unit * 6,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black38,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded),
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

  LinearGradient get _background => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: _session.paused
            ? const [Color(0xFF546E7A), Color(0xFF263238)]
            : switch (_session.phase) {
                CircuitPhase.work => const [
                    Color(0xFF2E7D4F),
                    Color(0xFF123F35)
                  ],
                CircuitPhase.done => const [
                    Color(0xFF1F6B53),
                    Color(0xFF12323F)
                  ],
                _ => const [Color(0xFF2A6F97), Color(0xFF14304A)],
              },
      );

  Widget _fit(Widget child, double width) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(width: width, child: child),
        ),
      );

  static const _white = TextStyle(color: Colors.white, height: 1.2);

  Widget _runPanel() {
    final s = _session;
    final e = s.exercise;
    final work = s.phase == CircuitPhase.work;
    final reps = work && !e.timed;
    final big = s.paused
        ? 'Pause'
        : reps && !s.holding
            ? '${s.amount} ×'
            : '${s.secondsShown}';
    final status = s.paused
        ? 'Unterbrochen'
        : work
            ? s.holding
                ? 'Gleich weiter …'
                : s.secondSide
                    ? 'Jetzt das andere Bein!'
                    : 'Los!'
            : s.phase == CircuitPhase.ready
                ? 'Mach dich bereit!'
                : 'Pause – als Nächstes:';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          [
            if (widget.plan.rounds > 1)
              'Runde ${s.round} von ${widget.plan.rounds}',
            'Übung ${s.stepInRound} von ${widget.plan.steps.length}',
          ].join(' · '),
          style: _white.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: s.position / s.total,
            minHeight: 12,
            backgroundColor: Colors.white24,
            color: Colors.amber,
          ),
        ),
        const SizedBox(height: 16),
        Text(status, style: _white.copyWith(fontSize: 28)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            work ? e.label : e.spoken(s.amount),
            style: _white.copyWith(fontSize: 46, fontWeight: FontWeight.w900),
          ),
        ),
        Text(
          big,
          style: _white.copyWith(
            fontSize: 130,
            height: 1.1,
            fontWeight: FontWeight.w900,
            color: Colors.amber,
          ),
        ),
        SizedBox(
          height: 78,
          child: Center(
            child: Text(
              e.hint,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: _white.copyWith(fontSize: 21, color: Colors.white70),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _button(
                reps && !s.paused ? 'Fertig!' : 'Weiter',
                () => _command(CircuitWord.next),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: s.paused
                  ? _button('Beenden', () => _command(CircuitWord.quit),
                      main: false)
                  : _button('Pause', () => _command(CircuitWord.pause),
                      main: false),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            _small('Nochmal', Icons.replay_rounded, CircuitWord.again),
            _small('Leichter', Icons.trending_down_rounded, CircuitWord.easier),
            _small('Erklären', Icons.help_outline_rounded, CircuitWord.explain),
            _small('Überspringen', Icons.skip_next_rounded, CircuitWord.skip),
          ],
        ),
        _voice(s.paused
            ? 'Sag „Weiter“ oder „Beenden“.'
            : reps
                ? 'Sag „Weiter“, wenn du fertig bist.'
                : 'Sag „Weiter“, „Pause“ oder „Leichter“.'),
      ],
    );
  }

  Widget _voice(String hint) => VoiceListener(
        // Bleibt beim Wechsel zum Ergebnis dieselbe Leiste.
        key: _voiceKey,
        words: () => CircuitWord.hints,
        hint: _talking ? '' : hint,
        active: !_dozing,
        muted: _talking,
        patience: const Duration(minutes: 45),
        onText: _onText,
      );

  final _voiceKey = GlobalKey();

  Widget _button(String label, VoidCallback onPressed, {bool main = true}) =>
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: main ? Colors.amber : Colors.white24,
          foregroundColor: main ? circuitDark : Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 18),
          textStyle: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
        ),
        onPressed: onPressed,
        child: Text(label),
      );

  Widget _small(String label, IconData icon, CircuitWord word) =>
      TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontSize: 18),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        ),
        onPressed: () => _command(word),
        icon: Icon(icon, size: 24),
        label: Text(label),
      );

  Widget _donePanel() {
    final sets = _session.results;
    final totals = CircuitEntry(
      start: _start,
      plan: '',
      seconds: 0,
      sets: sets,
      complete: true,
    ).totals;
    final monday = mondayOf(DateTime.now());
    final week =
        widget.store.log.where((e) => !e.start.isBefore(monday)).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          sets.isEmpty ? Icons.favorite_rounded : Icons.emoji_events_rounded,
          size: 96,
          color: Colors.amber,
        ),
        Text(
          _complete && sets.isNotEmpty ? 'Geschafft!' : 'Training beendet',
          style: _white.copyWith(fontSize: 46, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          _resultText,
          textAlign: TextAlign.center,
          style: _white.copyWith(fontSize: 25),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final MapEntry(key: e, value: n) in totals.entries)
              Container(
                width: 100,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: circuitTile,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 62,
                      child: ExerciseFigure(e, animate: false),
                    ),
                    Text(
                      e.short(n),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: circuitDark,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (sets.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            week == 1
                ? 'Dein erstes Training in dieser Woche!'
                : 'Schon $week Trainings in dieser Woche!',
            style: _white.copyWith(fontSize: 22, color: Colors.amber),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _button('Nochmal', () => _command(CircuitWord.again),
                  main: false),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _button('Fertig', () => _command(CircuitWord.done)),
            ),
          ],
        ),
        _voice('Sag „Nochmal“ oder „Fertig“.'),
      ],
    );
  }
}
