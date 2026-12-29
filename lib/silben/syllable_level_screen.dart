import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'memory_card.dart';
import 'syllable_levels.dart';
import 'syllable_progress.dart';
import 'syllable_screen.dart';

/// Bild für die Karte im Hauptmenü: ein gefundenes Paar.
class SyllableArt extends StatelessWidget {
  const SyllableArt({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: syllableBackground),
      child: LayoutBuilder(
        builder: (context, c) {
          final size = c.biggest.shortestSide * 0.4;
          Widget card(String text, bool open) => Padding(
                padding: EdgeInsets.all(size * 0.06),
                child: MemoryCard(
                    text: text, size: size, open: open, matched: open),
              );
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Row(children: [card('ma', true), card('', false)]),
                Row(children: [card('', false), card('ma', true)]),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Levelauswahl, nach den zehn Stufen sortiert.
class SyllableLevelScreen extends StatelessWidget {
  const SyllableLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final SyllableProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: syllableBackground),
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
    // Zwei Stufen nebeneinander, auf dem Handy hochkant nur eine.
    final cols = w < 600 ? 1 : 2;
    final block = (w - 2 * pad - gap * 4 * (cols - 1)) / cols;
    final double wanted = unit * (cols == 1 ? 19 : (w > h ? 10 : 15));
    final double card = min((block - gap * 3) / 4, max(60.0, wanted));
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
                    'Silbenmemory',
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
              child: Wrap(
                spacing: gap * 4,
                runSpacing: gap,
                children: [
                  for (final stage in syllableStages)
                    SizedBox(
                      width: block,
                      child: _stage(context, stage, unit, gap, card),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stage(BuildContext context, SyllableStage stage, double unit,
          double gap, double card) =>
      Column(
        children: [
          SizedBox(height: unit),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${stage.number}: ${stage.label}',
              style: TextStyle(
                fontSize: unit * 3.4,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFFE082),
              ),
            ),
          ),
          SizedBox(height: unit),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: gap,
            children: [
              for (final (i, l) in syllableLevels.indexed)
                if (l.stage == stage) _card(context, i + 1, card),
            ],
          ),
        ],
      );

  Widget _card(BuildContext context, int level, double side) {
    final open = progress.isUnlocked(level);
    final stars = progress.starsFor(level);
    final task = syllableLevels[level - 1].task;
    final radius = BorderRadius.circular(side * 0.16);
    return Opacity(
      opacity: open ? 1 : 0.45,
      child: Material(
        color: switch (task) {
          SyllableTask.memory => const Color(0xFFFFB74D),
          SyllableTask.build => const Color(0xFF4FC3F7),
          SyllableTask.read => const Color(0xFFAED581),
        },
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: open
              ? () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SyllableScreen.forLevel(
                        level,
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
                Icon(
                  taskIcon(task),
                  key: ValueKey('level$level'),
                  semanticLabel: task.label,
                  size: side * 0.46,
                  color: const Color(0xFF1E1440),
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
                      size: side * 0.24, color: const Color(0xFF1E1440)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
