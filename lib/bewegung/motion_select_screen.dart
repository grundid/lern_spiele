import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'move_progress.dart';
import 'voice.dart';

/// Stufe und Runde eines Bewegungsspiels wählen; daneben macht eine Figur
/// die Bewegung vor.
class MotionSelectScreen<T extends MoveTier> extends StatelessWidget {
  const MotionSelectScreen({
    super.key,
    required this.title,
    required this.background,
    required this.demo,
    required this.progress,
    required this.sound,
    required this.openRound,
    this.roundsTitle,
    this.extra,
    this.note = 'Stell das Gerät hochkant und fest hin. Geh dann so weit '
        'zurück, dass du ganz im Bild bist.',
  });

  final String title;
  final Gradient background;
  final Widget demo;
  final MoveProgress<T> progress;
  final SoundService sound;
  final Widget Function(int round) openRound;

  /// Überschrift über den Runden.
  final String? roundsTitle;

  /// Steht unter den Runden.
  final Widget? extra;

  /// Wie das Gerät stehen soll.
  final String note;

  static const _dark = Color(0xFF2B1830);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: background),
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
                    title,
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
                Expanded(flex: wide ? 4 : 5, child: demo),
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
            for (final t in progress.tiers) ...[
              if (t != progress.tiers.first) const SizedBox(width: 12),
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
        if (roundsTitle case final title?) ...[
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            for (final round in progress.roundsFor(tier)) ...[
              if (round != progress.roundsFor(tier).first)
                const SizedBox(width: 16),
              Expanded(child: _roundCard(context, round)),
            ],
          ],
        ),
        const SizedBox(height: 20),
        if (extra case final extra?) ...[extra, const SizedBox(height: 16)],
        Text(
          note,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, color: Colors.white70),
        ),
        const SizedBox(height: 8),
        VoiceBar<T>(
          progress: progress,
          hint: 'Sag zum Beispiel „${progress.tiers.last.label}“ oder '
              '„Zehn“.',
          onWish: (wish) => _onWish(context, wish),
        ),
      ],
    );
  }

  void _open(BuildContext context, int round) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => openRound(round)),
      );

  bool _onWish(BuildContext context, MotionWish<T> wish) {
    final tier = wish.tier, round = wish.round;
    if (tier != null) progress.tier = tier;
    if (round != null && progress.roundsFor(progress.tier).contains(round)) {
      _open(context, round);
      return true;
    }
    return tier != null;
  }

  Widget _tierButton(T t, bool chosen) => Material(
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
                  color: chosen ? _dark : Colors.white,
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
        onTap: () => _open(context, round),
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
                    color: _dark,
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
