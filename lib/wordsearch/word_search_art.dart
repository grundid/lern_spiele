import 'package:flutter/material.dart';

/// Kleines Bild für die Hauptmenü-Karte: ein Buchstabenfeld mit zwei
/// markierten Wörtern.
class WordSearchArt extends StatelessWidget {
  const WordSearchArt({super.key});

  static const _rows = [
    'HXMOND',
    'KATZEO',
    'EUPNOS',
    'LRDHIE',
    'SONNEA',
    'BAUMRI'
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cell = c.maxWidth / 6;
        Widget mark(int row, int col, int len, Color color) => Positioned(
              left: col * cell + cell * 0.1,
              top: row * cell + cell * 0.12,
              width: len * cell - cell * 0.2,
              height: cell * 0.76,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(cell),
                ),
              ),
            );
        return Container(
          color: const Color(0xFFFFF8E7),
          child: Stack(
            children: [
              mark(1, 0, 5, const Color(0xFFFFD180)),
              mark(4, 0, 5, const Color(0xFF80D8FF)),
              mark(0, 2, 4, const Color(0xFFB9F6CA)),
              for (var r = 0; r < 6; r++)
                for (var col = 0; col < 6; col++)
                  Positioned(
                    left: col * cell,
                    top: r * cell,
                    width: cell,
                    height: cell,
                    child: Center(
                      child: Text(
                        _rows[r][col],
                        style: TextStyle(
                          fontSize: cell * 0.55,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF263238),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}
