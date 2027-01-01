import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../logic/level_progress.dart';
import '../silben/card_level_screen.dart';
import '../silben/memory_card.dart';

import 'picture_game_screen.dart';
import 'picture_levels.dart';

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

class PictureLevelScreen extends StatelessWidget {
  const PictureLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final LevelProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) => CardLevelScreen(
        title: 'Wort-Bild-Memory',
        progress: progress,
        sound: sound,
        pictures: [
          for (var l = 1; l <= pictureLevelWords.length; l++)
            wordsFor(l).last.emoji!,
        ],
        open: (level) =>
            PictureGameScreen(level: level, progress: progress, sound: sound),
      );
}
