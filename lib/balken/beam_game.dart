import 'dart:math';

import '../bewegung/body.dart';
import '../bewegung/move_progress.dart';

/// Wie hoch ein Balken ist. In jeder Runde kommen alle drei vor.
enum BeamHeight {
  low(1, lift: 0.05, height: 0.1),
  middle(2, lift: 0.09, height: 0.19),
  high(3, lift: 0.14, height: 0.28);

  const BeamHeight(this.logs, {required this.lift, required this.height});

  /// So viele Hölzer liegen übereinander.
  final int logs;

  /// So hoch müssen die Füße mindestens, in Beinlängen.
  final double lift;

  /// Gezeichnete Höhe, in Beinlängen.
  final double height;
}

/// Wie schnell die Balken kommen und wie genau das Kind springen muss.
enum BeamTier implements MoveTier {
  beginner('Anfänger', 'Die Balken kommen langsam',
      strength: 1, window: 0.4, travel: 3, gap: (3.0, 3.4)),
  skilled('Geübt', 'Schnellere Balken mit ungleichen Abständen',
      strength: 1.2, window: 0.28, travel: 2.4, gap: (2.0, 3.0)),
  pro('Profi', 'Schnelle, höhere Balken: Spring hoch und genau',
      strength: 1.4, window: 0.18, travel: 1.8, gap: (1.6, 2.6));

  const BeamTier(
    this.label,
    this.rule, {
    required this.strength,
    required this.window,
    required this.travel,
    required this.gap,
  });

  @override
  final String label;
  @override
  final String rule;

  /// Um so viel höher als beim Anfänger sind alle Balken.
  final double strength;

  /// So viele Sekunden vor oder nach dem Balken darf das Kind in der Luft
  /// sein.
  final double window;

  /// So lange ist ein Balken zu sehen, bis er an den Füßen ist (Sekunden).
  final double travel;

  /// Kürzester und längster Abstand zweier Balken (Sekunden).
  final (double, double) gap;

  double liftFor(BeamHeight h) => h.lift * strength;
  double heightFor(BeamHeight h) => h.height * strength;
}

/// Erkennt, wie hoch das Kind gerade springt.
class JumpDetector {
  /// So schnell passt sich der Boden an, wenn das Kind anders steht
  /// (Sekunden).
  static const _settle = 0.6;

  double? _leg;
  double? _ankle;
  double? _hip;
  double? _time;

  /// Wie weit die Füße über dem Boden sind, in Beinlängen.
  double rise = 0;

  void feed(BodyFrame f) {
    final hip = f.hip?.dy;
    if (hip == null) return;
    if (f.leg case final l?) _leg = _leg == null ? l : _leg! * 0.95 + l * 0.05;
    final leg = _leg;
    if (leg == null) return;

    final l = f.at(Joint.leftAnkle)?.dy, r = f.at(Joint.rightAnkle)?.dy;
    // Der tiefere Fuß zählt: Ein Bein heben ist kein Sprung.
    final ankle = l == null || r == null ? null : min(l, r);
    _hip ??= hip;
    _ankle ??= ankle;
    final hipRise = (hip - _hip!) / leg;
    if (ankle == null || _ankle == null) {
      // Verwischte Füße: Dann verrät die Hüfte den Sprung.
      rise = hipRise;
    } else {
      final feet = (ankle - _ankle!) / leg;
      // Die Hüfte muss mit nach oben, sonst wackeln nur die Punkte.
      rise = hipRise > feet * 0.3 ? feet : min(feet, 0);
    }

    final dt = _time == null ? 0.0 : (f.time - _time!).clamp(0.0, 0.2);
    _time = f.time;
    // Am Boden schnell nachführen, in der Luft fast gar nicht.
    final k = dt / (rise > 0.04 ? _settle * 5 : _settle);
    _hip = _hip! + (hip - _hip!) * k;
    if (ankle != null) _ankle = _ankle! + (ankle - _ankle!) * k;
  }
}

/// Ein Holzbalken auf dem Band.
class Beam {
  Beam(this.at, [this.height = BeamHeight.low]);

  final BeamHeight height;

  /// Wann er an den Füßen ist (Spielzeit).
  double at;

  /// Übersprungen? null: noch offen.
  bool? cleared;

  /// Hat das Kind den Balken erwischt? Der Tipp dazu kommt etwas später.
  bool hit = false;
}

/// Was bei einem Balken herausgekommen ist.
enum BeamResult {
  cleared('Super!'),
  tooEarly('Spring etwas später!'),
  tooLate('Spring etwas früher!'),
  tooLow('Spring noch höher!'),
  none('Hüpf über den Balken!');

  const BeamResult(this.tip);
  final String tip;
}

/// Spielregeln: Balken kommen, das Kind muss rechtzeitig in der Luft sein.
class BeamGame {
  BeamGame(this.tier, this.count, {int? seed}) {
    final random = Random(seed);
    final (lo, hi) = tier.gap;
    // Alle Höhen gleich oft, bunt gemischt; zum Einstieg eine niedrige.
    const heights = BeamHeight.values;
    final mix = [
      for (var i = 1; i < count; i++) heights[i % heights.length],
    ]..shuffle(random);
    var t = tier.travel + 0.8;
    for (final height in [BeamHeight.low, ...mix]) {
      beams.add(Beam(t, height));
      t += lo + (hi - lo) * random.nextDouble();
    }
  }

  /// So lange nach dem Balken warten wir noch auf einen späten Sprung.
  static const _late = 0.6;

  final BeamTier tier;
  final int count;
  final List<Beam> beams = [];

  /// Spielzeit und Höhe der letzten Sekunden.
  final List<(double, double)> _rises = [];

  List<bool> get results => [
        for (final b in beams)
          if (b.cleared case final c?) c,
      ];

  bool get over => beams.every((b) => b.cleared != null);

  /// Nach einer Pause: Die offenen Balken kommen wieder von vorn.
  void resume(double now) {
    final open = beams.where((b) => b.cleared == null);
    if (open.isEmpty) return;
    final shift = now + tier.travel + 0.8 - open.first.at;
    for (final b in open) {
      b
        ..at += shift
        ..hit = false;
    }
    _rises.clear();
  }

  /// Meldet, wie hoch das Kind zur Spielzeit [time] war.
  void rise(double time, double height) {
    _rises.add((time, height));
    _rises.removeWhere((r) => r.$1 < time - 2.5);
  }

  double _best(double from, double to) => _rises
      .where((r) => r.$1 >= from && r.$1 <= to)
      .fold(0.0, (m, r) => max(m, r.$2));

  /// Prüft den nächsten Balken; liefert ein Ergebnis, wenn es feststeht.
  BeamResult? update(double now) {
    final open = beams.where((b) => b.cleared == null);
    if (open.isEmpty) return null;
    final b = open.first;
    final lift = tier.liftFor(b.height);
    final from = b.at - tier.window, to = b.at + tier.window;
    if (now < b.at) return null;
    if (!b.hit && _best(from, to) >= lift) {
      b.cleared = true;
      return BeamResult.cleared;
    }
    // Die Kamera hinkt etwas nach.
    if (now > to + 0.1) b.hit = true;
    if (now < b.at + _late) return null;
    b
      ..cleared = false
      ..hit = true;
    if (_best(to, now) >= lift) return BeamResult.tooLate;
    if (_best(b.at - 1, from) >= lift) return BeamResult.tooEarly;
    return _best(from, to) >= lift * 0.45 ? BeamResult.tooLow : BeamResult.none;
  }
}
