import 'dart:math';
import 'dart:ui';

import '../bewegung/body.dart';
import '../bewegung/move_progress.dart';

/// Wie genau ein Hampelmann sein muss. Jedes Profil hat seine eigene Stufe.
///
/// Hände in Rumpflängen über der Nase, Füße in Beinlängen auseinander.
enum JackTier implements MoveTier {
  beginner('Anfänger', 'Hände bis zum Kopf, Beine auseinander',
      hands: -0.1, open: 0.55, closed: 0.48),
  skilled('Geübt', 'Hände über den Kopf, Beine weit auseinander',
      hands: 0.1, open: 0.67, closed: 0.45, lag: 0.35),
  pro('Profi', 'Arme gestreckt, Beine ganz weit, Füße ganz zu',
      hands: 0.3, open: 0.85, closed: 0.35, lag: 0.2);

  const JackTier(
    this.label,
    this.rule, {
    required this.hands,
    required this.open,
    required this.closed,
    this.lag,
  });

  @override
  final String label;
  @override
  final String rule;
  final double hands;
  final double open;
  final double closed;

  /// So viele Sekunden dürfen Arme und Beine versetzt sein; null: egal.
  final double? lag;
}

/// Was an einem Hampelmann noch nicht stimmt, als Tipp für das Kind.
enum JackFlaw {
  noLegs('Spring mit den Beinen mit!'),
  noArms('Nimm die Arme mit!'),
  feet('Beine weiter auseinander!'),
  hands('Hände noch höher!'),
  close('Füße wieder zusammen!'),
  together('Arme und Beine zusammen!');

  const JackFlaw(this.tip);
  final String tip;
}

/// Ein fertiger Versuch.
class Jack {
  const Jack({
    required this.hands,
    required this.open,
    required this.closed,
    required this.lag,
    required this.flaws,
  });

  /// Messwerte in denselben Einheiten wie bei [JackTier].
  final double hands;
  final double open;
  final double closed;
  final double lag;
  final List<JackFlaw> flaws;

  bool get clean => flaws.isEmpty;

  /// Nur Arme oder nur Beine: Das war noch kein Hampelmann.
  bool get counts =>
      !flaws.contains(JackFlaw.noArms) && !flaws.contains(JackFlaw.noLegs);
}

/// Zählt Hampelmänner: zu – auf – zu.
class JackCounter {
  JackCounter(this.tier);

  final JackTier tier;

  // Grenzen, die nur sagen, wo die Bewegung gerade ist.
  static const _armsUp = 0.1; // Hände über der Schulter
  static const _armsDown = -0.5; // Hände unter der Brust
  static const _feetOpen = 0.5;
  static const _feetClosed = 0.48;

  /// So lange werden kurz verwischte Punkte überbrückt.
  static const _hold = 0.2;

  final Map<Joint, (Offset, double)> _last = {};
  bool _started = false;
  bool _moving = false;
  bool _closedNow = false;

  /// Beim letzten Mal kamen die Füße nicht zusammen.
  bool _stayedOpen = false;

  double? _leg;
  double _start = 0;
  double _maxHands = -9;
  double _maxSpread = 0;
  double _minClosed = 9;
  double? _armsAt;
  double? _feetAt;
  double? _downAt;

  /// Steht das Kind gerade mit Füßen zusammen und Armen unten?
  bool get closedNow => _closedNow;

  /// Liefert einen Versuch, sobald das Kind wieder unten ist.
  Jack? feed(BodyFrame f) {
    final t = f.time, torso = f.torso, shoulder = f.shoulder;
    if (torso == null || shoulder == null) return null;
    for (final j in Joint.values) {
      if (f.at(j) case final p?) _last[j] = (p, t);
    }
    Offset? at(Joint j) {
      final l = _last[j];
      return l != null && t - l.$2 <= _hold ? l.$1 : null;
    }

    final lw = at(Joint.leftWrist), rw = at(Joint.rightWrist);
    final la = at(Joint.leftAnkle), ra = at(Joint.rightAnkle);
    if (lw == null || rw == null || la == null || ra == null) return null;
    // Geglättet, weil angewinkelte Beine im Sprung kürzer aussehen.
    if (f.leg case final l?) _leg = _leg == null ? l : _leg! * 0.9 + l * 0.1;
    final leg = _leg;
    if (leg == null) return null;

    final y = min(lw.dy, rw.dy);
    final arm = (y - shoulder.dy) / torso;
    final nose = at(Joint.nose);
    final hands = nose == null ? arm - 0.45 : (y - nose.dy) / torso;
    final spread = (la.dx - ra.dx).abs() / leg;
    _closedNow = arm < _armsDown && spread < _feetClosed;

    if (!_started) {
      _started = _closedNow;
      return null;
    }
    if (!_moving) {
      if (_closedNow) return null;
      _moving = true;
      _start = t;
      _maxHands = -9;
      _maxSpread = 0;
      _minClosed = 9;
      _armsAt = _feetAt = _downAt = null;
    }
    _maxHands = max(_maxHands, hands);
    _maxSpread = max(_maxSpread, spread);
    if (arm > _armsUp) _armsAt ??= t;
    if (spread > _feetOpen) _feetAt ??= t;
    if (t - _start > 5) {
      _started = _moving = _stayedOpen = false;
      return null;
    }

    if (_armsAt != null && arm < _armsDown) {
      // Den Füßen kurz Zeit geben, auch zusammenzukommen.
      _downAt ??= t;
      _minClosed = min(_minClosed, spread);
      if (spread < tier.closed || t - _downAt! > 0.3) return _finish(spread);
    } else if (_downAt != null) {
      return _finish(spread); // Die Arme gehen schon wieder hoch.
    } else if (_closedNow) {
      if (_feetAt != null && !_stayedOpen) {
        _minClosed = spread;
        return _finish(spread);
      }
      _moving = _stayedOpen = false; // nur gewackelt
    }
    return null;
  }

  Jack _finish(double spread) {
    final lag = _armsAt != null && _feetAt != null && !_stayedOpen
        ? _armsAt! - _feetAt!
        : 0.0;
    final flaws = [
      if (_armsAt == null)
        JackFlaw.noArms
      else if (_maxSpread < _feetClosed)
        JackFlaw.noLegs
      else if (_maxSpread < tier.open)
        JackFlaw.feet,
      if (_armsAt != null && _maxHands < tier.hands) JackFlaw.hands,
      if (_minClosed >= tier.closed) JackFlaw.close,
      if (tier.lag case final limit? when lag.abs() > limit) JackFlaw.together,
    ];
    _moving = false;
    _stayedOpen = spread >= _feetClosed;
    return Jack(
      hands: _maxHands,
      open: _maxSpread,
      closed: _minClosed,
      lag: lag,
      flaws: flaws,
    );
  }
}
