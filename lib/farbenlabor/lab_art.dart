import 'package:flutter/material.dart';

import 'tube_painter.dart';

/// Kleines Bild für die Hauptmenü-Karte: drei Reagenzgläser, eins fertig.
class LabArt extends StatelessWidget {
  const LabArt({super.key});

  static const _tubes = <List<Layer>>[
    [(color: 0, amount: 1), (color: 5, amount: 2), (color: 2, amount: 1)],
    [(color: 3, amount: 4)],
    [(color: 7, amount: 1), (color: 0, amount: 1), (color: 5, amount: 1)],
  ];

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF1E1546),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth * 0.17;
          final h = w * 3.9;
          return Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < _tubes.length; i++)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: w * 0.4),
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: CustomPaint(
                        painter: TubePainter(
                          layers: _tubes[i],
                          capacity: 4,
                          complete: i == 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
