import 'dart:math';

import 'package:flutter/material.dart';

import 'bot_painter.dart';

const _ink = Color(0xFF2E3B47);
const _border = Color(0xFF9ED3C8);

/// Putzbot als kleines Bild: schaut zum Spieler, lacht, wippt und
/// blinzelt.
class BotPortrait extends StatefulWidget {
  const BotPortrait({super.key});

  @override
  State<BotPortrait> createState() => _BotPortraitState();
}

class _BotPortraitState extends State<BotPortrait>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PortraitPainter(_clock),
      child: const SizedBox.expand(),
    );
  }
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.clock) : super(repaint: clock);

  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 4; // Sekunden innerhalb der Schleife
    // Kurz vor Ende der Schleife blinzeln.
    final blink = t > 3.6 && t < 3.78 ? sin((t - 3.6) / 0.18 * pi) : 0.0;
    final v = BotVisual()
      ..angle = 0.5 // schaut zum Spieler
      ..mood = blink > 0 ? BotMood.normal : BotMood.happy
      ..blink = blink
      ..antenna = sin(t * pi) * 0.5
      ..squashY = 1 + sin(t * pi) * 0.015;
    final scale = min(size.height / (botHeight + 8), size.width / 90);
    paintBot(
      canvas,
      v,
      Offset(size.width / 2, size.height - 2),
      scale,
    );
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => false;
}

/// Sprechblase des Tutors mit Putzbot daneben.
///
/// [vertical]: Blase oben, Putzbot darunter (für die Seite im Querformat);
/// sonst Putzbot links, Blase rechts (Hochformat).
class TutorPanel extends StatelessWidget {
  const TutorPanel({
    super.key,
    required this.text,
    required this.step,
    required this.steps,
    required this.unit,
    required this.vertical,
    this.onNext,
    this.onRepeat,
  });

  final String text;

  /// Welche Erklärung gerade dran ist (ab 0) und wie viele es gibt.
  final int step;
  final int steps;
  final double unit;
  final bool vertical;

  /// Zur nächsten Erklärung (null = keine weitere).
  final VoidCallback? onNext;

  /// Text nochmal vorlesen.
  final VoidCallback? onRepeat;

  @override
  Widget build(BuildContext context) {
    final bubble = _Bubble(
      unit: unit,
      tail: vertical ? AxisDirection.down : AxisDirection.left,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              text,
              key: ValueKey(step),
              style: TextStyle(
                fontFamily: 'Grundschrift',
                fontSize: unit * 3.6,
                height: 1.3,
                color: _ink,
              ),
            ),
          ),
          SizedBox(height: unit * 1.5),
          Row(
            children: [
              _RoundIcon(
                icon: Icons.volume_up_rounded,
                tooltip: 'Nochmal vorlesen',
                size: unit * 6,
                color: const Color(0xFF26A69A),
                onTap: onRepeat,
              ),
              SizedBox(width: unit * 1.5),
              if (steps > 1)
                Expanded(
                  child: Wrap(
                    spacing: unit * 0.8,
                    children: [
                      for (var i = 0; i < steps; i++)
                        Container(
                          width: unit * 1.4,
                          height: unit * 1.4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == step
                                ? const Color(0xFF26A69A)
                                : const Color(0xFFCFE8E3),
                          ),
                        ),
                    ],
                  ),
                )
              else
                const Spacer(),
              if (onNext != null)
                _RoundIcon(
                  icon: Icons.arrow_forward_rounded,
                  tooltip: 'Weiter',
                  size: unit * 6,
                  color: const Color(0xFFFFA726),
                  onTap: onNext,
                ),
            ],
          ),
        ],
      ),
    );

    final avatar = SizedBox(
      width: unit * 16,
      height: unit * 20,
      child: const BotPortrait(),
    );

    if (vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          bubble,
          SizedBox(height: unit * 0.5),
          avatar,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        avatar,
        SizedBox(width: unit * 0.5),
        Expanded(child: bubble),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.tooltip,
    required this.size,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final double size;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color.lerp(color, Colors.black, 0.35)!,
                offset: Offset(0, size * 0.08),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: size * 0.6),
        ),
      ),
    );
  }
}

/// Weiße Sprechblase mit Spitze zur Figur.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.unit, required this.tail, required this.child});

  final double unit;
  final AxisDirection tail;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tailSize = unit * 3;
    return CustomPaint(
      painter: _BubblePainter(
        tail: tail,
        tailSize: tailSize,
        radius: unit * 3,
        borderWidth: unit * 0.5,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left: unit * 3 + (tail == AxisDirection.left ? tailSize : 0),
          right: unit * 3,
          top: unit * 2.5,
          bottom: unit * 2.5 + (tail == AxisDirection.down ? tailSize : 0),
        ),
        child: child,
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter({
    required this.tail,
    required this.tailSize,
    required this.radius,
    required this.borderWidth,
  });

  final AxisDirection tail;
  final double tailSize;
  final double radius;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTRB(
      tail == AxisDirection.left ? tailSize : 0,
      0,
      size.width,
      size.height - (tail == AxisDirection.down ? tailSize : 0),
    );
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(body, Radius.circular(radius)));
    final Path spike;
    if (tail == AxisDirection.down) {
      final x = body.center.dx;
      spike = Path()
        ..moveTo(x - tailSize, body.bottom - 1)
        ..lineTo(x, size.height)
        ..lineTo(x + tailSize * 0.2, body.bottom - 1)
        ..close();
    } else {
      final y = body.bottom - radius - tailSize;
      spike = Path()
        ..moveTo(body.left + 1, y)
        ..lineTo(0, y + tailSize * 1.1)
        ..lineTo(body.left + 1, y + tailSize * 0.9)
        ..close();
    }
    final shape = Path.combine(PathOperation.union, path, spike);
    canvas.drawShadow(shape, const Color(0x55000000), 4, false);
    canvas.drawPath(shape, Paint()..color = Colors.white);
    canvas.drawPath(
      shape,
      Paint()
        ..color = _border
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.tail != tail || old.tailSize != tailSize;
}

/// Der eingeklappte Tutor: runder Knopf mit Putzbot. Antippen holt die
/// Sprechblase zurück.
class TutorButton extends StatelessWidget {
  const TutorButton({super.key, required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Putzbot fragen',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _border, width: size * 0.05),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 6,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                // Nur Kopf und Oberkörper, damit er gut zu erkennen ist.
                child: ClipOval(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: size * 1.7,
                    maxWidth: size * 1.7,
                    child: Padding(
                      padding: EdgeInsets.only(top: size * 0.12),
                      child: const BotPortrait(),
                    ),
                  ),
                ),
              ),
              // Kleine Sprechblase mit „…“ als Hinweis.
              Positioned(
                right: -size * 0.08,
                top: -size * 0.08,
                child: Container(
                  width: size * 0.38,
                  height: size * 0.3,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFA726),
                    borderRadius: BorderRadius.circular(size * 0.15),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.more_horiz_rounded,
                    color: Colors.white,
                    size: size * 0.24,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ein- und Ausfahren des Tutors: von der Seite (links) herein, beim
/// Wegfahren wieder nach links hinaus.
Widget tutorSlide(Widget child, Animation<double> animation) {
  return ClipRect(
    child: SlideTransition(
      position: Tween(
        begin: const Offset(-1.1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      )),
      child: FadeTransition(opacity: animation, child: child),
    ),
  );
}
