import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'word_game_screen.dart';
import 'word_levels.dart';
import 'word_progress.dart';

/// Wortsuche: Auswahl der Level (Thema, Feldgröße, Sterne).
class WordLevelScreen extends StatelessWidget {
  const WordLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final WordProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: wordBackground),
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

    final headerHeight = titleSize * 1.25 + subtitleSize * 1.4 + unit * 13;
    final gridW = w - 2 * pad;
    final gridH = h - 2 * pad - headerHeight;
    final count = wordLevels.length;

    // Spaltenzahl wählen, bei der die Karten am größten werden.
    var bestCols = 4;
    var bestSize = 0.0;
    for (var cols = 2; cols <= count; cols++) {
      final rows = (count / cols).ceil();
      final cw = (gridW - gap * (cols - 1)) / cols;
      final ch = (gridH - gap * (rows - 1)) / rows;
      final size = min(cw, ch * 1.3);
      if (size > bestSize) {
        bestSize = size;
        bestCols = cols;
      }
    }
    final rows = (count / bestCols).ceil();
    final cardW = (gridW - gap * (bestCols - 1)) / bestCols;
    final cardH = (gridH - gap * (rows - 1)) / rows;
    final cardWidth = min(cardW, cardH * 1.5);
    final cardHeight = min(cardH, cardWidth * 1.1);

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            children: [
              Text(
                'Wortsuche',
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Finde alle Wörter im Buchstabenfeld!',
                style: TextStyle(fontSize: subtitleSize, color: Colors.white70),
              ),
              SizedBox(height: unit * 1.5),
              SizedBox(
                height: unit * 7,
                child: FittedBox(
                  child: Row(
                    children: [
                      _HelpSwitch(
                        label: 'Farbige Wörter',
                        icon: Icons.palette_rounded,
                        unit: unit,
                        value: progress.colorWords,
                        onChanged: (v) => progress.colorWords = v,
                      ),
                      SizedBox(width: unit * 3),
                      _HelpSwitch(
                        label: 'Anfangsbuchstaben zeigen',
                        icon: Icons.my_location_rounded,
                        unit: unit,
                        value: progress.markStarts,
                        onChanged: (v) => progress.markStarts = v,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: unit * 2),
              Expanded(
                child: Center(
                  child: Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final level in wordLevels)
                        _WordLevelCard(
                          level: level,
                          width: cardWidth,
                          height: cardHeight,
                          unlocked: progress.isUnlocked(level.number),
                          stars: progress.starsFor(level.number),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => WordGameScreen(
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

/// Schalter für eine Hilfe, gilt für alle Level dieses Profils.
class _HelpSwitch extends StatelessWidget {
  const _HelpSwitch({
    required this.label,
    required this.icon,
    required this.unit,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final double unit;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = value ? const Color(0xFF263238) : Colors.white;
    return Semantics(
      toggled: value,
      child: Material(
        color: value ? const Color(0xFFFFD54F) : Colors.white12,
        borderRadius: BorderRadius.circular(unit * 3.5),
        child: InkWell(
          borderRadius: BorderRadius.circular(unit * 3.5),
          onTap: () => onChanged(!value),
          child: Padding(
            padding:
                EdgeInsets.symmetric(horizontal: unit * 2.5, vertical: unit),
            child: Row(
              children: [
                Icon(icon, size: unit * 4.5, color: color),
                SizedBox(width: unit),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: unit * 3.2,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                SizedBox(width: unit),
                Icon(
                  value
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: unit * 4.5,
                  color: color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WordLevelCard extends StatelessWidget {
  const _WordLevelCard({
    required this.level,
    required this.width,
    required this.height,
    required this.unlocked,
    required this.stars,
    required this.onTap,
  });

  final WordLevel level;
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
        color: unlocked ? const Color(0xFF26A69A) : Colors.blueGrey,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: unlocked ? onTap : null,
          child: SizedBox(
            width: width,
            height: height,
            child: Padding(
              padding: EdgeInsets.all(u * 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    child: Text(
                      level.theme,
                      style: TextStyle(
                        fontSize: u * 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(height: u * 2),
                  Text(
                    '${level.size}×${level.size} · ${level.words.length} Wörter',
                    style: TextStyle(fontSize: u * 9, color: Colors.white),
                  ),
                  SizedBox(height: u * 4),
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
      ),
    );
  }
}
