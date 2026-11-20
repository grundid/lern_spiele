import 'package:flutter/material.dart';

import 'tierdoku_game_screen.dart';

/// Kleines Bild für die Hauptmenü-Karte: ein 4×4-Feld mit Farbbereichen
/// und vier Tieren.
class TierDokuArt extends StatelessWidget {
  const TierDokuArt({super.key});

  static const _regions = ['AABB', 'ACCB', 'DDCB', 'DDCC'];
  static const _animals = {
    (0, 1): '🐱',
    (1, 3): '🐶',
    (2, 0): '🐰',
    (3, 2): '🦊'
  };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cell = c.maxWidth / 4;
        return Column(
          children: [
            for (var r = 0; r < 4; r++)
              Row(
                children: [
                  for (var col = 0; col < 4; col++)
                    Container(
                      width: cell,
                      height: cell,
                      decoration: BoxDecoration(
                        color:
                            regionColors[_regions[r].codeUnitAt(col) - 65 + 1],
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.12),
                          width: 0.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _animals[(r, col)] ?? '',
                        style: TextStyle(fontSize: cell * 0.6),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
