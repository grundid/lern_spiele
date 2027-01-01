import 'dart:math';

import 'package:flutter/material.dart';

import 'blob_shape.dart';
import 'magnet_game.dart';

/// Hintergrund des Mengenmagnets.
const magnetBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0D1B3E), Color(0xFF3A1F5C)],
);

/// Farbe jeder Menge: Index = Anzahl der Kugeln − 1. Gleiche Mengen sehen
/// also immer gleich aus. Jede Fünfergruppe wechselt zwischen kräftig und
/// hell.
const blobColors = [
  Color(0xFFEF5350), // 1 rot
  Color(0xFF42A5F5), // 2 blau
  Color(0xFF66BB6A), // 3 grün
  Color(0xFFFFA726), // 4 orange
  Color(0xFFAB47BC), // 5 lila
  Color(0xFF26C6DA), // 6 türkis
  Color(0xFFEC407A), // 7 pink
  Color(0xFFD4E157), // 8 gelbgrün
  Color(0xFF8D6E63), // 9 braun
  Color(0xFF5C6BC0), // 10 indigo
  Color(0xFF00897B), // 11 petrol
  Color(0xFFFFD54F), // 12 gelb
  Color(0xFFFF7043), // 13 rotorange
  Color(0xFF90A4AE), // 14 grau
  Color(0xFF7E57C2), // 15 violett
  Color(0xFFF48FB1), // 16 rosa
  Color(0xFF4DB6AC), // 17 mint (nur als fertige Summe)
];

/// Farbe einer Kugel: kräftig in geraden, hell in ungeraden Fünfergruppen.
Color ballColor(int color, int group) {
  final base = blobColors[color % blobColors.length];
  return group.isEven ? base : Color.lerp(base, Colors.white, 0.5)!;
}

/// Eine glänzende Kugel.
void paintBall(Canvas canvas, Offset c, double r, Color fill, double opacity) {
  final rect = Rect.fromCircle(center: c, radius: r);
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 0.95,
        colors: [
          Color.lerp(fill, Colors.white, 0.55)!.withValues(alpha: opacity),
          fill.withValues(alpha: opacity),
          Color.lerp(fill, Colors.black, 0.35)!.withValues(alpha: opacity),
        ],
        stops: const [0, 0.55, 1],
      ).createShader(rect),
  );
}

/// Zeichnet zwei Mengen, die gerade zur Summe verschmelzen.
void paintFusion(Canvas canvas, Fusion f, double ballR) {
  final pos = f.positions;
  final opacity = f.opacity;
  if (opacity <= 0) return;
  final r = ballR * f.scale;
  final sumColor = f.shape.count - 1;
  final colors = [
    for (var i = 0; i < pos.length; i++)
      Color.lerp(
        ballColor(f.fromColor[i], f.fromGroup[i]),
        ballColor(sumColor, f.shape.groups[i]),
        f.recolor,
      )!,
  ];
  // Stäbchen der neuen Form wachsen, sobald die Kugeln ankommen.
  if (f.bonds > 0) {
    final bondColor = Color.lerp(
      Colors.white,
      Color.lerp(blobColors[sumColor % blobColors.length], Colors.black, 0.35),
      f.recolor,
    )!;
    final bond = Paint()
      ..color = bondColor.withValues(alpha: opacity * f.bonds)
      ..strokeWidth = r * 0.55 * f.bonds
      ..strokeCap = StrokeCap.round;
    for (final (i, j) in f.shape.bonds) {
      canvas.drawLine(pos[i], pos[j], bond);
    }
  }
  // Leuchten, wenn die Menge vollständig ist.
  final glow = f.t < Fusion.flyEnd
      ? 0.0
      : sin(pi * ((f.t - Fusion.flyEnd) / 0.45).clamp(0.0, 1.0));
  if (glow > 0) {
    final outer = f.shape.radius * r;
    final glowR = outer + ballR * 3;
    canvas.drawCircle(
      f.center,
      glowR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE082).withValues(alpha: 0.4 * glow * opacity),
            const Color(0xFFFFE082).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: f.center, radius: glowR)),
    );
  }
  for (var i = 0; i < pos.length; i++) {
    paintBall(canvas, pos[i], r, colors[i], opacity);
  }
}

/// Zeichnet eine Kugelmenge als Molekül.
void paintBlob(
  Canvas canvas, {
  required BlobShape shape,
  required Offset center,
  required double ballR,
  required int color,
  double angle = 0,
  double scale = 1,
  double opacity = 1,
  double magnet = 0,
  double repel = 0,
  double pulse = 0,
}) {
  if (opacity <= 0) return;
  final base = blobColors[color % blobColors.length];
  final r = ballR * scale;
  final outer = shape.radius * r;

  canvas.save();
  canvas.translate(center.dx, center.dy);

  // Magnetfeld der gehaltenen Menge.
  if (magnet > 0) {
    final glowR = outer + ballR * (3 + pulse * 1.2);
    canvas.drawCircle(
      Offset.zero,
      glowR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE082).withValues(alpha: 0.35 * magnet),
            const Color(0xFFFFE082).withValues(alpha: 0),
          ],
          stops: [outer / glowR, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: glowR)),
    );
    canvas.drawCircle(
      Offset.zero,
      outer + ballR * (1.2 + pulse * 0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ballR * 0.25
        ..color = const Color(0xFFFFE082).withValues(alpha: 0.7 * magnet),
    );
  }
  // Kurzes rotes Aufleuchten beim Abstoßen.
  if (repel > 0) {
    final glowR = outer + ballR * 2.5;
    canvas.drawCircle(
      Offset.zero,
      glowR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFF5252).withValues(alpha: 0.45 * repel),
            const Color(0xFFFF5252).withValues(alpha: 0),
          ],
          stops: [outer / glowR, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: glowR)),
    );
  }

  canvas.rotate(angle);
  final balls = [for (final b in shape.balls) b * r];

  // Stäbchen.
  final bond = Paint()
    ..color = Color.lerp(base, Colors.black, 0.35)!.withValues(alpha: opacity)
    ..strokeWidth = r * 0.55
    ..strokeCap = StrokeCap.round;
  for (final (i, j) in shape.bonds) {
    canvas.drawLine(balls[i], balls[j], bond);
  }

  // Kugeln mit Glanzlicht.
  for (var i = 0; i < balls.length; i++) {
    paintBall(canvas, balls[i], r, ballColor(color, shape.groups[i]), opacity);
  }
  canvas.restore();
}

/// Die Zielmenge als Bild (statt der Zahl), passend in den verfügbaren
/// Platz eingepasst.
class TargetBlob extends StatelessWidget {
  const TargetBlob({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _TargetPainter(count), size: Size.infinite);
}

class _TargetPainter extends CustomPainter {
  _TargetPainter(this.count);

  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = BlobShape.of(count);
    paintBlob(
      canvas,
      shape: shape,
      center: size.center(Offset.zero),
      ballR: size.shortestSide / 2 / shape.radius,
      color: count - 1,
    );
  }

  @override
  bool shouldRepaint(_TargetPainter old) => old.count != count;
}

/// Das Spielfeld mit allen Mengen.
class MagnetFieldPainter extends CustomPainter {
  MagnetFieldPainter({required this.game, required this.time, this.glowOf});

  final MagnetGame game;
  final double time;

  /// Am Ende: wie stark Menge [i] von [count] gerade aufleuchtet (0 … 1).
  final double Function(int i, int count)? glowOf;

  @override
  void paint(Canvas canvas, Size size) {
    final field = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(field, Radius.circular(game.ballR));
    canvas.drawRRect(
      rrect,
      Paint()..color = Colors.white.withValues(alpha: 0.05),
    );
    // Warnfarbe, wenn das Feld voll wird.
    final fill = game.fill;
    if (fill > 0.8) {
      final warn =
          ((fill - 0.8) / 0.2).clamp(0.0, 1.0) * (0.6 + 0.4 * sin(time * 6));
      canvas.drawRRect(
        rrect,
        Paint()..color = const Color(0xFFFF5252).withValues(alpha: 0.12 * warn),
      );
    }
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = game.ballR * 0.3
        ..color = Colors.white24,
    );

    canvas.save();
    canvas.clipRRect(rrect);
    final pulse = 0.5 + 0.5 * sin(time * 5);
    final held = game.held;
    for (final (i, b) in game.blobs.indexed) {
      if (b == held) continue;
      final glow = glowOf?.call(i, game.blobs.length) ?? 0;
      _paint(canvas, b, glow, pulse, scale: 1 + 0.2 * glow);
    }
    for (final f in game.fusions) {
      paintFusion(canvas, f, game.ballR);
    }
    if (held != null) _paint(canvas, held, 1, pulse);
    canvas.restore();
  }

  void _paint(Canvas canvas, Blob b, double magnet, double pulse,
      {double scale = 1}) {
    paintBlob(
      canvas,
      shape: b.shape,
      center: b.pos,
      ballR: game.ballR,
      color: b.color,
      angle: b.angle,
      scale: scale,
      magnet: magnet,
      repel: b.repelFlash,
      pulse: pulse,
    );
  }

  @override
  bool shouldRepaint(MagnetFieldPainter old) => true;
}

/// Kleines Bild für die Hauptmenü-Karte: zwei Mengen, die sich anziehen.
class MagnetArt extends StatelessWidget {
  const MagnetArt({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF16204A),
      child: CustomPaint(painter: _ArtPainter(), size: Size.infinite),
    );
  }
}

class _ArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ballR = size.shortestSide / 22;
    final a = BlobShape.of(3);
    final b = BlobShape.of(7);
    final ca = Offset(size.width * 0.28, size.height * 0.33);
    final cb = Offset(size.width * 0.62, size.height * 0.62);
    paintBlob(
      canvas,
      shape: a,
      center: ca,
      ballR: ballR,
      color: 2,
      angle: 0.4,
      magnet: 1,
      pulse: 0.5,
    );
    paintBlob(
      canvas,
      shape: b,
      center: cb,
      ballR: ballR,
      color: 6,
      angle: -0.3,
    );
    // Kleine Feldlinien zwischen beiden.
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ballR * 0.25
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFE082).withValues(alpha: 0.8);
    final dir = (cb - ca) / (cb - ca).distance;
    final normal = Offset(-dir.dy, dir.dx);
    final mid = (ca + cb) / 2;
    for (final k in [-1.0, 0.0, 1.0]) {
      final p = mid + normal * k * ballR * 1.6;
      canvas.drawLine(
        p - dir * ballR * (1.2 - k.abs() * 0.4),
        p + dir * ballR * (1.2 - k.abs() * 0.4),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => false;
}
