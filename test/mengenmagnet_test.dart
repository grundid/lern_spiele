import 'dart:math';
import 'dart:ui';

import 'package:ein_mal_eins/mengenmagnet/blob_painter.dart';
import 'package:ein_mal_eins/mengenmagnet/blob_shape.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_game.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_levels.dart';
import 'package:flutter_test/flutter_test.dart';

const _field = Size(800, 760);

void _run(MagnetGame game, double seconds) {
  for (var t = 0.0; t < seconds; t += 1 / 30) {
    game.step(1 / 30);
  }
}

void main() {
  test('Level: Summen 3 … 17, alle mit Paaren und Nachschub', () {
    expect(
        magnetLevels.map((l) => l.sum), [3, 5, 7, 10, 11, 12, 13, 14, 15, 17]);
    for (final l in magnetLevels) {
      expect(l.pairs, greaterThanOrEqualTo(20));
      expect(l.spawnSeconds, greaterThan(10));
    }
  });

  test('Kugelmengen: zusammenhängend, ohne Überlappung, Fünfergruppen', () {
    for (var n = 1; n <= 16; n++) {
      final s = BlobShape.of(n);
      expect(s.count, n);
      expect(s.groups.last, (n - 1) ~/ 5);
      for (var i = 0; i < n; i++) {
        for (var j = i + 1; j < n; j++) {
          expect((s.balls[i] - s.balls[j]).distance,
              greaterThan(BlobShape.spacing * 0.99));
        }
      }
      // Alle Kugeln über Stäbchen verbunden.
      final seen = {0};
      var grew = true;
      while (grew) {
        grew = false;
        for (final (a, b) in s.bonds) {
          if (seen.contains(a) != seen.contains(b)) {
            seen
              ..add(a)
              ..add(b);
            grew = true;
          }
        }
      }
      expect(seen.length, n, reason: 'Menge $n zusammenhängend');
      // Jede Fünfergruppe hängt in sich zusammen (kompakt).
      for (var g = 0; g * 5 < n; g++) {
        final members = [for (var i = g * 5; i < min(n, g * 5 + 5); i++) i];
        final inGroup = {members.first};
        var more = true;
        while (more) {
          more = false;
          for (final (a, b) in s.bonds) {
            if (members.contains(a) &&
                members.contains(b) &&
                inGroup.contains(a) != inGroup.contains(b)) {
              inGroup
                ..add(a)
                ..add(b);
              more = true;
            }
          }
        }
        expect(inGroup.length, members.length, reason: 'Menge $n Gruppe $g');
      }
    }
  });

  test('Start: drei passende Paare im Feld', () {
    for (final level in magnetLevels) {
      final game = MagnetGame(level: level, field: _field, rng: Random(1));
      expect(game.blobs.length, 6);
      final counts = game.blobs.map((b) => b.count).toList()..sort();
      for (var i = 0; i < 6; i++) {
        expect(counts[i] + counts[5 - i], level.sum);
      }
    }
  });

  test('Ohne Eingriff bleiben alle Mengen im Feld, Level 1 ohne Zeitdruck', () {
    final game =
        MagnetGame(level: magnetLevels.first, field: _field, rng: Random(2));
    _run(game, 600);
    expect(game.gameOver, isFalse);
    expect(game.blobs.length, greaterThan(6)); // es kam Nachschub
    for (final b in game.blobs) {
      final r = b.shape.radius * game.ballR;
      expect(b.pos.dx, inInclusiveRange(r - 0.01, _field.width - r + 0.01));
      if (!b.entering) {
        expect(b.pos.dy, inInclusiveRange(r - 0.01, _field.height - r + 0.01));
      }
    }
  });

  test('Passende Menge heranziehen verschmilzt beide', () {
    final game =
        MagnetGame(level: magnetLevels[3], field: _field, rng: Random(3));
    final a = game.blobs.first;
    final partner =
        game.blobs.firstWhere((b) => b != a && b.count + a.count == 10);
    expect(game.grab(a.pos), a);
    for (var i = 0; i < 300 && game.pairsDone == 0; i++) {
      game.dragTo(partner.pos);
      game.step(1 / 30);
    }
    _run(game, MagnetGame.mergeSeconds + 0.2);
    expect(game.pairsDone, 1);
    expect(game.blobs.contains(a), isFalse);
    expect(game.blobs.contains(partner), isFalse);
    expect(game.fusions, isEmpty);
    expect(game.takeEvents().map((e) => e.type),
        containsAll([MagnetEventType.grab, MagnetEventType.merge]));
  });

  test('Unpassende Mengen stoßen sich ab statt zu verschmelzen', () {
    final game =
        MagnetGame(level: magnetLevels[3], field: _field, rng: Random(4));
    final a = game.blobs.first;
    final other = game.blobs.firstWhere(
        (b) => b != a && b.count + a.count != 10,
        orElse: () => game.blobs[1]);
    if (other.count + a.count == 10) return; // Zufall ohne Gegenbeispiel
    game.grab(a.pos);
    for (var i = 0; i < 90; i++) {
      game.dragTo(other.pos);
      game.step(1 / 30);
    }
    // Mit der unpassenden Menge verschmilzt sie nie (unterwegs darf sie
    // aber eine passende einsammeln).
    expect(game.blobs.contains(other), isTrue);
    final gap = (a.pos - other.pos).distance -
        (a.shape.radius + other.shape.radius) * game.ballR;
    if (game.blobs.contains(a)) expect(gap, greaterThan(-game.ballR));
  });

  test('Alle Paare gebildet → Level geschafft', () {
    final level = magnetLevels.first;
    final game = MagnetGame(level: level, field: _field, rng: Random(5));
    var guard = 0;
    while (!game.finished && guard++ < 400) {
      final free = game.blobs.where((b) => !b.entering).toList();
      Blob? a;
      Blob? b;
      for (final x in free) {
        for (final y in free) {
          if (x != y && x.count + y.count == level.sum) {
            a = x;
            b = y;
          }
        }
      }
      if (a == null || b == null) {
        _run(game, 1);
        continue;
      }
      game.grab(a.pos);
      for (var i = 0; i < 300 && game.blobs.contains(a); i++) {
        game.dragTo(b.pos);
        game.step(1 / 30);
      }
      game.release();
      _run(game, MagnetGame.mergeSeconds + 0.1);
    }
    expect(game.finished, isTrue);
    expect(game.pairsDone, level.pairs);
    expect(game.stars, 3);
  });

  test('Bei der höchsten Summe läuft das Feld ohne Spielen irgendwann voll',
      () {
    final game =
        MagnetGame(level: magnetLevels.last, field: _field, rng: Random(6));
    _run(game, 1800);
    expect(game.gameOver, isTrue);
  });

  test('Gleiche Mengen haben immer die gleiche Farbe', () {
    // 1 … 16 Kugeln plus die fertige 17.
    expect(blobColors.toSet().length, 17);
    final game =
        MagnetGame(level: magnetLevels.last, field: _field, rng: Random(7));
    _run(game, 300);
    for (final b in game.blobs) {
      expect(b.color, b.count - 1);
      expect(blobColors.length, greaterThan(b.color));
    }
  });

  test('Beim Verschmelzen nehmen die Kugeln die Form der Summe an', () {
    final game =
        MagnetGame(level: magnetLevels[2], field: _field, rng: Random(8));
    final a = game.blobs.first;
    final partner =
        game.blobs.firstWhere((b) => b != a && b.count + a.count == 7);
    game.grab(a.pos);
    for (var i = 0; i < 300 && game.fusions.isEmpty; i++) {
      game.dragTo(partner.pos);
      game.step(1 / 30);
    }
    expect(game.fusions, hasLength(1));
    final f = game.fusions.single;
    expect(f.shape.count, 7);
    // Jeder Platz der 7 bekommt genau eine Kugel, aus beiden Mengen.
    expect(f.from.length, 7);
    expect(
        f.fromColor.where((c) => c == a.color).length +
            f.fromColor.where((c) => c == partner.color).length,
        7);
    // Mitten im Leuchten: Kugeln stehen in der Form der 7.
    _run(game, MagnetGame.mergeSeconds * 0.5);
    final pos = f.positions;
    for (final (i, j) in f.shape.bonds) {
      expect((pos[i] - pos[j]).distance,
          closeTo(BlobShape.spacing * game.ballR * f.scale, 0.5));
    }
    _run(game, MagnetGame.mergeSeconds);
    expect(game.fusions, isEmpty);
    expect(game.pairsDone, 1);
  });

  test('Magnet wird mit jedem Level schwächer', () {
    for (var i = 1; i < magnetLevels.length; i++) {
      expect(magnetLevels[i].magnet, lessThan(magnetLevels[i - 1].magnet));
    }
    final first = MagnetGame(level: magnetLevels.first, field: _field);
    final last = MagnetGame(level: magnetLevels.last, field: _field);
    expect(first.magnetRange / first.ballR, closeTo(5, 0.01));
    expect(last.magnetRange / last.ballR, inInclusiveRange(1, 1.5));
  });

  test('Die gehaltene Menge wird zuerst genannt', () {
    for (var seed = 0; seed < 6; seed++) {
      final game =
          MagnetGame(level: magnetLevels[3], field: _field, rng: Random(seed));
      final held = game.blobs[seed % game.blobs.length];
      final partner =
          game.blobs.firstWhere((b) => b != held && b.count + held.count == 10);
      game.grab(held.pos);
      game.takeEvents();
      for (var i = 0; i < 300 && game.fusions.isEmpty; i++) {
        game.dragTo(partner.pos);
        game.step(1 / 30);
      }
      final merge =
          game.takeEvents().firstWhere((e) => e.type == MagnetEventType.merge);
      // Unterwegs kann auch eine andere passende Menge anhaften – genannt
      // wird aber immer zuerst die gehaltene.
      expect(merge.a, held.count);
      expect(merge.a + merge.b, 10);
    }
  });
}
