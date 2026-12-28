import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../bewegung/body_source.dart';
import '../widgets/audio_toggles.dart';
import 'jack_art.dart';
import 'jack_counter.dart';
import 'jack_game_screen.dart';
import 'jack_progress.dart';

/// Stufe und Runde wählen; daneben macht die Figur die Bewegung vor.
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: jackBackground),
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
    final wide = w > h;
    return Padding(
      padding: EdgeInsets.all(unit * 3),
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
                    'Hampelmann',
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
            child: Flex(
              direction: wide ? Axis.horizontal : Axis.vertical,
              children: [
                Expanded(flex: wide ? 4 : 5, child: const JackDemo()),
                SizedBox.square(dimension: unit * 2),
                Expanded(
                  flex: 6,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(width: 560, child: _choices(context)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _choices(BuildContext context) {
    final tier = progress.tier;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final t in JackTier.values) ...[
              if (t.index > 0) const SizedBox(width: 12),
              Expanded(child: _tierButton(t, t == tier)),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Text(
          tier.rule,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, color: Colors.white),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            for (final round in jackRounds) ...[
              if (round != jackRounds.first) const SizedBox(width: 16),
              Expanded(child: _roundCard(context, round)),
            ],
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Stell das Gerät hochkant und fest hin. Geh dann so weit zurück, '
          'dass du ganz im Bild bist.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 19, color: Colors.white70),
        ),
      ],
    );
  }

  Widget _tierButton(JackTier t, bool chosen) => Material(
        color: chosen ? Colors.amber : Colors.white12,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => progress.tier = t,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                t.label,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  color: chosen ? const Color(0xFF4A1942) : Colors.white,
                ),
              ),
            ),
          ),
        ),
      );

  Widget _roundCard(BuildContext context, int round) {
    final stars = progress.starsFor(progress.tier, round);
    return Material(
      color: const Color(0xFFFF8A65),
      borderRadius: BorderRadius.circular(24),
      elevation: 6,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => JackGameScreen(
              round: round,
              progress: progress,
              sound: sound,
              source: source?.call() ?? CameraBodySource(),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  '$round',
                  style: const TextStyle(
                    fontSize: 64,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF4A1942),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Icon(
                        i < stars
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 36,
                        color: Colors.white,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
