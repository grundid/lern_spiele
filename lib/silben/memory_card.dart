import 'dart:math';

import 'package:flutter/material.dart';

import '../buchstaben/letter_levels.dart';

/// Hintergrund des Silbenmemorys (Menü und Spiel).
const syllableBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF4A2C7A), Color(0xFF1E1440)],
);

const _ink = Color(0xFF263238);
const matchColor = Color(0xFF66BB6A);

/// Die Silben eines Wortes abwechselnd blau und rot, wie in vielen Fibeln.
const syllableColors = [Color(0xFF1565C0), Color(0xFFC62828)];

/// Schriftgröße einer Silbe im Verhältnis zu ihrer Karte.
double syllableScale(String text) =>
    switch (text.length) { <= 2 => 0.5, 3 => 0.4, 4 => 0.33, _ => 0.27 };

/// Quadratische Karten so groß wie möglich, ohne halbe Reihe.
class CardGrid extends StatelessWidget {
  const CardGrid({
    super.key,
    required this.count,
    required this.area,
    required this.builder,
  });

  final int count;
  final Size area;
  final Widget Function(int index, double size) builder;

  @override
  Widget build(BuildContext context) {
    var cols = count, cell = 0.0;
    for (var k = 1; k <= count; k++) {
      if (count % k != 0) continue;
      final size = min(area.width / k, area.height / (count ~/ k));
      if (size > cell) (cols, cell) = (k, size);
    }
    cell = min(cell, area.shortestSide * 0.4);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < count ~/ cols; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = r * cols; i < (r + 1) * cols; i++)
                  Padding(
                    padding: EdgeInsets.all(cell * 0.05),
                    child: builder(i, cell * 0.9),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Eine Memorykarte, die sich beim Aufdecken umdreht.
class MemoryCard extends StatelessWidget {
  const MemoryCard({
    super.key,
    required this.text,
    required this.size,
    this.open = false,
    this.matched = false,
    this.speaking = false,
    this.onTap,
    this.face,
    this.backIcon = Icons.volume_up_rounded,
    this.backColors = const [Color(0xFF9575CD), Color(0xFF5E35B1)],
    this.closedLabel = 'Verdeckte Karte',
  });

  final String text;
  final double size;
  final bool open;
  final bool matched;

  /// Diese Silbe wird gerade vorgelesen.
  final bool speaking;
  final VoidCallback? onTap;

  /// Vorderseite statt der Silbe [text].
  final Widget? face;
  final IconData backIcon;
  final List<Color> backColors;
  final String closedLabel;

  @override
  Widget build(BuildContext context) {
    // Verdeckt darf die Silbe auch der Bildschirmleser nicht verraten.
    return Semantics(
      button: true,
      label: open ? text : closedLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: onTap == null ? null : (_) => onTap!(),
        child: AnimatedScale(
          scale: speaking ? 1.06 : 1,
          duration: const Duration(milliseconds: 160),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: open ? 1 : 0),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            builder: (context, t, _) {
              final front = t > 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.6 / size)
                  ..rotateY((front ? t - 1 : t) * pi),
                child: front ? _front() : _back(),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _side(
          {required Widget child,
          Color? color,
          Gradient? gradient,
          required Color border}) =>
      Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          gradient: gradient,
          borderRadius: BorderRadius.circular(size * 0.16),
          border: Border.all(color: border, width: size * 0.045),
          boxShadow: [
            BoxShadow(
              color: Colors.black38,
              blurRadius: size * 0.06,
              offset: Offset(0, size * 0.03),
            ),
          ],
        ),
        child: child,
      );

  Widget _front() => _side(
        color: matched ? const Color(0xFFDFF5E1) : const Color(0xFFFFF8E7),
        border: matched ? matchColor : const Color(0xFFFFB74D),
        child: face ??
            GrundLetter(
              text,
              box: size * 0.9,
              fontSize: size *
                  switch (text.length) { <= 2 => 0.5, 3 => 0.4, _ => 0.33 },
              color: _ink,
            ),
      );

  Widget _back() => _side(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: backColors,
        ),
        border: const Color(0xFFD1C4E9),
        child: Icon(backIcon, size: size * 0.42, color: Colors.white54),
      );
}
