import 'dart:math';

import 'package:flutter/material.dart';

import '../buchstaben/letter_levels.dart';
import '../silben/memory_card.dart';
import 'type_game.dart';

const _body = Color(0xFF00695C);
const _bodyDark = Color(0xFF004D40);
const _paper = Color(0xFFFFFDF5);
const _ink = Color(0xFF263238);
const _help = Color(0xFFFFD54F);

/// Eine Zeile auf dem Papier.
class TypedLine {
  const TypedLine(this.parts, {this.emoji, this.cursor = false});

  /// Silben, wie sie geschrieben werden: „Li“, „mo“.
  final List<String> parts;
  final String? emoji;

  /// Hier wird gerade geschrieben.
  final bool cursor;
}

/// Schreibmaschine mit Papier und Silbentasten, füllt den ganzen Platz.
class Typewriter extends StatelessWidget {
  const Typewriter({
    super.key,
    required this.lines,
    required this.keys,
    required this.onKey,
    required this.side,
    this.help,
    this.wrong,
    this.wrongCount = 0,
    this.showAll = false,
  });

  final List<TypedLine> lines;

  /// Benutzbare Tasten; die übrigen sind noch leer.
  final Set<String> keys;
  final ValueChanged<String> onKey;

  /// Neben dem Papier: das Bild oder die Knöpfe.
  final Widget Function(double size) side;

  /// Diese Taste leuchtet.
  final String? help;

  /// Diese Taste wackelt, bei jedem Anstieg von [wrongCount] von vorn.
  final String? wrong;
  final int wrongCount;

  /// Alle Zeilen so klein, dass sie zusammen aufs Blatt passen.
  final bool showAll;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = typeKeyRows.first.length;
        final rows = typeKeyRows.length;
        // Die Tasten nehmen höchstens gut die halbe Höhe ein.
        final cell = min(
            min(c.maxWidth / (cols + 0.5), c.maxHeight * 0.56 / (rows + 0.5)),
            150.0);
        final width = cell * (cols + 0.5);
        final bodyHeight = cell * (rows + 0.5);
        final roller = cell * 0.32;
        final paperHeight = min(c.maxHeight - bodyHeight - roller, cell * 5);
        final sideWidth = width * 0.27;
        // Nur ganze Zeilen, damit oben keine angeschnitten ist.
        final fitting = max(2, (paperHeight / (cell * 0.9)).round());
        final visible = showAll ? max(fitting, lines.length) : fitting;
        return Center(
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: paperHeight,
                  child: Row(
                    // Das Papier steckt immer in der Walze.
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: sideWidth,
                        child: Center(
                            child: side(min(sideWidth, paperHeight) * 0.86)),
                      ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: cell * 0.4),
                          child: _Paper(
                            lines: lines,
                            lineHeight: paperHeight / visible,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _roller(width, roller),
                Container(
                  width: width,
                  height: bodyHeight,
                  padding: EdgeInsets.all(cell * 0.25),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_body, _bodyDark],
                    ),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(cell * 0.12),
                      bottom: Radius.circular(cell * 0.4),
                    ),
                  ),
                  child: Column(
                    children: [
                      for (final row in typeKeyRows)
                        Row(
                          children: [
                            for (final s in row)
                              _TypeKey(
                                key: ValueKey('taste_$s'),
                                syllable: s,
                                size: cell,
                                enabled: keys.contains(s),
                                glow: s == help,
                                shake: s == wrong ? wrongCount : 0,
                                onTap: () => onKey(s),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      });

  /// Die Walze mit den beiden Drehknöpfen.
  Widget _roller(double width, double height) => SizedBox(
        width: width,
        height: height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: height * 0.8,
              decoration: BoxDecoration(
                color: const Color(0xFF90A4AE),
                borderRadius: BorderRadius.circular(height * 0.3),
              ),
            ),
            Container(
              height: height,
              margin: EdgeInsets.symmetric(horizontal: height * 0.9),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF546E7A), _ink],
                ),
                borderRadius: BorderRadius.circular(height * 0.2),
              ),
            ),
          ],
        ),
      );
}

/// Das Blatt: Die aktuelle Zeile steht unten an der Walze, nach jedem Wort
/// rückt das Papier eine Zeile hoch.
class _Paper extends StatelessWidget {
  const _Paper({required this.lines, required this.lineHeight});

  final List<TypedLine> lines;
  final double lineHeight;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _paper,
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(lineHeight * 0.12)),
        ),
        padding: EdgeInsets.symmetric(horizontal: lineHeight * 0.3),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(lines.length),
          tween: Tween(begin: lines.length > 1 ? 1 : 0, end: 0),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          builder: (context, t, child) => Transform.translate(
              offset: Offset(0, t * lineHeight), child: child),
          child: SingleChildScrollView(
            reverse: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final l in lines) _line(l)],
            ),
          ),
        ),
      );

  Widget _line(TypedLine line) => Container(
        height: lineHeight,
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
                color: const Color(0xFFB0BEC5), width: lineHeight * 0.02),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              GrundLetter(
                line.parts.join(),
                box: lineHeight * 0.94,
                fontSize: lineHeight * 0.66,
                span: TextSpan(children: [
                  for (final (i, p) in line.parts.indexed)
                    TextSpan(
                        text: p,
                        style: TextStyle(color: syllableColors[i % 2])),
                ]),
              ),
              if (line.cursor)
                Container(
                  width: lineHeight * 0.06,
                  height: lineHeight * 0.6,
                  margin: EdgeInsets.only(left: lineHeight * 0.06),
                  color: const Color(0xFF90A4AE),
                ),
              if (line.emoji case final e?)
                Padding(
                  padding: EdgeInsets.only(left: lineHeight * 0.25),
                  child: Text(e,
                      style:
                          TextStyle(fontSize: lineHeight * 0.5, height: 1.2)),
                ),
            ],
          ),
        ),
      );
}

/// Runde Taste, die sich beim Drücken senkt.
class _TypeKey extends StatefulWidget {
  const _TypeKey({
    super.key,
    required this.syllable,
    required this.size,
    required this.enabled,
    required this.glow,
    required this.shake,
    required this.onTap,
  });

  final String syllable;
  final double size;
  final bool enabled;
  final bool glow;

  /// Größer als 0: falsche Taste, wackelt einmal.
  final int shake;
  final VoidCallback onTap;

  @override
  State<_TypeKey> createState() => _TypeKeyState();
}

class _TypeKeyState extends State<_TypeKey> {
  bool _down = false;

  void _press(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    if (!widget.enabled) {
      return SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(size * 0.08),
          child: const DecoratedBox(
            decoration:
                BoxDecoration(color: Colors.black12, shape: BoxShape.circle),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: widget.syllable,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          _press(true);
          widget.onTap();
        },
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(widget.shake),
          tween: Tween(begin: widget.shake > 0 ? 1 : 0, end: 0),
          duration: const Duration(milliseconds: 450),
          builder: (context, t, child) => Transform.translate(
            offset: Offset(sin(t * pi * 6) * t * size * 0.1, 0),
            child: child,
          ),
          child: AnimatedScale(
            scale: _down ? 0.9 : 1,
            duration: const Duration(milliseconds: 70),
            child: Container(
              width: size * 0.88,
              height: size * 0.88,
              margin: EdgeInsets.all(size * 0.06),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: widget.glow ? _help : const Color(0xFFFFF8E7),
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.glow
                      ? const Color(0xFFFF6F00)
                      : const Color(0xFFB0BEC5),
                  width: size * 0.05,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.glow ? _help : Colors.black45,
                    blurRadius: size * (widget.glow ? 0.25 : 0.05),
                    offset: Offset(0, widget.glow ? 0 : size * 0.04),
                  ),
                ],
              ),
              child: GrundLetter(
                widget.syllable,
                box: size * 0.76,
                fontSize: size * 0.44,
                color: _ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bild für die Karte im Hauptmenü: eine kleine Schreibmaschine.
class TypeArt extends StatelessWidget {
  const TypeArt({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: typeBackground),
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Container(
                  width: 62,
                  height: 34,
                  alignment: Alignment.center,
                  color: _paper,
                  child: const GrundLetter(
                    'Oma',
                    box: 32,
                    fontSize: 25,
                    span: TextSpan(children: [
                      TextSpan(
                          text: 'O',
                          style: TextStyle(color: Color(0xFF1565C0))),
                      TextSpan(
                          text: 'ma',
                          style: TextStyle(color: Color(0xFFC62828))),
                    ]),
                  ),
                ),
                Container(
                  width: 84,
                  height: 7,
                  decoration: BoxDecoration(
                    color: _ink,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Container(
                  width: 92,
                  height: 43,
                  decoration: BoxDecoration(
                    color: const Color(0xFF26A69A),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final n in [4, 4])
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            for (var i = 0; i < n; i++)
                              const CircleAvatar(
                                  radius: 8,
                                  backgroundColor: Color(0xFFFFF8E7)),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

const typeBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF5D4037), Color(0xFF2B1B17)],
);
