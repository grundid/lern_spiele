import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'lab_game_screen.dart';
import 'lab_levels.dart';
import 'lab_progress.dart';
import 'tube_painter.dart';

/// Farbenlabor: Levelauswahl (Anzahl Farben, Sterne, gesperrt/offen).
class LabLevelScreen extends StatelessWidget {
  const LabLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final LabProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: labBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) => _buildLayout(context, c),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BuildContext context, BoxConstraints c) {
    final w = c.maxWidth;
    final h = c.maxHeight;
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    final gap = unit * 2.5;
    final titleSize = unit * 7.5;
    final subtitleSize = unit * 3;
    final headerHeight = titleSize * 1.25 + subtitleSize * 1.4 + unit * 3;
    final gridW = w - 2 * pad;
    final gridH = h - 2 * pad - headerHeight;
    final count = labLevels.length;

    var bestCols = 5;
    var bestSize = 0.0;
    for (var cols = 2; cols <= count; cols++) {
      final rows = (count / cols).ceil();
      final size = min(
        (gridW - gap * (cols - 1)) / cols,
        (gridH - gap * (rows - 1)) / rows,
      );
      if (size > bestSize) {
        bestSize = size;
        bestCols = cols;
      }
    }
    final rows = (count / bestCols).ceil();
    final cardW =
        min((gridW - gap * (bestCols - 1)) / bestCols, bestSize * 1.3);
    final cardH = min((gridH - gap * (rows - 1)) / rows, bestSize * 1.1);

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            children: [
              Text(
                'Farbenlabor',
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Sortiere die Farben – jedes Glas nur eine Farbe!',
                style: TextStyle(fontSize: subtitleSize, color: Colors.white70),
              ),
              SizedBox(height: unit * 3),
              Expanded(
                child: Center(
                  child: Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final level in labLevels)
                        _LevelCard(
                          level: level,
                          width: cardW,
                          height: cardH,
                          unlocked: progress.isUnlocked(level.number),
                          stars: progress.starsFor(level.number),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => LabGameScreen(
                                level: level,
                                progress: progress,
                                sound: sound,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: pad * 0.4,
          left: pad * 0.4,
          child: IconButton(
            tooltip: 'Zurück zu den Spielen',
            iconSize: unit * 6,
            color: Colors.white70,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        Positioned(
          top: pad * 0.4,
          right: pad * 0.4,
          child: AudioToggles(sound: sound, size: unit * 6),
        ),
      ],
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.width,
    required this.height,
    required this.unlocked,
    required this.stars,
    required this.onTap,
  });

  final LabLevel level;
  final double width;
  final double height;
  final bool unlocked;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = min(width, height) / 100;
    final radius = BorderRadius.circular(u * 14);
    return Opacity(
      opacity: unlocked ? 1 : 0.45,
      child: Material(
        color: unlocked ? const Color(0xFF7E57C2) : Colors.blueGrey,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: unlocked ? onTap : null,
          child: SizedBox(
            width: width,
            height: height,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${level.number}',
                  style: TextStyle(
                    fontSize: u * 34,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  '${level.colors} Farben',
                  style: TextStyle(fontSize: u * 11, color: Colors.white),
                ),
                SizedBox(height: u * 3),
                if (unlocked)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Icon(
                          i < stars ? Icons.star : Icons.star_border,
                          color: Colors.amber,
                          size: u * 15,
                        ),
                    ],
                  )
                else
                  Icon(Icons.lock, color: Colors.white, size: u * 15),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
