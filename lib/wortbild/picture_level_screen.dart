import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../silben/memory_card.dart';
import '../widgets/audio_toggles.dart';
import 'picture_game_screen.dart';
import 'picture_levels.dart';
import 'picture_progress.dart';

/// Bild für die Karte im Hauptmenü: das Paar „Auto“.
class PictureArt extends StatelessWidget {
  const PictureArt({super.key});

  @override
  Widget build(BuildContext context) {
    final auto = wordsFor(1)[1];
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: syllableBackground),
      child: LayoutBuilder(
        builder: (context, c) {
          final size = c.biggest.shortestSide * 0.4;
          Widget card({required bool isPicture, required bool open}) => Padding(
                padding: EdgeInsets.all(size * 0.06),
                child: pictureMemoryCard(auto,
                    isPicture: isPicture,
                    size: size,
                    open: open,
                    matched: open),
              );
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Row(children: [
                  card(isPicture: false, open: true),
                  card(isPicture: true, open: false),
                ]),
                Row(children: [
                  card(isPicture: false, open: false),
                  card(isPicture: true, open: true),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Levelauswahl: Jede Karte zeigt ein Bild aus dem Level.
class PictureLevelScreen extends StatelessWidget {
  const PictureLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final PictureProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: syllableBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) => LayoutBuilder(builder: (context, c) {
              final unit = c.biggest.shortestSide / 100;
              return Padding(
                padding: EdgeInsets.all(unit * 3),
                child: Column(
                  children: [
                    _header(context, unit),
                    SizedBox(height: unit * 2),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, c) => CardGrid(
                          count: pictureLevelWords.length,
                          area: c.biggest,
                          builder: (i, size) => _card(context, i + 1, size),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, double unit) => Row(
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
                'Wort-Bild-Memory',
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
      );

  Widget _card(BuildContext context, int level, double side) {
    const ink = Color(0xFF263238);
    final open = progress.isUnlocked(level);
    final stars = progress.starsFor(level);
    final radius = BorderRadius.circular(side * 0.16);
    return Semantics(
      button: true,
      label: 'Level $level${open ? '' : ', noch gesperrt'}',
      excludeSemantics: true,
      child: Opacity(
        opacity: open ? 1 : 0.45,
        child: Material(
          color: const Color(0xFFFFF8E7),
          borderRadius: radius,
          child: InkWell(
            key: ValueKey('level$level'),
            borderRadius: radius,
            onTap: open
                ? () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PictureGameScreen(
                          level: level,
                          progress: progress,
                          sound: sound,
                        ),
                      ),
                    )
                : null,
            child: SizedBox.square(
              dimension: side,
              child: Stack(
                children: [
                  Positioned(
                    left: side * 0.09,
                    top: side * 0.05,
                    child: Text(
                      '$level',
                      style: TextStyle(
                        fontSize: max(12, side * 0.16),
                        fontWeight: FontWeight.w900,
                        color: ink,
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, -0.1),
                    child: Text(
                      wordsFor(level).last.emoji!,
                      style: TextStyle(fontSize: side * 0.4, height: 1.2),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, 0.88),
                    child: open
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < 3; i++)
                                Icon(
                                  i < stars
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: side * 0.22,
                                  color: const Color(0xFFF9A825),
                                ),
                            ],
                          )
                        : Icon(Icons.lock_rounded,
                            size: side * 0.2, color: ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
