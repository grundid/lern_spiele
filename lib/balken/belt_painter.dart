import 'dart:math';

import 'package:flutter/material.dart';

import '../hampelmann/jack_art.dart';
import 'beam_game.dart';

const beamBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF2F6F73), Color(0xFF12283A)],
);

/// Wo das Band auf dem Bildschirm liegt. In der Tiefe zählt [z]: 1 ist bei
/// den Füßen, kleiner ist näher am Betrachter.
class BeltView {
  const BeltView({
    required this.center,
    required this.feet,
    required this.leg,
  });

  /// Mitte des Bandes und Höhe des Bodens unter den Füßen (Pixel).
  final double center;
  final double feet;

  /// Beinlänge des Kindes auf dem Bildschirm.
  final double leg;

  /// Fluchtpunkt etwa auf Hüfthöhe, dort hängt meistens auch die Kamera.
  double get _horizon => feet - leg * 1.15;

  double y(double z) => _horizon + (feet - _horizon) / z;
  double half(double z) => leg * 0.8 / z;

  /// Die Stelle, an der das Band unten aus dem Bild läuft.
  double nearest(double height) =>
      ((feet - _horizon) / (height - _horizon)).clamp(0.2, 0.9);
}

/// Band und Balken zur Spielzeit [time].
class BeltPainter extends CustomPainter {
  BeltPainter({
    required this.view,
    required this.tier,
    required this.beams,
    required this.time,
    this.behind,
    super.repaint,
  });

  final BeltView view;
  final BeamTier tier;
  final List<Beam> beams;
  final double Function() time;

  /// Nur Balken hinter (true) oder vor (false) dem Kind; null: alles.
  final bool? behind;

  static const _wood = Color(0xFFB9783F);
  static const _woodTop = Color(0xFFDDA566);
  static const _woodDark = Color(0xFF7A4A21);

  @override
  void paint(Canvas canvas, Size size) {
    final now = time();
    final near = view.nearest(size.height) * 0.85;
    final speed = (1 - near) / tier.travel;
    if (behind != false) _belt(canvas, size, near, speed * now);
    // Die hinteren Balken zuerst.
    for (final b in beams) {
      final z = 1 - (b.at - now) * speed;
      if (z < near || z > 1.35) continue;
      if (behind != null && (z > 1) != behind) continue;
      _beam(canvas, b, z, now);
    }
  }

  void _belt(Canvas canvas, Size size, double near, double shift) {
    const far = 1.3;
    final top = view.y(far), bottom = max(view.y(near), size.height);
    Path strip(double from, double to) => Path()
      ..moveTo(view.center + from * view.half(far), top)
      ..lineTo(view.center + to * view.half(far), top)
      ..lineTo(view.center + to * view.half(near), view.y(near))
      ..lineTo(view.center + from * view.half(near), view.y(near))
      ..close();
    // Hinter den Füßen läuft das Band ins Kamerabild aus.
    Shader fade(Color c) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            c.withValues(alpha: 0),
            c.withValues(alpha: 0.6),
            c.withValues(alpha: 0.95),
          ],
          stops: [
            0,
            ((view.feet - top) / (bottom - top)).clamp(0.05, 0.6),
            0.75,
          ],
        ).createShader(Rect.fromLTRB(0, top, size.width, bottom));

    canvas.drawPath(
        strip(-1, 1), Paint()..shader = fade(const Color(0xFF37474F)));
    // Querrillen zeigen, dass es läuft.
    final groove = Paint()..shader = fade(const Color(0xFF90A4AE));
    const step = 0.07;
    for (var z = near + shift % step; z < far; z += step) {
      canvas.drawLine(
        Offset(view.center - view.half(z), view.y(z)),
        Offset(view.center + view.half(z), view.y(z)),
        groove..strokeWidth = view.leg * 0.012 / z,
      );
    }
    final rail = Paint()..shader = fade(const Color(0xFFFFC107));
    canvas
      ..drawPath(strip(-1.08, -0.98), rail)
      ..drawPath(strip(0.98, 1.08), rail);
  }

  void _beam(Canvas canvas, Beam b, double z, double now) {
    // Erwischt: Der Balken zerbricht und fällt auseinander.
    final broken = b.hit ? ((now - b.at) / 0.6).clamp(0.0, 1.0) : 0.0;
    final alpha = (1 - broken) * (z <= 1 ? 1 : max(0, 1 - (z - 1) / 0.25));
    if (alpha <= 0) return;
    // Jetzt abspringen: Der Balken leuchtet grün.
    final ready = b.cleared == null &&
        !b.hit &&
        now > b.at - tier.window - 0.15 &&
        now < b.at + 0.1;

    final w = view.half(z) * 0.95, h = view.leg * tier.heightFor(b.height) / z;
    final back = z + 0.06;
    final rise = view.y(z) - view.y(back);
    final inset = w - view.half(back) * 0.95;
    canvas.save();
    canvas.translate(view.center, view.y(z));
    Paint paint(Color c) => Paint()..color = c.withValues(alpha: alpha);

    void piece(double from, double to) {
      final front = Rect.fromLTRB(from * w, -h, to * w, 0);
      canvas
        ..drawOval(
          Rect.fromLTRB(from * w, -h * 0.1, to * w, h * 0.35),
          Paint()..color = Colors.black.withValues(alpha: 0.3 * alpha),
        )
        ..drawPath(
          Path()
            ..moveTo(front.left, -h)
            ..lineTo(front.right, -h)
            ..lineTo(front.right - inset * to.sign, -h - rise)
            ..lineTo(front.left - inset * from.sign, -h - rise)
            ..close(),
          paint(ready ? const Color(0xFFB9F6CA) : _woodTop),
        )
        ..drawRect(front, paint(ready ? const Color(0xFF4CAF50) : _wood));
      final grain = paint(ready ? const Color(0xFF2E7D32) : _woodDark)
        ..strokeWidth = max(1, h / b.height.logs * 0.06)
        ..style = PaintingStyle.stroke;
      // Für jede Höhe ein Holz mehr, damit man sie von Weitem erkennt.
      final log = h / b.height.logs;
      for (var n = 0; n < b.height.logs; n++) {
        for (final (i, y) in const [0.35, 0.7].indexed) {
          final shift = (i + n).isEven ? 0.05 : 0.18;
          canvas.drawLine(
            Offset(front.left + front.width * shift, -log * (n + y)),
            Offset(front.right - front.width * (0.23 - shift), -log * (n + y)),
            grain,
          );
        }
        canvas.drawRect(
          Rect.fromLTRB(front.left, -log * (n + 1), front.right, -log * n),
          grain,
        );
      }
    }

    if (broken == 0) {
      piece(-1, 1);
    } else {
      for (final s in [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(s * w * 0.3 * broken, 0);
        canvas.rotate(s * 0.35 * broken);
        s < 0 ? piece(-1, 0) : piece(0, 1);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BeltPainter old) => true;
}

/// Die Figur auf dem Band, [time] in Sekunden: für das Bild im Menü (steht)
/// und zum Vormachen (läuft).
class BeamScenePainter extends CustomPainter {
  const BeamScenePainter(this.time);

  final double time;

  /// Alle so viele Sekunden kommt ein Balken.
  static const period = 2.4;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final side = size.shortestSide;
    final rect =
        Alignment.center.inscribe(Size.square(side), Offset.zero & size);
    final view = BeltView(
      center: rect.center.dx,
      feet: rect.top + side * 0.7,
      leg: side * 0.3,
    );
    final n = (time / period).floor();
    final beams = [
      for (var i = n - 1; i < n + 3; i++)
        Beam(i * period, BeamHeight.values[i % 3]),
    ];
    BeltPainter belt(bool behind) => BeltPainter(
          view: view,
          tier: BeamTier.beginner,
          beams: beams,
          time: () => time,
          behind: behind,
        );
    belt(true).paint(canvas, size);

    // In der Luft, während der Balken unter den Füßen durchläuft.
    final near = (time / period).round() * period;
    final x = ((time - near) / 0.35).clamp(-1.0, 1.0);
    final lift = 1 - x * x;
    canvas.save();
    canvas.translate(rect.center.dx, view.feet);
    canvas.scale(side * 0.68 / 100);
    canvas.translate(0, -45);
    JackPainter.paintKid(canvas, open: 0.12 + 0.3 * lift, lift: 15 * lift);
    canvas.restore();
    belt(false).paint(canvas, size);
  }

  @override
  bool shouldRepaint(BeamScenePainter old) => old.time != time;
}
