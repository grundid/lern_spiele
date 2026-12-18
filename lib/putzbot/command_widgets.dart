import 'dart:math';

import 'package:flutter/material.dart';

import 'bot_model.dart';

/// Farbe eines Befehlsknopfs.
Color commandColor(BotCommand c) => switch (c) {
      BotCommand.forward => const Color(0xFF42A5F5),
      BotCommand.jump => const Color(0xFFAB47BC),
      BotCommand.turnLeft => const Color(0xFFFFA726),
      BotCommand.turnRight => const Color(0xFFFFA726),
      BotCommand.suck => const Color(0xFF26A69A),
    };

/// Name eines Befehls (für Vorlesen und Tooltips).
String commandName(BotCommand c) => switch (c) {
      BotCommand.forward => 'Vorwärts',
      BotCommand.jump => 'Hüpfen',
      BotCommand.turnLeft => 'Links drehen',
      BotCommand.turnRight => 'Rechts drehen',
      BotCommand.suck => 'Saugen',
    };

/// Kurze Beschriftung auf dem Knopf.
String commandLabel(BotCommand c) => switch (c) {
      BotCommand.forward => 'Vor',
      BotCommand.jump => 'Hüpfen',
      BotCommand.turnLeft => 'Links',
      BotCommand.turnRight => 'Rechts',
      BotCommand.suck => 'Saugen',
    };

/// Weißes Symbol eines Befehls.
class CommandIconPainter extends CustomPainter {
  const CommandIconPainter(this.command, {this.color = Colors.white});

  final BotCommand command;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset p(double x, double y) => Offset(x * s, y * s);

    switch (command) {
      case BotCommand.forward:
        canvas.drawPath(
          Path()
            ..moveTo(p(0.5, 0.12).dx, p(0.5, 0.12).dy)
            ..lineTo(p(0.84, 0.5).dx, p(0.84, 0.5).dy)
            ..lineTo(p(0.63, 0.5).dx, p(0.63, 0.5).dy)
            ..lineTo(p(0.63, 0.86).dx, p(0.63, 0.86).dy)
            ..lineTo(p(0.37, 0.86).dx, p(0.37, 0.86).dy)
            ..lineTo(p(0.37, 0.5).dx, p(0.37, 0.5).dy)
            ..lineTo(p(0.16, 0.5).dx, p(0.16, 0.5).dy)
            ..close(),
          fill,
        );
      case BotCommand.jump:
        // Hüpfer: Bogen-Pfeil vom Boden hoch und wieder herunter (gilt
        // für Stufen hinauf und hinunter).
        canvas.drawLine(
          p(0.06, 0.9),
          p(0.94, 0.9),
          Paint()
            ..color = color.withValues(alpha: 0.7)
            ..strokeWidth = s * 0.07
            ..strokeCap = StrokeCap.round,
        );
        final start = p(0.16, 0.78);
        final ctrl = p(0.5, -0.12);
        final end = p(0.8, 0.66);
        canvas.drawPath(
          Path()
            ..moveTo(start.dx, start.dy)
            ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy),
          stroke,
        );
        _arrowHead(canvas, end, end - ctrl, s * 0.24, fill);
      case BotCommand.turnLeft:
      case BotCommand.turnRight:
        if (command == BotCommand.turnRight) {
          canvas.translate(s, 0);
          canvas.scale(-1, 1);
        }
        final a = p(0.68, 0.86);
        final b = p(0.68, 0.5);
        final end = p(0.38, 0.3);
        canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..lineTo(b.dx, b.dy)
            ..quadraticBezierTo(b.dx, end.dy, end.dx, end.dy),
          stroke,
        );
        _arrowHead(canvas, end, const Offset(-1, 0), s * 0.22, fill);
      case BotCommand.suck:
        // Saugdüse mit Wirbel.
        final hose = Path()
          ..moveTo(p(0.88, 0.12).dx, p(0.88, 0.12).dy)
          ..quadraticBezierTo(p(0.84, 0.42).dx, p(0.84, 0.42).dy,
              p(0.6, 0.46).dx, p(0.6, 0.46).dy);
        canvas.drawPath(hose, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(p(0.66, 0.38).dx, p(0.66, 0.38).dy)
            ..lineTo(p(0.66, 0.56).dx, p(0.66, 0.56).dy)
            ..lineTo(p(0.4, 0.8).dx, p(0.4, 0.8).dy)
            ..lineTo(p(0.2, 0.58).dx, p(0.2, 0.58).dy)
            ..close(),
          fill,
        );
        final dots = Paint()..color = color.withValues(alpha: 0.85);
        canvas.drawCircle(p(0.14, 0.86), s * 0.05, dots);
        canvas.drawCircle(p(0.27, 0.92), s * 0.035, dots);
        canvas.drawCircle(p(0.08, 0.72), s * 0.03, dots);
    }
  }

  void _arrowHead(
      Canvas canvas, Offset tip, Offset dir, double size, Paint paint) {
    final d = dir / dir.distance;
    final n = Offset(-d.dy, d.dx);
    final base = tip - d * size * 0.6;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx + d.dx * size * 0.5, tip.dy + d.dy * size * 0.5)
        ..lineTo(base.dx + n.dx * size * 0.7, base.dy + n.dy * size * 0.7)
        ..lineTo(base.dx - n.dx * size * 0.7, base.dy - n.dy * size * 0.7)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(CommandIconPainter old) =>
      old.command != command || old.color != color;
}

/// Ein Befehlsknopf mit „3D“-Kante.
class CommandTile extends StatelessWidget {
  const CommandTile({
    super.key,
    required this.command,
    required this.size,
    this.onTap,
    this.active = false,
    this.dimmed = false,
  });

  final BotCommand command;
  final double size;
  final VoidCallback? onTap;

  /// Wird gerade ausgeführt (leuchtet auf).
  final bool active;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final color = commandColor(command);
    final dark = Color.lerp(color, Colors.black, 0.3)!;
    final edge = size * 0.07;
    final radius = BorderRadius.circular(size * 0.2);
    return Tooltip(
      message: commandName(command),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: active ? 1.12 : 1,
          duration: const Duration(milliseconds: 150),
          child: Opacity(
            opacity: dimmed ? 0.45 : 1,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: dark,
                borderRadius: radius,
                boxShadow: [
                  if (active)
                    BoxShadow(
                      color: const Color(0xFFFFF176),
                      blurRadius: size * 0.2,
                      spreadRadius: size * 0.06,
                    ),
                ],
              ),
              padding: EdgeInsets.only(bottom: edge),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color.lerp(color, Colors.white, 0.18)!, color],
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                    size * 0.1, size * 0.1, size * 0.1, size * 0.06),
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: size * 0.08),
                        child: CustomPaint(
                          painter: CommandIconPainter(command),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                    SizedBox(height: size * 0.03),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        commandLabel(command),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: size * 0.19,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: dark,
                              offset: Offset(0, size * 0.015),
                              blurRadius: size * 0.02,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die Leiste mit allen verfügbaren Befehlen.
class CommandPalette extends StatelessWidget {
  const CommandPalette({
    super.key,
    required this.commands,
    required this.size,
    required this.onTap,
    this.enabled = true,
  });

  final List<BotCommand> commands;
  final double size;
  final ValueChanged<BotCommand> onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: size * 0.22,
      runSpacing: size * 0.22,
      alignment: WrapAlignment.center,
      children: [
        for (final c in commands)
          CommandTile(
            command: c,
            size: size,
            dimmed: !enabled,
            onTap: enabled ? () => onTap(c) : null,
          ),
      ],
    );
  }
}

/// Das Programmfeld: Plätze für Befehle, der laufende leuchtet auf.
class ProgramPanel extends StatelessWidget {
  const ProgramPanel({
    super.key,
    required this.title,
    required this.program,
    required this.capacity,
    required this.slotSize,
    this.columns = 4,
    this.activeIndex,
    this.onRemove,
    this.trailing,
  });

  final String title;
  final List<BotCommand> program;
  final int capacity;
  final double slotSize;
  final int columns;
  final int? activeIndex;
  final ValueChanged<int>? onRemove;

  /// Optional rechts neben dem Titel (z. B. ein Leeren-Knopf).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final gap = slotSize * 0.14;
    final pad = slotSize * 0.18;
    return Container(
      width: columns * slotSize +
          (columns - 1) * gap +
          2 * pad +
          slotSize * 0.1 +
          1,
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(slotSize * 0.25),
        border:
            Border.all(color: const Color(0xFFFFCC80), width: slotSize * 0.05),
        boxShadow: const [
          BoxShadow(
              color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: slotSize * 0.28,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF8D6E63),
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          SizedBox(height: gap),
          Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var i = 0; i < capacity; i++)
                i < program.length
                    ? CommandTile(
                        command: program[i],
                        size: slotSize,
                        active: i == activeIndex,
                        onTap: onRemove == null ? null : () => onRemove!(i),
                      )
                    : _EmptySlot(size: slotSize),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF3E5C8),
        borderRadius: BorderRadius.circular(size * 0.2),
        border: Border.all(
            color: const Color(0xFFE0C9A0), width: max(1, size * 0.03)),
      ),
    );
  }
}

/// Runder Werkzeug-Knopf mit „3D“-Kante (z. B. Zurücksetzen).
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.icon,
    required this.color,
    required this.size,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final double size;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Color.lerp(color, Colors.black, 0.3)!;
    final radius = BorderRadius.circular(size * 0.22);
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.45 : 1,
          child: Container(
            width: size,
            height: size,
            padding: EdgeInsets.only(bottom: size * 0.08),
            decoration: BoxDecoration(color: dark, borderRadius: radius),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(color, Colors.white, 0.2)!, color],
                ),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: Colors.white, size: size * 0.6),
            ),
          ),
        ),
      ),
    );
  }
}

/// Großer Start-/Stopp-Knopf.
class RunButton extends StatelessWidget {
  const RunButton({
    super.key,
    required this.running,
    required this.size,
    required this.onTap,
  });

  final bool running;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = running ? const Color(0xFFE53935) : const Color(0xFF43A047);
    final dark = Color.lerp(color, Colors.black, 0.3)!;
    final radius = BorderRadius.circular(size * 0.22);
    return Tooltip(
      message: running ? 'Anhalten' : 'Los!',
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            width: size * 1.6,
            height: size,
            padding: EdgeInsets.only(bottom: size * 0.08),
            decoration: BoxDecoration(color: dark, borderRadius: radius),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(color, Colors.white, 0.2)!, color],
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                running ? Icons.stop_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: size * 0.7,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
