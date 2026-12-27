import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'animals.dart';
import 'tierdoku_game_screen.dart';
import 'tierdoku_level_screen.dart';
import 'tierdoku_progress.dart';

/// Start von TierDoku: Zuerst wählt man sein Tier, dann das Level.
class AnimalSelectScreen extends StatelessWidget {
  const AnimalSelectScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final TierDokuProgress progress;
  final SoundService sound;

  void _choose(BuildContext context, Animal animal) {
    progress.animal = animal;
    sound.play(Sfx.aim);
    sound.say(animal.label, interrupt: true);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TierDokuLevelScreen(progress: progress, sound: sound),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: tierDokuBackground),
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
    final gap = unit * 3;
    final titleSize = unit * 9;
    final subtitleSize = unit * 3.5;
    final headerHeight = titleSize * 1.25 + subtitleSize * 1.4 + unit * 4;
    final areaW = w - 2 * pad;
    final areaH = h - 2 * pad - headerHeight;
    final count = Animal.values.length;
    final cols = areaW > areaH ? 4 : 2;
    final rows = (count / cols).ceil();
    final card = min(
      (areaW - gap * (cols - 1)) / cols,
      (areaH - gap * (rows - 1)) / rows,
    );

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            children: [
              Text(
                'TierDoku',
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Wähle dein Tier!',
                style: TextStyle(fontSize: subtitleSize, color: Colors.white70),
              ),
              SizedBox(height: unit * 4),
              Expanded(
                child: Center(
                  child: Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final animal in Animal.values)
                        _AnimalCard(
                          animal: animal,
                          size: card,
                          selected: animal == progress.animal,
                          onTap: () => _choose(context, animal),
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

class _AnimalCard extends StatelessWidget {
  const _AnimalCard({
    required this.animal,
    required this.size,
    required this.selected,
    required this.onTap,
  });

  final Animal animal;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = size / 100;
    final radius = BorderRadius.circular(u * 16);
    return Material(
      color: selected
          ? const Color(0xFFFFF3C4)
          : Colors.white.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected
            ? BorderSide(color: const Color(0xFFFFB300), width: u * 4)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(animal.emoji, style: TextStyle(fontSize: u * 46)),
              Text(
                animal.label,
                style: TextStyle(
                  fontSize: u * 13,
                  fontWeight: FontWeight.w800,
                  color: selected ? const Color(0xFF3E2723) : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
