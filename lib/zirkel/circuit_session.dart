import 'circuit_plan.dart';
import 'exercises.dart';

enum CircuitPhase { ready, work, rest, done }

/// Ein laufendes Training: führt durch Übungen, Pausen und Runden und sagt
/// an, was zu tun ist. Die Zeit kommt von außen über [tick].
class CircuitSession {
  CircuitSession(
    this.plan, {
    required this.say,
    required this.beep,
    required this.canListen,
  });

  /// Vorlauf vor der ersten Übung.
  static const readySeconds = 10.0;

  /// Zeit zum Wechseln der Seite und zum Weitermachen nach einer
  /// Unterbrechung.
  static const _leadIn = 3.0;

  /// Kürzere Übungen auf Zeit zählen nicht.
  static const _minSeconds = 5;

  /// Ohne Reaktion so lange auf „Weiter“ warten.
  static const _patience = 180.0;

  static const _praise = ['Super!', 'Klasse!', 'Stark!', 'Toll gemacht!'];

  final CircuitPlan plan;
  final void Function(String text) say;

  /// Ein Ton für 3, 2, 1.
  final void Function() beep;

  /// Hört das Gerät zu? Sonst muss man tippen.
  final bool Function() canListen;

  CircuitPhase phase = CircuitPhase.ready;
  bool paused = false;

  /// Solange die Stimme spricht, endet keine Pause: Man soll die nächste
  /// Übung erst zu Ende hören.
  bool talking = false;

  /// Restzeit der Pause oder der Übung auf Zeit.
  double left = readySeconds;

  /// Trainingszeit ohne Unterbrechungen.
  double elapsed = 0;

  /// So lange läuft die Übung schon.
  double _worked = 0;

  /// Steht die Uhr kurz still, z. B. beim Seitenwechsel?
  double _hold = 0;
  bool _reminded = false;

  /// Leichter gemachte Schritte, auch für spätere Runden.
  final Map<int, int> _amounts = {};
  final Set<Exercise> _explained = {};
  final List<CircuitStep> results = [];

  /// Laufende Nummer über alle Runden.
  int position = 0;

  int get total => plan.steps.length * plan.rounds;
  int get _index => position % plan.steps.length;
  int get round => position ~/ plan.steps.length + 1;
  int get stepInRound => _index + 1;

  Exercise get exercise => plan.steps[_index].exercise;
  int get amount => _amounts[_index] ?? plan.steps[_index].amount;

  /// Restzeit der laufenden Seite bzw. der Übung, für die große Anzeige.
  int get secondsShown {
    if (_hold > 0) return _hold.ceil();
    if (phase == CircuitPhase.work &&
        exercise.unit == Unit.secondsPerSide &&
        left > amount) {
      return (left - amount).ceil();
    }
    return left.ceil();
  }

  bool get holding => _hold > 0;
  bool get secondSide =>
      phase == CircuitPhase.work &&
      exercise.unit == Unit.secondsPerSide &&
      left <= amount;

  void begin() => say('Los geht es mit ${plan.name}. ${_announce('Zuerst')}');

  /// „Als Nächstes: 10 Kniebeugen.“, beim ersten Mal mit Erklärung.
  String _announce(String intro) => [
        '$intro: ${exercise.spoken(amount)}.',
        if (_explained.add(exercise)) exercise.hint,
      ].join(' ');

  void tick(double dt) {
    // In kleinen Schritten, damit nach einem Ruckler keine Ansage fehlt.
    for (var rest = dt; rest > 0; rest -= 0.1) {
      _step(rest < 0.1 ? rest : 0.1);
    }
  }

  void _step(double dt) {
    if (paused || phase == CircuitPhase.done) return;
    elapsed += dt;
    if (_hold > 0) {
      _countdown(_hold, _hold -= dt);
      return;
    }
    if (phase != CircuitPhase.work) {
      if (talking && left - dt < _leadIn) return;
      _countdown(left, left -= dt);
      if (left <= 0) _startWork();
      return;
    }
    _worked += dt;
    if (!exercise.timed) {
      if (!_reminded && _worked > 8 + exercise.secondsFor(amount) * 1.5) {
        _reminded = true;
        say(canListen()
            ? 'Sag weiter, wenn du fertig bist.'
            : 'Tippe auf Weiter, wenn du fertig bist.');
      }
      if (_worked > _patience) {
        _pause('Ich mache mal Pause.');
      }
      return;
    }
    final before = left;
    left -= dt;
    final whole = exercise.secondsFor(amount);
    bool passed(double t) => before > t && left <= t;
    if (left <= 0) {
      _complete(amount);
    } else if (exercise.unit == Unit.secondsPerSide && passed(whole / 2)) {
      _hold = _leadIn + 1;
      say('Wechsel! Jetzt das andere Bein.');
    } else if (exercise.unit == Unit.seconds &&
        whole >= 20 &&
        passed(whole / 2)) {
      say('Halbzeit!');
    } else if (whole >= 15 && passed(5)) {
      say('Noch 5 Sekunden!');
    } else {
      _countdown(before, left);
    }
  }

  void _countdown(double before, double after) {
    for (final t in const [3, 2, 1]) {
      if (before > t && after <= t) beep();
    }
  }

  void _startWork() {
    phase = CircuitPhase.work;
    _worked = 0;
    _hold = 0;
    _reminded = false;
    left = exercise.timed ? exercise.secondsFor(amount) : 0;
    say('Los!');
  }

  void _complete(int? done) {
    if (done != null) results.add(CircuitStep(exercise, done));
    final praise =
        done == null ? 'Okay.' : _praise[results.length % _praise.length];
    final lastRound = round;
    position++;
    if (position >= total) {
      position = total - 1;
      phase = CircuitPhase.done;
      return;
    }
    phase = CircuitPhase.rest;
    left = plan.rest.toDouble();
    _hold = 0;
    say([
      praise,
      if (round != lastRound)
        'Runde $lastRound ist geschafft. ${_announce('Runde $round beginnt mit')}'
      else
        _announce('Als Nächstes'),
    ].join(' '));
  }

  /// Weiter: beendet Übung, Pause oder Unterbrechung.
  void next() {
    if (paused) return resume();
    switch (phase) {
      case CircuitPhase.ready || CircuitPhase.rest:
        _startWork();
      case CircuitPhase.work when exercise.timed:
        // Früher aufgehört: Es zählt, was geschafft wurde.
        final whole = exercise.secondsFor(amount);
        final share = exercise.unit == Unit.secondsPerSide ? 2 : 1;
        final done = (whole - left) ~/ share;
        _complete(done >= _minSeconds ? done : null);
      case CircuitPhase.work:
        _complete(amount);
      case CircuitPhase.done:
        break;
    }
  }

  /// Lässt die laufende oder die angekündigte Übung aus.
  void skip() {
    if (phase == CircuitPhase.done) return;
    paused = false;
    _complete(null);
  }

  /// In der Übung von vorn, in der Pause noch einmal die letzte Übung.
  void again() {
    if (phase == CircuitPhase.done) return;
    paused = false;
    if (phase == CircuitPhase.rest) position--;
    phase = CircuitPhase.ready;
    left = _leadIn + 2;
    _hold = 0;
    say('Nochmal: ${exercise.spoken(amount)}.');
  }

  void easier() {
    if (phase == CircuitPhase.done) return;
    final lighter = exercise.lighter(amount);
    if (lighter == null) {
      say('Weniger geht nicht. ${exercise.easier}');
      return;
    }
    final change = exercise.secondsFor(amount) - exercise.secondsFor(lighter);
    _amounts[_index] = lighter;
    if (phase == CircuitPhase.work && exercise.timed) {
      left = left - change < 1 ? 1 : left - change;
    }
    say('Gut, nur ${exercise.spoken(lighter)}. ${exercise.easier}');
  }

  void explain() {
    if (phase != CircuitPhase.done) {
      say('${exercise.hint} Leichter geht es so: ${exercise.easier}');
    }
  }

  void pause() => _pause('Pause.');

  void _pause(String intro) {
    if (paused || phase == CircuitPhase.done) return;
    paused = true;
    say(canListen()
        ? '$intro Sag weiter, wenn es weitergehen soll, oder beenden.'
        : '$intro Tippe auf Weiter, wenn es weitergehen soll.');
  }

  void resume() {
    if (!paused) return;
    paused = false;
    _worked = 0;
    if (phase == CircuitPhase.work) _hold = _leadIn;
    say('Weiter geht es!');
  }
}
