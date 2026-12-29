import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../bewegung/body_source.dart';
import '../bewegung/motion_select_screen.dart';
import '../duell/duel_link.dart';
import '../duell/duel_screens.dart';
import 'puck_game.dart';
import 'puck_game_screen.dart';
import 'puck_painter.dart';
import 'puck_progress.dart';

/// Bild für die Karte im Hauptmenü.
class PuckArt extends StatelessWidget {
  const PuckArt({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE1F5FE), Color(0xFF64B5F6)],
          ),
        ),
        child: CustomPaint(size: Size.infinite, painter: PuckDemoPainter(1.3)),
      );
}

/// Die Figur macht den Sprung auf den Puck vor.
class _PuckDemo extends StatefulWidget {
  const _PuckDemo();

  @override
  State<_PuckDemo> createState() => _PuckDemoState();
}

class _PuckDemoState extends State<_PuckDemo>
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
            builder: (context, _) =>
                CustomPaint(painter: PuckDemoPainter(_time.value * 600)),
          ),
        ),
      );
}

/// Auswahl beim Puck-Duell: Ein Kind eröffnet, das andere spielt mit.
class PuckSelectScreen extends StatelessWidget {
  const PuckSelectScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.me,
  });

  final PuckProgress progress;
  final SoundService sound;
  final DuelPlayer me;

  static const _title = 'Puck-Duell';
  static const _game = 'puck';

  Widget _open(DuelLink link) => PuckGameScreen(
        link: link,
        me: me,
        progress: progress,
        sound: sound,
        source: CameraBodySource(),
      );

  @override
  Widget build(BuildContext context) => MotionSelectScreen<PuckTier>(
        title: _title,
        background: puckBackground,
        demo: const _PuckDemo(),
        progress: progress,
        sound: sound,
        roundsTitle: 'Neues Spiel: Bis zu wie vielen Punkten?',
        note: 'Ihr braucht zwei Geräte im selben WLAN. Jedes Kind stellt '
            'seines fest hin, am besten quer. Streck beim Springen einen Arm '
            'aus, dann fliegt der Puck in diese Richtung.',
        extra: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF69F0AE),
              foregroundColor: const Color(0xFF14233A),
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 34),
            label: const Text('Mitspielen'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DuelJoinScreen(
                  title: _title,
                  game: _game,
                  me: me,
                  background: puckBackground,
                  openGame: _open,
                ),
              ),
            ),
          ),
        ),
        openRound: (goal) => DuelHostScreen(
          title: _title,
          game: _game,
          me: me,
          setup: {'punkte': goal},
          background: puckBackground,
          openGame: _open,
        ),
      );
}
