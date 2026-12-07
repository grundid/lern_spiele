import 'dart:math';
import 'dart:ui';

import 'blob_shape.dart';
import 'magnet_levels.dart';

/// Eine Kugelmenge im Spielfeld.
class Blob {
  Blob({
    required this.id,
    required this.count,
    required this.pos,
    required this.vel,
    required this.angle,
    required this.spin,
    this.entering = false,
  }) : shape = BlobShape.of(count);

  final int id;
  final int count;

  /// Gleiche Mengen haben immer die gleiche Farbe (Index in die Palette).
  int get color => count - 1;
  final BlobShape shape;

  Offset pos;
  Offset vel;
  double angle;
  double spin;

  /// Kommt gerade von oben ins Feld (der obere Rand hält sie noch nicht).
  bool entering;

  /// Kurzes Aufleuchten nach dem Abstoßen (1 → 0).
  double repelFlash = 0;

  /// Mittelpunkte der Kugeln im Spielfeld.
  List<Offset> ballPositions(double ballR) {
    final c = cos(angle);
    final s = sin(angle);
    return [
      for (final b in shape.balls)
        pos + Offset(b.dx * c - b.dy * s, b.dx * s + b.dy * c) * ballR,
    ];
  }
}

/// Zwei passende Mengen verschmelzen: Jede Kugel fliegt an ihren Platz in
/// der Form der Summe (3 + 4 sieht danach aus wie die 7), dann nimmt alles
/// die Farbe der Summe an und verblasst.
class Fusion {
  Fusion({
    required this.a,
    required this.b,
    required this.shape,
    required this.center,
    required this.angle,
    required this.from,
    required this.to,
    required this.fromColor,
    required this.fromGroup,
  });

  final Blob a;
  final Blob b;

  /// Form der Summe.
  final BlobShape shape;
  final Offset center;
  final double angle;

  /// Pro Platz in [shape]: Startpunkt der Kugel, die dorthin fliegt.
  final List<Offset> from;

  /// Pro Platz in [shape]: Zielpunkt im Spielfeld.
  final List<Offset> to;

  /// Pro Platz: Farbe und Fünfergruppe der Kugel vorher.
  final List<int> fromColor;
  final List<int> fromGroup;

  /// Fortschritt 0 … 1.
  double t = 0;

  /// Bis hier fliegen die Kugeln an ihren Platz.
  static const flyEnd = 0.42;

  /// Fortschritt des Flugs (0 … 1, weich).
  double get fly {
    final x = (t / flyEnd).clamp(0.0, 1.0);
    return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2;
  }

  /// Übergang zur Farbe der Summe (0 … 1).
  double get recolor => ((t - 0.38) / 0.2).clamp(0.0, 1.0);

  /// Sichtbarkeit der Stäbchen der neuen Form.
  double get bonds => ((t - 0.3) / 0.15).clamp(0.0, 1.0);

  double get opacity => t < 0.78 ? 1 : (1 - (t - 0.78) / 0.22).clamp(0.0, 1.0);

  /// Kurzes Aufatmen der fertigen Menge.
  double get scale =>
      t < flyEnd ? 1 : 1 + 0.1 * sin(pi * ((t - flyEnd) / 0.3).clamp(0.0, 1.0));

  List<Offset> get positions {
    final f = fly;
    return [
      for (var i = 0; i < to.length; i++)
        center + (Offset.lerp(from[i], to[i], f)! - center) * scale,
    ];
  }
}

enum MagnetEventType { grab, repel, merge, spawn, finished, gameOver }

class MagnetEvent {
  const MagnetEvent(this.type, {this.a = 0, this.b = 0, this.at});

  final MagnetEventType type;

  /// Bei [MagnetEventType.merge]: die beiden Mengen.
  final int a;
  final int b;
  final Offset? at;
}

/// Spiellogik des Mengenmagnets: Bewegung, Abprallen, Magnetkräfte,
/// Verschmelzen und Nachschub. Koordinaten in Pixeln des Spielfelds.
class MagnetGame {
  MagnetGame({required this.level, required Size field, Random? rng})
      : _field = field,
        _rng = rng ?? Random(),
        ballR = min(field.width, field.height) / 40 {
    _start();
  }

  final MagnetLevel level;
  final Random _rng;
  Size _field;
  Size get field => _field;

  /// Radius einer einzelnen Kugel.
  final double ballR;

  final blobs = <Blob>[];
  final fusions = <Fusion>[];
  final _events = <MagnetEvent>[];

  int pairsDone = 0;
  bool finished = false;
  bool gameOver = false;

  /// Höchster Füllstand (Anteil an [fillLimit]) – bestimmt die Sterne.
  double maxFill = 0;

  /// Wie lange das Feld schon zu voll ist.
  double fullTime = 0;

  Blob? held;
  Offset? _target;
  Offset _heldVel = Offset.zero;
  double _sinceSpawn = 0;
  double _cooldown = 0;
  int _nextId = 0;

  /// Ab diesem Flächenanteil gilt das Feld als voll.
  static const fillLimit = 0.5;

  /// So lange darf das Feld voll sein, bevor das Spiel endet.
  static const fullSeconds = 5.0;

  static const mergeSeconds = 2.6;

  double get drift => ballR * 1.4;

  /// Reichweite des Magnets: Level 1 etwa 5 Kugelradien weit, Level 10
  /// nur noch gut einen – dort muss man die Mengen fast aneinanderlegen.
  double get magnetRange => ballR * 5 * level.magnet;

  bool matches(Blob a, Blob b) => a.count + b.count == level.sum;

  /// Belegter Anteil des Felds im Verhältnis zur Grenze (1 = voll).
  double get fill {
    var area = 0.0;
    for (final b in blobs) {
      final r = b.shape.radius * ballR;
      area += pi * r * r;
    }
    return area / (_field.width * _field.height) / fillLimit;
  }

  int get stars => maxFill < 0.5
      ? 3
      : maxFill < 0.75
          ? 2
          : 1;

  /// Holt die Ereignisse seit dem letzten Aufruf ab.
  List<MagnetEvent> takeEvents() {
    final list = List.of(_events);
    _events.clear();
    return list;
  }

  void resize(Size size) {
    _field = size;
    for (final b in blobs) {
      _keepInside(b);
    }
  }

  // ---------------------------------------------------------------- Start

  void _start() {
    // Drei passende Paare, gemischt über das Feld verteilt.
    final counts = <int>[];
    for (var i = 0; i < 3; i++) {
      final a = 1 + _rng.nextInt(level.sum - 1);
      counts
        ..add(a)
        ..add(level.sum - a);
    }
    counts.shuffle(_rng);
    const cols = 3;
    const rows = 2;
    final cw = _field.width / cols;
    final ch = _field.height / rows;
    for (var i = 0; i < counts.length; i++) {
      final cx = (i % cols + 0.5) * cw + (_rng.nextDouble() - 0.5) * cw * 0.3;
      final cy = (i ~/ cols + 0.5) * ch + (_rng.nextDouble() - 0.5) * ch * 0.3;
      final b = _newBlob(counts[i], Offset(cx, cy));
      _keepInside(b);
      blobs.add(b);
    }
  }

  Blob _newBlob(int count, Offset pos, {bool entering = false}) {
    final dir = _rng.nextDouble() * 2 * pi;
    return Blob(
      id: _nextId++,
      count: count,
      pos: pos,
      vel: entering
          ? Offset((_rng.nextDouble() - 0.5) * drift, drift * 1.3)
          : Offset(cos(dir), sin(dir)) * drift,
      angle: _rng.nextDouble() * 2 * pi,
      spin: (_rng.nextDouble() - 0.5) * 0.4,
      entering: entering,
    );
  }

  // ------------------------------------------------------------ Bedienung

  /// Greift die Menge unter [p]. Sie wird magnetisch, solange man sie hält.
  Blob? grab(Offset p) {
    if (finished || gameOver) return null;
    Blob? best;
    var bestDist = double.infinity;
    for (final b in blobs) {
      final d = (b.pos - p).distance;
      final r = b.shape.radius * ballR + ballR;
      if (d <= r && d < bestDist) {
        best = b;
        bestDist = d;
      }
    }
    if (best == null) return null;
    held = best;
    _target = best.pos;
    _heldVel = Offset.zero;
    _events.add(const MagnetEvent(MagnetEventType.grab));
    return best;
  }

  void dragTo(Offset p) {
    if (held != null) _target = p;
  }

  void release() {
    final b = held;
    held = null;
    _target = null;
    if (b == null || !blobs.contains(b)) return;
    // Mit etwas Schwung loslassen.
    final maxSpeed = ballR * 22;
    final v = _heldVel;
    b.vel = v.distance > maxSpeed ? v / v.distance * maxSpeed : v;
  }

  // ------------------------------------------------------------- Physik

  void step(double dt) {
    if (dt <= 0) return;
    dt = min(dt, 1 / 30);
    _moveHeld(dt);
    _applyMagnet(dt);
    for (final f in fusions) {
      f.t = min(1.0, f.t + dt / mergeSeconds);
    }
    for (final b in blobs) {
      b.repelFlash = max(0, b.repelFlash - dt * 2);
      b.angle += b.spin * dt;
      if (b == held) continue;
      _relaxSpeed(b, dt);
      b.pos += b.vel * dt;
    }
    _collide();
    for (final b in blobs) {
      _walls(b);
    }
    _finishMerges();
    if (!finished && !gameOver) {
      _spawn(dt);
      _checkFull(dt);
    }
  }

  void _moveHeld(double dt) {
    final b = held;
    final target = _target;
    if (b == null || target == null) return;
    final r = b.shape.radius * ballR;
    final clamped = Offset(
      target.dx.clamp(r, _field.width - r),
      target.dy.clamp(r, _field.height - r),
    );
    final before = b.pos;
    b.pos += (clamped - b.pos) * min(1.0, dt * 16);
    b.entering = false;
    final v = (b.pos - before) / dt;
    _heldVel = _heldVel * 0.6 + v * 0.4;
    b.vel = _heldVel;
  }

  /// Die gehaltene Menge zieht passende Mengen an und stößt alle anderen ab.
  void _applyMagnet(double dt) {
    final h = held;
    if (h == null) return;
    final hr = h.shape.radius * ballR;
    for (final b in blobs) {
      if (b == h) continue;
      final delta = h.pos - b.pos;
      final dist = delta.distance;
      if (dist < 1e-6) continue;
      final gap = dist - hr - b.shape.radius * ballR;
      if (gap > magnetRange) continue;
      final strength = 1 - max(0.0, gap) / magnetRange;
      final dir = delta / dist;
      if (matches(h, b)) {
        b.vel +=
            dir * ballR * (8 + 30 * strength) * (0.3 + 0.7 * level.magnet) * dt;
        // Seitliches Driften dämpfen, damit sie zielstrebig kommt.
        final along = dir * (b.vel.dx * dir.dx + b.vel.dy * dir.dy);
        b.vel = along + (b.vel - along) * max(0.0, 1 - dt * 3);
      } else {
        b.vel -= dir * ballR * 28 * strength * (0.3 + 0.7 * level.magnet) * dt;
      }
    }
  }

  /// Bremst bzw. beschleunigt sanft auf die gemütliche Grundgeschwindigkeit.
  void _relaxSpeed(Blob b, double dt) {
    if (b.entering) {
      b.vel = Offset(b.vel.dx, max(b.vel.dy, drift * 0.9));
      return;
    }
    final h = held;
    if (h != null && matches(h, b)) {
      final gap =
          (h.pos - b.pos).distance - (h.shape.radius + b.shape.radius) * ballR;
      if (gap < magnetRange) return; // wird gerade angezogen
    }
    final s = b.vel.distance;
    if (s < 1e-3) {
      final dir = _rng.nextDouble() * 2 * pi;
      b.vel = Offset(cos(dir), sin(dir)) * drift * 0.1;
      return;
    }
    final target = s + (drift - s) * min(1.0, dt * 0.8);
    b.vel = b.vel / s * target;
  }

  void _collide() {
    final merged = <Blob>{};
    for (var i = 0; i < blobs.length; i++) {
      final a = blobs[i];
      if (merged.contains(a)) continue;
      for (var j = i + 1; j < blobs.length; j++) {
        final b = blobs[j];
        if (merged.contains(b) || merged.contains(a)) continue;
        final delta = b.pos - a.pos;
        var d = delta.distance;
        final minDist = (a.shape.radius + b.shape.radius) * ballR;
        if (d >= minDist) continue;
        final heldPair = a == held || b == held;
        if (heldPair && matches(a, b)) {
          merged.addAll([a, b]);
          continue;
        }
        if (d < 1e-6) d = 1e-6;
        final n = d == 1e-6 ? const Offset(1, 0) : delta / d;
        final overlap = minDist - d;
        // Sanft auseinanderschieben: die gehaltene Menge gibt nicht nach.
        final ma = a == held ? double.infinity : a.count + 2.0;
        final mb = b == held ? double.infinity : b.count + 2.0;
        final ia = ma.isInfinite ? 0.0 : 1 / ma;
        final ib = mb.isInfinite ? 0.0 : 1 / mb;
        final share = ia + ib;
        if (share == 0) continue;
        a.pos -= n * overlap * (ia / share);
        b.pos += n * overlap * (ib / share);
        final rel = (b.vel - a.vel).dx * n.dx + (b.vel - a.vel).dy * n.dy;
        if (rel < 0) {
          const restitution = 0.7;
          final j = -(1 + restitution) * rel / share;
          a.vel -= n * j * ia;
          b.vel += n * j * ib;
        }
        if (heldPair) {
          final other = a == held ? b : a;
          _limitSpeed(other, ballR * 18);
          if (other.repelFlash < 0.3) {
            other.repelFlash = 1;
            _events.add(const MagnetEvent(MagnetEventType.repel));
          }
        }
      }
    }
    final list = merged.toList();
    for (var k = 0; k + 1 < list.length; k += 2) {
      _startMerge(list[k], list[k + 1]);
    }
  }

  void _limitSpeed(Blob b, double max) {
    final s = b.vel.distance;
    if (s > max) b.vel = b.vel / s * max;
  }

  void _walls(Blob b) {
    final r = b.shape.radius * ballR;
    if (b.entering && b.pos.dy - r >= 0) b.entering = false;
    if (b.pos.dx < r) {
      b.pos = Offset(r, b.pos.dy);
      b.vel = Offset(b.vel.dx.abs(), b.vel.dy);
    } else if (b.pos.dx > _field.width - r) {
      b.pos = Offset(_field.width - r, b.pos.dy);
      b.vel = Offset(-b.vel.dx.abs(), b.vel.dy);
    }
    if (b.pos.dy > _field.height - r) {
      b.pos = Offset(b.pos.dx, _field.height - r);
      b.vel = Offset(b.vel.dx, -b.vel.dy.abs());
    } else if (!b.entering && b.pos.dy < r) {
      b.pos = Offset(b.pos.dx, r);
      b.vel = Offset(b.vel.dx, b.vel.dy.abs());
    }
  }

  void _keepInside(Blob b) {
    final r = b.shape.radius * ballR;
    b.pos = Offset(
      b.pos.dx.clamp(r, max(r, _field.width - r)),
      b.entering ? b.pos.dy : b.pos.dy.clamp(r, max(r, _field.height - r)),
    );
  }

  // -------------------------------------------------------- Verschmelzen

  void _startMerge(Blob a, Blob b) {
    // Die gehaltene Menge zuerst nennen: „3 und 4“, wenn man die 3 hält.
    if (b == held) (a, b) = (b, a);
    held = null;
    _target = null;
    blobs
      ..remove(a)
      ..remove(b);
    final shape = BlobShape.of(a.count + b.count);
    final r = shape.radius * ballR;
    var center = (a.pos * a.count.toDouble() + b.pos * b.count.toDouble()) /
        (a.count + b.count).toDouble();
    center = Offset(
      center.dx.clamp(r, max(r, _field.width - r)),
      center.dy.clamp(r, max(r, _field.height - r)),
    );
    // Die größere Menge füllt die ersten Plätze der neuen Form (ihre
    // Fünfergruppen), die kleinere den Rest – jede bleibt zusammenhängend.
    final first = a.count >= b.count ? a : b;
    final second = first == a ? b : a;
    var dir = second.pos - first.pos;
    dir = dir.distance < 1e-6 ? const Offset(1, 0) : dir / dir.distance;
    // Form so drehen, dass der Teil der zweiten Menge zu ihr hin zeigt.
    var part = Offset.zero;
    for (var i = first.count; i < shape.count; i++) {
      part += shape.balls[i];
    }
    final angle = part.distance < 1e-6
        ? atan2(dir.dy, dir.dx)
        : atan2(dir.dy, dir.dx) - atan2(part.dy, part.dx);
    final c = cos(angle);
    final sn = sin(angle);
    final slots = [
      for (final p in shape.balls)
        center + Offset(p.dx * c - p.dy * sn, p.dx * sn + p.dy * c) * ballR,
    ];

    final from = List<Offset>.filled(slots.length, Offset.zero);
    final fromColor = List<int>.filled(slots.length, 0);
    final fromGroup = List<int>.filled(slots.length, 0);
    void assign(Blob blob, List<int> free) {
      final balls = blob.ballPositions(ballR);
      for (var k = 0; k < balls.length; k++) {
        var best = free.first;
        for (final i in free) {
          if ((slots[i] - balls[k]).distance <
              (slots[best] - balls[k]).distance) {
            best = i;
          }
        }
        free.remove(best);
        from[best] = balls[k];
        fromColor[best] = blob.color;
        fromGroup[best] = blob.shape.groups[k];
      }
    }

    assign(first, [for (var i = 0; i < first.count; i++) i]);
    assign(second, [for (var i = first.count; i < shape.count; i++) i]);
    fusions.add(Fusion(
      a: a,
      b: b,
      shape: shape,
      center: center,
      angle: angle,
      from: from,
      to: slots,
      fromColor: fromColor,
      fromGroup: fromGroup,
    ));
    _events.add(MagnetEvent(
      MagnetEventType.merge,
      a: a.count,
      b: b.count,
      at: center,
    ));
  }

  void _finishMerges() {
    final done = fusions.where((f) => f.t >= 1).toList();
    if (done.isEmpty) return;
    fusions.removeWhere(done.contains);
    pairsDone += done.length;
    if (pairsDone >= level.pairs && !finished && !gameOver) {
      finished = true;
      held = null;
      _events.add(const MagnetEvent(MagnetEventType.finished));
    }
  }

  // ----------------------------------------------------------- Nachschub

  int get _active => blobs.length;

  int get _remainingPairs => level.pairs - pairsDone - fusions.length;

  /// Mengen im Feld, für die es (noch) keinen Partner gibt.
  List<Blob> _unmatched() {
    final open = <int, List<Blob>>{};
    final lonely = <Blob>[];
    for (final b in blobs) {
      final partners = open[level.sum - b.count];
      if (partners != null && partners.isNotEmpty) {
        partners.removeLast();
      } else {
        (open[b.count] ??= []).add(b);
      }
    }
    for (final list in open.values) {
      lonely.addAll(list);
    }
    return lonely;
  }

  void _spawn(double dt) {
    _sinceSpawn += dt;
    _cooldown -= dt;
    if (_cooldown > 0) return;
    final active = _active;
    final remaining = _remainingPairs;
    if (remaining <= 0) return;
    final lonely = _unmatched();
    final noPair = active - lonely.length < 2;
    final interval = level.spawnSeconds * (1 - 0.35 * pairsDone / level.pairs);
    final want = (active <= 3 && active < remaining * 2) ||
        (noPair && lonely.isNotEmpty) ||
        (_sinceSpawn >= interval && active < remaining * 2 + 4);
    if (!want) return;

    int count;
    if (lonely.isNotEmpty && (noPair || _rng.nextDouble() < 0.75)) {
      count = level.sum - lonely[_rng.nextInt(lonely.length)].count;
    } else {
      count = 1 + _rng.nextInt(level.sum - 1);
    }
    final r = BlobShape.of(count).radius * ballR;
    // Dort hereinkommen, wo oben am meisten Platz ist.
    var bestX = _field.width / 2;
    var bestFree = -1.0;
    for (var k = 0; k < 7; k++) {
      final x = r + _rng.nextDouble() * max(0.0, _field.width - 2 * r);
      var free = double.infinity;
      for (final b in blobs) {
        final d = (b.pos - Offset(x, 0)).distance - b.shape.radius * ballR;
        free = min(free, d);
      }
      if (free > bestFree) {
        bestFree = free;
        bestX = x;
      }
    }
    blobs.add(_newBlob(count, Offset(bestX, -r), entering: true));
    _sinceSpawn = 0;
    _cooldown = 1.8;
    _events.add(const MagnetEvent(MagnetEventType.spawn));
  }

  void _checkFull(double dt) {
    final f = fill;
    maxFill = max(maxFill, min(1.0, f));
    if (f >= 1) {
      fullTime += dt;
      if (fullTime >= fullSeconds) {
        gameOver = true;
        held = null;
        _events.add(const MagnetEvent(MagnetEventType.gameOver));
      }
    } else {
      fullTime = max(0, fullTime - dt);
    }
  }
}
