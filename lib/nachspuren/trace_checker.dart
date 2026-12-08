import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

/// Prüft, wie gut ein nachgezeichneter Buchstabe der Vorlage folgt.
///
/// Gerechnet wird auf einem groben Raster. [target] markiert die Zellen, in
/// denen der Buchstabe (die „Spur“) liegt. Daraus wird die Mittellinie der
/// Spur berechnet (ein Zellen breit). Jede gezeichnete Linie färbt die
/// Zellen im Umkreis von [tolerance] ein.
/// - [coverage]: Anteil der Mittellinie, der überzeichnet wurde.
/// - [accuracy]: Anteil der gezeichneten Linie, der nahe an der Spur liegt.
/// - [complete]: Die Spur ist vollständig nachgezeichnet: Kein Stück der
///   Mittellinie länger als [maxGap] fehlt (z. B. der Querstrich beim A) und
///   jeder einzelne Teil (i-Punkt, Umlautpunkte) ist überzeichnet. Außerdem
///   muss jedes Strichende der Mittellinie bis auf [endReach] erreicht sein –
///   sonst fiele ein kurzer Strich wie der Querstrich beim f oder der
///   Schwanz beim Q nicht auf, weil schon der Nachbarstrich ihn innerhalb
///   der Toleranz „abdeckt“.
///
/// Weil an der Mittellinie gemessen wird, darf die Linie seitlich etwas
/// danebenliegen, fehlende Stücke fallen aber trotzdem auf.
class TraceChecker {
  TraceChecker({
    required this.width,
    required this.height,
    required List<bool> target,
    required this.tolerance,
    required this.maxGap,
    double? endReach,
  })  : endReach = endReach ?? tolerance * 0.7,
        _target = Uint8List.fromList([for (final t in target) t ? 1 : 0]),
        _near = Uint8List(width * height),
        _covered = Uint8List(width * height),
        _reached = Uint8List(width * height),
        _part = Int32List(width * height) {
    assert(target.length == width * height);
    _center = _thin(_target);
    _centerCount = _center.where((t) => t == 1).length;
    _partSizes = _label(_center, _part);
    _ends = _findEnds();
    _dist = _distanceToCenter();
    // Zellen nahe der Spur: die Spur, um die Toleranz verbreitert.
    final r = (tolerance * 1.3).ceil();
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (_target[y * width + x] == 1) _stamp(_near, x, y, r);
      }
    }
  }

  final int width;
  final int height;

  /// Radius in Rasterzellen, in dem eine gezeichnete Linie die Spur abdeckt.
  final double tolerance;

  /// Längstes Stück der Mittellinie (in Zellen), das fehlen darf.
  final int maxGap;

  /// So nah (in Zellen) muss die Linie an jedes Strichende herankommen.
  final double endReach;

  /// Kürzere Äste der Mittellinie sind Ausfransungen an Ecken, keine Striche.
  static const spurLength = 4;

  /// Mindestens so viel jedes einzelnen Teils muss überzeichnet sein.
  static const partCoverage = 0.7;

  /// Mindestens so viel der ganzen Mittellinie muss überzeichnet sein.
  static const totalCoverage = 0.9;

  final Uint8List _target;
  late final Uint8List _center;
  final Uint8List _near;
  final Uint8List _covered;
  final Uint8List _reached;
  late final List<int> _ends;

  /// Nummer des zusammenhängenden Teils je Mittellinienzelle (ab 1), sonst 0.
  final Int32List _part;
  late final List<int> _partSizes;
  late final int _centerCount;
  int _samples = 0;
  int _samplesNear = 0;

  /// Abstand jeder Zelle zur nächsten Mittellinienzelle (in Zellen).
  late final Float32List _dist;

  /// Alle gezeichneten Punkte (Rasterkoordinaten), für [meanDeviation].
  final List<Offset> _ink = [];

  /// So weit (Zellen) darf die Linie als Ganzes verschoben liegen, ohne dass
  /// es die Note drückt – eine gleichmäßig versetzte Linie sieht gut aus.
  static const shiftAllowance = 3;

  bool get hasTarget => _centerCount > 0;
  bool get hasInk => _samples > 0;
  bool isTarget(int x, int y) => _target[y * width + x] == 1;

  /// Zellen der Mittellinie (für Tests und Fehlersuche).
  bool isCenter(int x, int y) => _center[y * width + x] == 1;

  double get coverage {
    if (_centerCount == 0) return 0;
    var n = 0;
    for (var i = 0; i < _center.length; i++) {
      if (_center[i] == 1 && _covered[i] == 1) n++;
    }
    return n / _centerCount;
  }

  /// Strichenden der Mittellinie (für Tests und Fehlersuche).
  bool isEnd(int x, int y) => _ends.contains(y * width + x);
  int get endCount => _ends.length;

  /// Alle Strichenden erreicht?
  bool get endsReached => _ends.every((i) => _reached[i] == 1);

  double get accuracy => _samples == 0 ? 0 : _samplesNear / _samples;

  /// Mittlerer Abstand der gezeichneten Linie zur Mittellinie (in Zellen),
  /// nachdem die Linie als Ganzes (bis [shiftAllowance]) so verschoben wurde,
  /// dass sie am besten passt. So zählt nur das Wackeln, nicht ein
  /// gleichmäßiger Versatz.
  double get meanDeviation {
    if (_ink.isEmpty) return 0;
    const s = shiftAllowance;
    final cap = tolerance * 2; // weit daneben zählt höchstens doppelt
    var best = double.infinity;
    for (var dy = -s; dy <= s; dy++) {
      for (var dx = -s; dx <= s; dx++) {
        var sum = 0.0;
        for (final p in _ink) {
          final x = p.dx.floor() + dx;
          final y = p.dy.floor() + dy;
          final inside = x >= 0 && y >= 0 && x < width && y < height;
          sum += inside ? min(_dist[y * width + x], cap) : cap;
        }
        best = min(best, sum / _ink.length);
      }
    }
    return best;
  }

  /// Gesamtnote 0…1 zum Vergleichen mehrerer Versuche: wie viel der Spur
  /// abgedeckt ist, wie viel der Linie auf der Spur liegt und wie dicht sie
  /// an der Mittellinie bleibt.
  double get quality {
    if (_samples == 0) return 0;
    final closeness = 1 - (meanDeviation / tolerance).clamp(0.0, 1.0) * 0.6;
    return coverage * accuracy * closeness;
  }

  bool get complete =>
      coverage >= totalCoverage &&
      _partsCovered() &&
      largestGap <= maxGap &&
      endsReached;

  bool _partsCovered() {
    final covered = List.filled(_partSizes.length, 0);
    for (var i = 0; i < _part.length; i++) {
      if (_part[i] > 0 && _covered[i] == 1) covered[_part[i] - 1]++;
    }
    for (var k = 0; k < covered.length; k++) {
      if (covered[k] < _partSizes[k] * partCoverage) return false;
    }
    return true;
  }

  /// Längstes zusammenhängendes, noch nicht überzeichnetes Stück der
  /// Mittellinie (in Zellen).
  int get largestGap {
    final open = Uint8List(width * height);
    for (var i = 0; i < open.length; i++) {
      open[i] = _center[i] == 1 && _covered[i] == 0 ? 1 : 0;
    }
    final sizes = _label(open, Int32List(width * height));
    return sizes.isEmpty ? 0 : sizes.reduce(max);
  }

  /// Eine gezeichnete Strecke (in Rasterkoordinaten).
  void addSegment(Offset a, Offset b) {
    final steps = max(1, ((b - a).distance * 2).ceil());
    for (var i = 1; i <= steps; i++) {
      addPoint(Offset.lerp(a, b, i / steps)!);
    }
  }

  /// Ein einzelner gezeichneter Punkt (in Rasterkoordinaten).
  void addPoint(Offset p) {
    final x = p.dx.floor();
    final y = p.dy.floor();
    _samples++;
    _ink.add(p);
    if (x >= 0 &&
        y >= 0 &&
        x < width &&
        y < height &&
        _near[y * width + x] == 1) {
      _samplesNear++;
    }
    final r = tolerance.ceil();
    for (var cy = max(0, y - r); cy <= min(height - 1, y + r); cy++) {
      for (var cx = max(0, x - r); cx <= min(width - 1, x + r); cx++) {
        final dx = cx + 0.5 - p.dx;
        final dy = cy + 0.5 - p.dy;
        final d2 = dx * dx + dy * dy;
        if (d2 <= tolerance * tolerance) _covered[cy * width + cx] = 1;
        if (d2 <= endReach * endReach) _reached[cy * width + cx] = 1;
      }
    }
  }

  void clear() {
    _covered.fillRange(0, _covered.length, 0);
    _reached.fillRange(0, _reached.length, 0);
    _samples = 0;
    _samplesNear = 0;
    _ink.clear();
  }

  /// Abstandskarte zur Mittellinie (Chamfer-Verfahren, zwei Durchläufe).
  Float32List _distanceToCenter() {
    const inf = 1e9;
    const diag = 1.4142;
    final d = Float32List(width * height);
    for (var i = 0; i < d.length; i++) {
      d[i] = _center[i] == 1 ? 0 : inf;
    }
    double at(int x, int y) =>
        x < 0 || y < 0 || x >= width || y >= height ? inf : d[y * width + x];
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = y * width + x;
        d[i] = [
          d[i],
          at(x - 1, y) + 1,
          at(x, y - 1) + 1,
          at(x - 1, y - 1) + diag,
          at(x + 1, y - 1) + diag,
        ].reduce(min);
      }
    }
    for (var y = height - 1; y >= 0; y--) {
      for (var x = width - 1; x >= 0; x--) {
        final i = y * width + x;
        d[i] = [
          d[i],
          at(x + 1, y) + 1,
          at(x, y + 1) + 1,
          at(x + 1, y + 1) + diag,
          at(x - 1, y + 1) + diag,
        ].reduce(min);
      }
    }
    return d;
  }

  /// Nachbarn einer Mittellinienzelle (8er-Nachbarschaft).
  List<int> _neighbors(int i) {
    final x = i % width;
    final y = i ~/ width;
    return [
      for (var dy = -1; dy <= 1; dy++)
        for (var dx = -1; dx <= 1; dx++)
          if ((dx != 0 || dy != 0) &&
              x + dx >= 0 &&
              y + dy >= 0 &&
              x + dx < width &&
              y + dy < height &&
              _center[(y + dy) * width + x + dx] == 1)
            (y + dy) * width + x + dx,
    ];
  }

  bool _adjacent(int a, int b) =>
      (a % width - b % width).abs() <= 1 &&
      (a ~/ width - b ~/ width).abs() <= 1;

  /// Strichenden: Mittellinienzellen mit genau einem Nachbarn, deren Ast bis
  /// zur nächsten Abzweigung mindestens [spurLength] lang ist.
  List<int> _findEnds() {
    final ends = <int>[];
    for (var e = 0; e < _center.length; e++) {
      if (_center[e] == 0 || _neighbors(e).length != 1) continue;
      final visited = {e};
      var cur = e;
      var length = 0;
      var spur = false;
      while (length < spurLength) {
        final next = [
          for (final n in _neighbors(cur))
            if (!visited.contains(n)) n,
        ];
        if (next.isEmpty) break; // Ende eines einzelnen Strichs
        // Abzweigung: zwei Nachbarn, die nicht aneinanderliegen.
        final fork = [
          for (final a in next)
            for (final b in next)
              if (!_adjacent(a, b)) 1,
        ].isNotEmpty;
        if (fork) {
          spur = true;
          break;
        }
        visited.addAll(next);
        cur = next.first;
        length++;
      }
      if (!spur) ends.add(e);
    }
    return ends;
  }

  void _stamp(Uint8List grid, int cx, int cy, int r) {
    for (var y = max(0, cy - r); y <= min(height - 1, cy + r); y++) {
      for (var x = max(0, cx - r); x <= min(width - 1, cx + r); x++) {
        final dx = x - cx;
        final dy = y - cy;
        if (dx * dx + dy * dy <= r * r) grid[y * width + x] = 1;
      }
    }
  }

  /// Markiert zusammenhängende Zellen (8 Nachbarn) und liefert die Größen.
  List<int> _label(Uint8List cells, Int32List labels) {
    final sizes = <int>[];
    final stack = <int>[];
    for (var start = 0; start < cells.length; start++) {
      if (cells[start] == 0 || labels[start] != 0) continue;
      final id = sizes.length + 1;
      var size = 0;
      labels[start] = id;
      stack.add(start);
      while (stack.isNotEmpty) {
        final i = stack.removeLast();
        size++;
        final x = i % width;
        final y = i ~/ width;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx;
            final ny = y + dy;
            if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
            final j = ny * width + nx;
            if (cells[j] == 1 && labels[j] == 0) {
              labels[j] = id;
              stack.add(j);
            }
          }
        }
      }
      sizes.add(size);
    }
    return sizes;
  }

  /// Mittellinie nach Zhang-Suen: trägt die Spur von außen ab, bis nur
  /// noch eine Zelle breite Linien übrig sind.
  Uint8List _thin(Uint8List src) {
    final g = Uint8List.fromList(src);
    int at(int x, int y) =>
        x < 0 || y < 0 || x >= width || y >= height ? 0 : g[y * width + x];
    var changed = true;
    final remove = <int>[];
    while (changed) {
      changed = false;
      for (var pass = 0; pass < 2; pass++) {
        remove.clear();
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            if (g[y * width + x] == 0) continue;
            // Nachbarn im Uhrzeigersinn ab oben: p2 … p9.
            final p = [
              at(x, y - 1), at(x + 1, y - 1), at(x + 1, y), //
              at(x + 1, y + 1), at(x, y + 1), at(x - 1, y + 1),
              at(x - 1, y), at(x - 1, y - 1),
            ];
            final b = p.fold(0, (a, v) => a + v);
            if (b < 2 || b > 6) continue;
            var a = 0;
            for (var k = 0; k < 8; k++) {
              if (p[k] == 0 && p[(k + 1) % 8] == 1) a++;
            }
            if (a != 1) continue;
            if (pass == 0) {
              if (p[0] * p[2] * p[4] != 0 || p[2] * p[4] * p[6] != 0) continue;
            } else {
              if (p[0] * p[2] * p[6] != 0 || p[0] * p[4] * p[6] != 0) continue;
            }
            remove.add(y * width + x);
          }
        }
        for (final i in remove) {
          g[i] = 0;
        }
        if (remove.isNotEmpty) changed = true;
      }
    }
    return g;
  }
}

/// Der dicke Anfangspunkt eines Buchstabens (in Rasterzellen).
class StartDot {
  const StartDot(this.center, this.radius);

  final Offset center;
  final double radius;

  /// Liegt [p] (Rasterzellen) auf dem Punkt, mit [slack] Spielraum?
  bool contains(Offset p, {double slack = 0}) =>
      (p - center).distance <= radius + slack;
}

/// Sucht im gerasterten Schnitt „Punkt“ den Anfangspunkt: Er ist in allen
/// Buchstaben der größte zusammenhängende Fleck (die übrigen Punkte und
/// Striche sind deutlich kleiner). Ohne Flecken: `null`.
StartDot? findStartDot(List<bool> mask, int width, int height) {
  final seen = List<bool>.filled(width * height, false);
  final stack = <int>[];
  var bestSize = 0;
  StartDot? best;
  for (var start = 0; start < mask.length; start++) {
    if (!mask[start] || seen[start]) continue;
    seen[start] = true;
    stack.add(start);
    var size = 0;
    var x0 = width, x1 = 0, y0 = height, y1 = 0;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      size++;
      final x = i % width;
      final y = i ~/ width;
      x0 = min(x0, x);
      x1 = max(x1, x);
      y0 = min(y0, y);
      y1 = max(y1, y);
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          final ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
          final j = ny * width + nx;
          if (mask[j] && !seen[j]) {
            seen[j] = true;
            stack.add(j);
          }
        }
      }
    }
    if (size > bestSize) {
      bestSize = size;
      best = StartDot(
        Offset((x0 + x1 + 1) / 2, (y0 + y1 + 1) / 2),
        max(x1 - x0 + 1, y1 - y0 + 1) / 2,
      );
    }
  }
  return best;
}
