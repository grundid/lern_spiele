import 'dart:math';

import '../bewegung/jump.dart';
import '../bewegung/move_progress.dart';

/// Wie schnell der Puck ankommt und wie genau das Kind springen muss. Jedes
/// Kind wählt seine eigene Stufe, so ist das Spiel auch zwischen Großen und
/// Kleinen spannend.
enum PuckTier implements MoveTier {
  beginner('Anfänger', 'Der Puck kommt langsam, ein Kreis zeigt, wohin',
      slow: 3.2, fast: 1.9, window: 0.45, reach: 0.5, marker: true),
  skilled('Geübt', 'Der Puck ist schneller, du musst genauer springen',
      slow: 2.7, fast: 1.5, window: 0.32, reach: 0.4, marker: true),
  pro('Profi', 'Sehr schnell und ohne Kreis: Schau genau hin',
      slow: 2.3, fast: 1.2, window: 0.24, reach: 0.32, marker: false);

  const PuckTier(
    this.label,
    this.rule, {
    required this.slow,
    required this.fast,
    required this.window,
    required this.reach,
    required this.marker,
  });

  @override
  final String label;
  @override
  final String rule;

  /// So lange sieht man den Puck kommen, nach einem kleinen und nach einem
  /// hohen Sprung (Sekunden).
  final double slow;
  final double fast;

  /// So viele Sekunden vor oder nach dem Puck darf das Kind landen.
  final double window;

  /// So weit neben den Füßen darf der Puck sein, in Beinlängen.
  final double reach;

  /// Zeigt ein Kreis, wo der Puck ankommt?
  final bool marker;
}

/// Ein Schuss. Quer über das Feld zählt -1 (links im Bild) bis 1 (rechts).
class PuckShot {
  const PuckShot({
    required this.from,
    this.aim = 0,
    this.power = 0,
    this.soft = false,
  });

  /// Wo der Puck getroffen wurde.
  final double from;

  /// Richtung: -1 links, 0 geradeaus, 1 rechts.
  final int aim;

  /// Tempo von 0 bis 1, je nach Sprunghöhe.
  final double power;

  /// Aus dem Stand ins Spiel gebracht: recht langsam.
  final bool soft;

  /// So weit wandert der Puck zur Seite, bis er drüben ist.
  static const _drift = 1.1;

  /// Kleine Hüpfer und ganz hohe Sprünge, in Beinlängen.
  static const _low = 0.08, _high = 0.4;

  static double powerFor(double height) =>
      ((height - _low) / (_high - _low)).clamp(0.0, 1.0);

  /// Seitliche Lage nach dem Anteil [s] des Weges. An den Seiten prallt der
  /// Puck ab.
  double x(double s) {
    final v = from + aim * _drift * s;
    return v > 1
        ? 2 - v
        : v < -1
            ? -2 - v
            : v;
  }

  /// Bei diesem Anteil des Weges trifft der Puck die Seite, sonst null.
  double? get wallAt {
    if (aim == 0) return null;
    final s = (1 - from * aim) / _drift;
    return s < 1 ? s : null;
  }

  Map<String, Object?> toJson() => {'x': from, 'a': aim, 'p': power, 's': soft};

  /// Der Schuss aus Sicht des anderen Kindes: Beide stehen sich gegenüber,
  /// deshalb sind links und rechts vertauscht. Null bei Unsinn.
  static PuckShot? fromOther(Map<String, Object?> json) {
    final x = json['x'], a = json['a'], p = json['p'];
    if (x is! num || a is! int || p is! num) return null;
    if (!x.isFinite || !p.isFinite) return null;
    return PuckShot(
      from: -x.toDouble().clamp(-1.0, 1.0),
      aim: -a.sign,
      power: p.toDouble().clamp(0.0, 1.0),
      soft: json['s'] == true,
    );
  }
}

enum PuckPhase {
  /// Der Puck liegt vor den eigenen Füßen.
  resting,

  /// Er kommt auf das Kind zu.
  coming,

  /// Er fliegt zum anderen Kind oder ist dort.
  away,
}

/// Was mit einem ankommenden Puck passiert ist.
enum PuckResult {
  stopped('Zu früh! Spring noch mal drauf!'),
  tooLate('Spring etwas früher!'),
  wrongPlace('Geh hin zum Puck!'),
  missed('Spring auf den Puck!');

  const PuckResult(this.tip);
  final String tip;
}

/// Die eigene Hälfte des Spielfelds. Das Gerät, auf das der Puck zufliegt,
/// entscheidet allein, was passiert, und schickt nur das Ergebnis. So stören
/// Verzögerungen im Netz nicht, und die Uhren dürfen verschieden gehen.
class PuckGame {
  PuckGame({required this.tier, required this.goal, required bool serves})
      : phase = serves ? PuckPhase.resting : PuckPhase.away;

  /// Noch früher gelandet: Der Sprung hat mit diesem Puck nichts zu tun.
  static const _early = 0.8;

  /// So lange nach dem Fenster warten wir noch auf die Kamera.
  static const _slack = 0.2;

  /// So lange rollt der Puck von der Bande zurück vor die Füße.
  static const _rollBack = 0.7;

  /// Diesen Anteil des Weges sieht das schießende Kind, den Rest das andere.
  static const _own = 0.3;

  final PuckTier tier;

  /// So viele Punkte braucht man zum Sieg.
  final int goal;

  PuckPhase phase;
  int points = 0;
  int misses = 0;

  PuckShot? _shot;
  double _since = -10;
  double _restX = 0;
  bool _fromWall = false;
  bool _stop = false;
  bool _offPlace = false;
  bool _late = false;
  bool _wallHit = false;

  /// So oft hintereinander ist das Kind zu früh vor den Puck gesprungen und
  /// hat ihn nur gestoppt.
  int stops = 0;

  bool get over => points >= goal || misses >= goal;
  bool get won => points > misses;

  double get _travel {
    final shot = _shot;
    if (shot == null) return tier.slow;
    if (shot.soft) return tier.slow * 1.2;
    return tier.slow + (tier.fast - tier.slow) * shot.power;
  }

  double get arrival => _since + _travel;
  double get _missAt => arrival + tier.window + _slack;

  /// Wo der Puck ankommt oder liegt.
  double get targetX => phase == PuckPhase.resting ? _restX : _shot?.x(1) ?? 0;

  /// Der Schuss des anderen Kindes.
  void receive(PuckShot shot, double now) {
    if (over) return;
    _shot = shot;
    _since = now;
    phase = PuckPhase.coming;
    _stop = _offPlace = _late = _wallHit = false;
  }

  /// Nach einer Pause kommt ein fliegender Puck wieder von vorn.
  void resume(double now) {
    if (phase == PuckPhase.coming) receive(_shot!, now);
  }

  /// Das Kind ist zur Spielzeit [at] gelandet, seine Füße reichen von
  /// [left] bis [right], schon um die Reichweite vergrößert. Liefert den
  /// Schuss, wenn es den Puck getroffen hat.
  PuckShot? land(Landing l, double at,
      {required double left, required double right}) {
    final x = targetX;
    final there = x >= left && x <= right;
    if (over) return null;
    switch (phase) {
      case PuckPhase.away:
        return null;
      case PuckPhase.resting:
        if (!there || at < _since + (_fromWall ? _rollBack : 0)) return null;
        return _shoot(l, x, at, soft: true);
      case PuckPhase.coming:
        final off = at - arrival;
        if (off < -tier.window - _early) return null;
        if (off > tier.window) {
          _late = true;
        } else if (!there) {
          _offPlace = true;
        } else if (off < -tier.window) {
          _stop = true;
        } else {
          return _shoot(l, x, at, soft: false);
        }
        return null;
    }
  }

  PuckShot _shoot(Landing l, double x, double at, {required bool soft}) {
    phase = PuckPhase.away;
    _since = at;
    _wallHit = false;
    if (!soft) stops = 0;
    return _shot = PuckShot(
      from: x,
      aim: l.aim,
      power: soft ? 0 : PuckShot.powerFor(l.height),
      soft: soft,
    );
  }

  /// Prüft den ankommenden Puck; liefert ein Ergebnis, wenn es feststeht.
  PuckResult? update(double now) {
    if (phase != PuckPhase.coming || over) return null;
    if (_stop && now >= arrival) {
      _rest(now, wall: false);
      stops++;
      return PuckResult.stopped;
    }
    if (now < _missAt) return null;
    misses++;
    stops = 0;
    _rest(now, wall: true);
    return _offPlace
        ? PuckResult.wrongPlace
        : _late
            ? PuckResult.tooLate
            : PuckResult.missed;
  }

  /// Prallt der Puck gerade an der Seite ab? Einmal je Schuss wahr, und nur
  /// auf dem Gerät, das ihn dabei zeigt.
  bool hitsWall(double now) {
    final at = _shot?.wallAt;
    if (at == null || _wallHit) return false;
    final s = (now - _since) / _travel;
    final hit = switch (phase) {
      PuckPhase.resting => false,
      PuckPhase.away => at <= _own && s >= at,
      PuckPhase.coming => at > _own && _own + (1 - _own) * s >= at,
    };
    return _wallHit = hit;
  }

  void _rest(double now, {required bool wall}) {
    _restX = targetX;
    phase = PuckPhase.resting;
    _since = now;
    _fromWall = wall;
  }

  /// Soll das Kind jetzt springen?
  bool ready(double now) => switch (phase) {
        PuckPhase.resting => now >= _since + (_fromWall ? _rollBack : 0),
        // Ein Sprung dauert etwa eine halbe Sekunde.
        PuckPhase.coming => now > arrival - 0.6 && now < arrival,
        PuckPhase.away => false,
      };

  /// Seitliche Lage und Tiefe (1: an den Füßen, [near]: vorn am Bildrand,
  /// [back]: an der Bande) oder null, wenn der Puck nicht zu sehen ist.
  (double, double)? spot(double now,
      {required double near, required double back}) {
    const front = 0.94;
    switch (phase) {
      case PuckPhase.resting:
        if (!_fromWall) return (_restX, front);
        final k = ((now - _since) / _rollBack).clamp(0.0, 1.0);
        return (_restX, back + (front - back) * k);
      case PuckPhase.coming:
        final k = max(0.0, (now - _since) / _travel);
        if (k <= 1) {
          return (_shot!.x(_own + (1 - _own) * k), near + (1 - near) * k);
        }
        final b = ((now - arrival) / (_missAt - arrival)).clamp(0.0, 1.0);
        return (targetX, 1 + (back - 1) * b);
      case PuckPhase.away:
        final shot = _shot;
        if (shot == null) return null;
        final k = max(0.0, (now - _since) / (_travel * _own));
        return k > 1 ? null : (shot.x(_own * k), 1 + (near - 1) * k);
    }
  }
}
