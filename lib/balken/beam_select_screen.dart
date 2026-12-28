import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../bewegung/body_source.dart';
import '../bewegung/motion_select_screen.dart';
import 'beam_game.dart';
import 'beam_game_screen.dart';
import 'beam_progress.dart';
import 'belt_painter.dart';

/// Bild für die Karte im Hauptmenü.
class BeamArt extends StatelessWidget {
  const BeamArt({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFB2EBF2), Color(0xFF4DB6AC)],
          ),
        ),
        // Kurz vor dem Balken, damit man ihn unter den Füßen sieht.
        child:
            CustomPaint(size: Size.infinite, painter: BeamScenePainter(-0.12)),
      );
}

/// Die Figur macht das Hüpfen vor.
class _BeamDemo extends StatefulWidget {
  const _BeamDemo();

  @override
  State<_BeamDemo> createState() => _BeamDemoState();
}

class _BeamDemoState extends State<_BeamDemo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 10),
  )..repeat();

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: AnimatedBuilder(
            animation: _time,
            builder: (context, _) => CustomPaint(
              painter: BeamScenePainter(_time.value * 600),
            ),
          ),
        ),
      );
}

/// Auswahl beim Balkenhüpfen.
class BeamSelectScreen extends StatelessWidget {
  const BeamSelectScreen({
    super.key,
    required this.progress,
    required this.sound,
    this.source,
  });

  final BeamProgress progress;
  final SoundService sound;

  /// Für Tests; sonst die Kamera.
  final BodySource Function()? source;

  @override
  Widget build(BuildContext context) => MotionSelectScreen<BeamTier>(
        title: 'Balkenhüpfen',
        background: beamBackground,
        demo: const _BeamDemo(),
        progress: progress,
        sound: sound,
        openRound: (round) => BeamGameScreen(
          round: round,
          progress: progress,
          sound: sound,
          source: source?.call() ?? CameraBodySource(),
        ),
      );
}
