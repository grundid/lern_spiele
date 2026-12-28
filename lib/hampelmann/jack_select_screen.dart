import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../bewegung/body_source.dart';
import '../bewegung/motion_select_screen.dart';
import 'jack_art.dart';
import 'jack_counter.dart';
import 'jack_game_screen.dart';
import 'jack_progress.dart';

/// Auswahl beim Hampelmann.
class JackSelectScreen extends StatelessWidget {
  const JackSelectScreen({
    super.key,
    required this.progress,
    required this.sound,
    this.source,
  });

  final JackProgress progress;
  final SoundService sound;

  /// Für Tests; sonst die Kamera.
  final BodySource Function()? source;

  @override
  Widget build(BuildContext context) => MotionSelectScreen<JackTier>(
        title: 'Hampelmann',
        background: jackBackground,
        demo: const JackDemo(),
        progress: progress,
        sound: sound,
        openRound: (round) => JackGameScreen(
          round: round,
          progress: progress,
          sound: sound,
          source: source?.call() ?? CameraBodySource(),
        ),
      );
}
