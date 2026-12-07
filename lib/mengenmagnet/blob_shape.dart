import 'dart:math';
import 'dart:ui';

/// Anordnung der Kugeln einer Menge – wie ein Molekül: Kugeln auf einem
/// Sechseckgitter, verbunden durch Stäbchen. Je fünf Kugeln bilden eine
/// kompakte Gruppe (wie beim Rechenrahmen), damit man große Mengen nicht
/// einzeln zählen muss.
///
/// Koordinaten sind in Kugelradien angegeben und um den Mittelpunkt
/// zentriert.
class BlobShape {
  BlobShape._(this.balls, this.groups, this.bonds, this.radius);

  /// Abstand zweier verbundener Kugeln (Kugelradius = 1).
  static const spacing = 2.5;

  final List<Offset> balls;

  /// Fünfergruppe jeder Kugel (0, 1, 2, …).
  final List<int> groups;

  /// Stäbchen zwischen benachbarten Kugeln (Indizes in [balls]).
  final List<(int, int)> bonds;

  /// Umkreis der ganzen Menge inklusive Kugelradius.
  final double radius;

  int get count => balls.length;

  static final _cache = <int, BlobShape>{};

  static BlobShape of(int count) =>
      _cache.putIfAbsent(count, () => _build(count));

  static const _dirs = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)];

  static Offset _pos((int, int) c) =>
      Offset(c.$1 + c.$2 / 2, c.$2 * sqrt(3) / 2);

  static Offset _centroid(Iterable<(int, int)> cells) {
    var sum = Offset.zero;
    for (final c in cells) {
      sum += _pos(c);
    }
    return sum / cells.length.toDouble();
  }

  static BlobShape _build(int n) {
    assert(n >= 1);
    final cells = <(int, int)>[(0, 0)];
    final taken = <(int, int)>{(0, 0)};

    Iterable<(int, int)> freeNeighbors(Iterable<(int, int)> of) sync* {
      final seen = <(int, int)>{};
      for (final c in of) {
        for (final d in _dirs) {
          final nb = (c.$1 + d.$1, c.$2 + d.$2);
          if (!taken.contains(nb) && seen.add(nb)) yield nb;
        }
      }
    }

    for (var k = 1; k < n; k++) {
      final group = k ~/ 5;
      final groupCells = cells.sublist(group * 5);
      final all = _centroid(cells);
      late final List<(int, int)> candidates;
      late final double Function(Offset p) score;
      if (groupCells.isNotEmpty) {
        // Gruppe kompakt weiterbauen, insgesamt rund bleiben.
        final anchor = _centroid(groupCells);
        candidates = freeNeighbors(groupCells).toList();
        score = (p) => (p - anchor).distance + 0.3 * (p - all).distance;
      } else {
        // Neue Gruppe direkt an der vorherigen beginnen.
        final previous = cells.sublist((group - 1) * 5, group * 5);
        candidates = freeNeighbors(previous).toList();
        score = (p) => (p - all).distance;
      }
      var best = candidates.first;
      var bestScore = double.infinity;
      for (final c in candidates) {
        final s = score(_pos(c));
        if (s < bestScore - 1e-9) {
          bestScore = s;
          best = c;
        }
      }
      cells.add(best);
      taken.add(best);
    }

    final center = _centroid(cells);
    final balls = [for (final c in cells) (_pos(c) - center) * spacing];
    final bonds = <(int, int)>[];
    for (var i = 0; i < balls.length; i++) {
      for (var j = i + 1; j < balls.length; j++) {
        if ((balls[i] - balls[j]).distance < spacing * 1.1) bonds.add((i, j));
      }
    }
    final radius = balls.fold(0.0, (r, b) => max(r, b.distance)) + 1.0;
    return BlobShape._(
      balls,
      [for (var i = 0; i < n; i++) i ~/ 5],
      bonds,
      radius,
    );
  }
}
