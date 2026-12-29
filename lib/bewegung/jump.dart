import 'dart:math';

import 'body.dart';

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

/// Eine Landung nach einem Sprung.
class Landing {
  const Landing(this.time, {required this.height, this.aim = 0});

  /// Aufnahmezeit des Bildes.
  final double time;

  /// Höchster Punkt des Sprungs, in Beinlängen.
  final double height;

  /// Welcher Arm beim Sprung zur Seite zeigte: -1 links im Bild, 1 rechts,
  /// 0 keiner oder beide.
  final int aim;
}

/// Meldet jede Landung mit Sprunghöhe und Richtung des Arms.
class JumpTracker {
  static const _takeOff = 0.06;

  /// Kleinere Hüpfer sind nur Schritte zur Seite.
  static const _minHeight = 0.08;

  /// Länger ist niemand in der Luft; dann steht das Kind nur woanders.
  static const _maxAir = 1.2;

  final _detector = JumpDetector();
  double? _start;
  double _peak = 0;
  int _aim = 0;
  int _seen = 0;

  double get rise => _detector.rise;
  bool get airborne => _start != null;

  Landing? feed(BodyFrame f) {
    _detector.feed(f);
    final start = _start;
    if (start == null) {
      if (rise > _takeOff) {
        _start = f.time;
        _peak = rise;
        _aim = _seen = 0;
        _look(f);
      }
      return null;
    }
    _peak = max(_peak, rise);
    if (rise > max(0.03, _peak * 0.35)) {
      _look(f);
      return null;
    }
    _start = null;
    if (_peak < _minHeight || f.time - start > _maxAir) return null;
    return Landing(
      f.time,
      height: _peak,
      aim: _seen > 0 && _aim.abs() * 3 >= _seen ? _aim.sign : 0,
    );
  }

  void _look(BodyFrame f) {
    final side = armSide(f);
    if (side == null) return;
    _seen++;
    _aim += side;
  }
}

/// Zeigt ein Arm zur Seite? -1 links im Bild, 1 rechts, 0 keiner oder beide,
/// null: nicht zu erkennen. Es zählt nur die Lage im Bild, denn im
/// Spiegelbild sind linke und rechte Hand leicht zu verwechseln.
int? armSide(BodyFrame f) {
  final shoulder = f.shoulder, torso = f.torso;
  final hands = [
    for (final j in const [Joint.leftWrist, Joint.rightWrist])
      if (f.at(j) case final p?) p,
  ];
  if (shoulder == null || torso == null || hands.isEmpty) return null;
  var side = 0;
  for (final h in hands) {
    final d = (h - shoulder) / torso;
    if (d.dy > -0.5 && d.dx.abs() > 0.75) side += d.dx.sign.toInt();
  }
  return side.sign;
}
