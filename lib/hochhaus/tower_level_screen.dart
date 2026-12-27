import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'city_view.dart';
import 'tower_game_screen.dart';
import 'tower_progress.dart';
import 'tower_puzzle.dart';
import 'tower_puzzles.dart';

/// Bild für die Karte im Hauptmenü: eine kleine fertige Stadt.
class TowerArt extends StatelessWidget {
  const TowerArt({super.key});

  static const _puzzle = TowerPuzzle(3,
      top: [0, 0, 0], right: [0, 0, 0], bottom: [0, 0, 0], left: [0, 0, 0]);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: towerBackground),
      child: CustomPaint(
        size: Size.infinite,
        painter: CityPainter(
          puzzle: _puzzle,
          heights: const [3, 1, 2, 1, 2, 3, 2, 3, 1],
          time: () => 10,
          angle: () => pi / 5,
        ),
      ),
    );
  }
}

/// Levelauswahl, nach Größe der Stadt gruppiert.
class TowerLevelScreen extends StatelessWidget {
  const TowerLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final TowerProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: towerBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) =>
                  _layout(context, c.maxWidth, c.maxHeight),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, double w, double h) {
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    final gap = unit * 2;
    final cols = w > h ? 10 : 5;
    final card = min(
        (w - 2 * pad - gap * (cols - 1)) / cols, unit * (w > h ? 11.8 : 17));
    final sizes = {for (final p in towerPuzzles) p.size};
    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Zurück zu den Spielen',
                iconSize: unit * 6,
                color: Colors.white70,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Hochhausstadt',
                    style: TextStyle(
                      fontSize: unit * 7,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              AudioToggles(sound: sound, size: unit * 6),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final size in sizes) ...[
                    SizedBox(height: unit * 2),
                    Text(
                      size == 6 ? '6 × 6 – für Profis' : '$size × $size',
                      style: TextStyle(
                        fontSize: unit * 3.8,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFFE082),
                      ),
                    ),
                    SizedBox(height: unit),
                    Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final (i, p) in towerPuzzles.indexed)
                          if (p.size == size) _card(context, i + 1, card),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, int level, double side) {
    final open = progress.isUnlocked(level);
    final stars = progress.starsFor(level);
    final radius = BorderRadius.circular(side * 0.16);
    return Opacity(
      opacity: open ? 1 : 0.45,
      child: Material(
        color: towerColor(towerPuzzles[level - 1].size - 2),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: open
              ? () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TowerGameScreen(
                        level: level,
                        progress: progress,
                        sound: sound,
                      ),
                    ),
                  )
              : null,
          child: SizedBox.square(
            dimension: side,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$level',
                  style: TextStyle(
                    fontSize: side * 0.4,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1B2A4A),
                  ),
                ),
                if (open)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Icon(
                          i < stars
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: side * 0.24,
                          color: Colors.white,
                        ),
                    ],
                  )
                else
                  Icon(Icons.lock_rounded,
                      size: side * 0.24, color: const Color(0xFF1B2A4A)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
