import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'letter_game_screen.dart';
import 'letter_levels.dart';
import 'letter_progress.dart';

/// Auswahl des Buchstabens (Buchstabensuche, Nachspuren). Alle Buchstaben
/// sind offen.
class LetterLevelScreen extends StatelessWidget {
  const LetterLevelScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.starsFor,
    required this.openLevel,
    required this.sound,
    this.background = letterBackground,
    this.extras = const [],
    this.extraSpan = 3,
  });

  /// Auswahl für die Buchstabensuche.
  factory LetterLevelScreen.search({
    required LetterProgress progress,
    required SoundService sound,
  }) =>
      LetterLevelScreen(
        title: 'Buchstabensuche',
        subtitle: 'Finde die großen und kleinen Buchstaben!',
        progress: progress,
        starsFor: progress.starsFor,
        sound: sound,
        openLevel: (level) => LetterGameScreen(
          level: level,
          progress: progress,
          sound: sound,
        ),
      );

  final String title;
  final String subtitle;
  final Listenable progress;
  final int Function(int level) starsFor;
  final Widget Function(LetterLevel level) openLevel;
  final SoundService sound;
  final Gradient background;

  /// Zusätzliche Karten nach den Buchstaben (z. B. „Mein Name“), jede so
  /// breit wie [extraSpan] Buchstabenkarten. Erhalten Breite und Höhe.
  final List<Widget Function(BuildContext context, Size size)> extras;
  final int extraSpan;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: background),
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
    final gap = unit * 2;
    final titleSize = unit * 7.5;
    final subtitleSize = unit * 3;

    final headerHeight = titleSize * 1.25 + subtitleSize * 1.4 + unit * 3;
    final gridW = w - 2 * pad;
    final gridH = h - 2 * pad - headerHeight;
    final count = letterLevels.length + extras.length * extraSpan;

    // Eine breite Karte rutscht ganz in die nächste Zeile, wenn sie in der
    // letzten nicht mehr passt.
    int rowsFor(int cols) {
      var rows = (letterLevels.length / cols).ceil();
      var free = rows * cols - letterLevels.length;
      for (var i = 0; i < extras.length; i++) {
        if (free < extraSpan) {
          rows++;
          free = cols;
        }
        free -= extraSpan;
      }
      return rows;
    }

    // Spaltenzahl wählen, bei der die (quadratischen) Karten am größten werden.
    var bestCols = 6;
    var size = 0.0;
    for (var cols = extras.isEmpty ? 2 : extraSpan; cols <= count; cols++) {
      final rows = rowsFor(cols);
      final cw = (gridW - gap * (cols - 1)) / cols;
      final ch = (gridH - gap * (rows - 1)) / rows;
      if (min(cw, ch) > size) {
        size = min(cw, ch);
        bestCols = cols;
      }
    }

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: subtitleSize, color: Colors.white70),
              ),
              SizedBox(height: unit * 3),
              Expanded(
                child: Center(
                  child: SizedBox(
                    width: bestCols * size + (bestCols - 1) * gap,
                    child: Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final level in letterLevels)
                          _LetterLevelCard(
                            level: level,
                            size: size,
                            stars: starsFor(level.number),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => openLevel(level),
                              ),
                            ),
                          ),
                        for (final extra in extras)
                          extra(
                            context,
                            Size(
                                extraSpan * size + (extraSpan - 1) * gap, size),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: unit * 0.8,
          child: Text(
            grundschriftCredit,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: unit * 1.8, color: Colors.white38),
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

class _LetterLevelCard extends StatelessWidget {
  const _LetterLevelCard({
    required this.level,
    required this.size,
    required this.stars,
    required this.onTap,
  });

  final LetterLevel level;
  final double size;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = size / 100;
    final radius = BorderRadius.circular(u * 14);
    return Material(
      color: const Color(0xFFFFF8E7),
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GrundLetter(
                '',
                box: u * 56,
                fontSize: u * 46,
                span: TextSpan(children: [
                  TextSpan(
                    text: level.upper,
                    style: const TextStyle(color: Color(0xFFE65100)),
                  ),
                  TextSpan(
                    text: level.lower,
                    style: const TextStyle(color: Color(0xFF0277BD)),
                  ),
                ]),
              ),
              SizedBox(height: u * 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < stars ? Icons.star : Icons.star_border,
                      color: i < stars ? Colors.amber : Colors.black26,
                      size: u * 20,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kleines Bild für die Hauptmenü-Karte: Buchstabenfeld, in dem A und a
/// markiert sind.
class LetterArt extends StatelessWidget {
  const LetterArt({super.key});

  static const _rows = ['oAeH', 'dRaQ', 'aVOA', 'Häca'];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cell = c.maxWidth / 4;
        return Container(
          color: const Color(0xFFFFF8E7),
          child: Column(
            children: [
              for (final row in _rows)
                Row(
                  children: [
                    for (final ch in row.split(''))
                      Container(
                        width: cell * 0.86,
                        height: cell * 0.86,
                        margin: EdgeInsets.all(cell * 0.07),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ch == 'A'
                              ? upperColor
                              : ch == 'a'
                                  ? lowerColor
                                  : null,
                        ),
                        child: GrundLetter(
                          ch,
                          box: cell * 0.86,
                          fontSize: cell * 0.66,
                          color: const Color(0xFF263238),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
