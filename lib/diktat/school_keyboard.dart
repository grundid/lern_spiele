import 'dart:math';

import 'package:flutter/material.dart';

import 'dictation_lists_screen.dart';

/// Großbuchstabe zu [c]; das ß bleibt, statt zu „SS“ zu werden.
String upperKey(String c) => c == 'ß' ? c : c.toUpperCase();

/// Eigene Tastatur in Grundschrift: keine Vorschläge, keine Verbesserung,
/// kein Mikrofon.
class SchoolKeyboard extends StatelessWidget {
  const SchoolKeyboard({
    super.key,
    required this.width,
    required this.height,
    required this.shift,
    required this.enabled,
    required this.extraKeys,
    required this.doneLabel,
    required this.onKey,
    required this.onShift,
    required this.onDelete,
    required this.onDone,
  });

  static const rows = ['qwertzuiopü', 'asdfghjklöä', 'yxcvbnmß'];

  /// Zeichen aus [words], die es auf der Tastatur nicht gibt (z. B. é).
  static List<String> extrasFor(Iterable<String> words) {
    final known = {...rows.join().split(''), ' ', '-'};
    return ({
      for (final w in words)
        for (final c in w.split('')) c.toLowerCase(),
    }..removeAll(known))
        .toList()
      ..sort();
  }

  final double width;
  final double height;
  final bool shift;
  final bool enabled;
  final List<String> extraKeys;
  final String doneLabel;
  final ValueChanged<String> onKey;
  final VoidCallback onShift;
  final VoidCallback onDelete;

  /// null = noch nichts zum Abgeben.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final rowCount = extraKeys.isEmpty ? 4 : 5;
    final w = width / 11;
    final h = height / rowCount;
    final gap = min(w, h) * 0.06;

    Widget key(Widget child, double units, VoidCallback? onTap,
            {Color color = paperColor, String? label}) =>
        SizedBox(
          width: w * units,
          height: h,
          child: Padding(
            padding: EdgeInsets.all(gap),
            child: Semantics(
              button: true,
              label: label,
              child: Material(
                color: onTap == null ? color.withValues(alpha: 0.45) : color,
                elevation: onTap == null ? 0 : 2,
                borderRadius: BorderRadius.circular(min(w, h) * 0.16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(min(w, h) * 0.16),
                  onTap: onTap,
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        );

    Widget letter(String c) {
      final shown = shift ? upperKey(c) : c;
      return key(
        Text(
          shown,
          style: TextStyle(
            fontFamily: schoolFont,
            fontSize: min(w * 0.72, h * 0.62),
            height: 1.1,
            color: inkColor,
          ),
        ),
        1,
        enabled ? () => onKey(shown) : null,
      );
    }

    final iconSize = min(w * 0.7, h * 0.55);
    const special = Color(0xFFB0D4DE);
    return SizedBox(
      width: width,
      height: height,
      child: Column(
        children: [
          if (extraKeys.isNotEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [for (final c in extraKeys.take(11)) letter(c)],
            ),
          for (final row in rows.take(2))
            Row(children: [for (final c in row.split('')) letter(c)]),
          Row(
            children: [
              key(
                Icon(Icons.arrow_upward_rounded,
                    size: iconSize, color: inkColor),
                1.5,
                enabled ? onShift : null,
                color: shift ? const Color(0xFFFFB74D) : special,
                label: 'Großbuchstabe',
              ),
              for (final c in rows[2].split('')) letter(c),
              key(
                Icon(Icons.backspace_outlined, size: iconSize, color: inkColor),
                1.5,
                enabled ? onDelete : null,
                color: special,
                label: 'Löschen',
              ),
            ],
          ),
          Row(
            children: [
              letter('-'),
              key(
                Icon(Icons.space_bar_rounded, size: iconSize, color: inkColor),
                6,
                enabled ? () => onKey(' ') : null,
                label: 'Leerzeichen',
              ),
              key(
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    doneLabel,
                    style: TextStyle(
                      fontSize: h * 0.4,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                4,
                onDone,
                color: const Color(0xFF43A047),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
