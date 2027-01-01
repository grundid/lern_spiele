import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../logic/level_progress.dart';
import '../widgets/audio_toggles.dart';
import 'memory_card.dart';

const _ink = Color(0xFF263238);

/// Levelauswahl mit wenigen großen Karten: Jede zeigt ein Bild zum Level.
class CardLevelScreen extends StatelessWidget {
  const CardLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.title,
    required this.pictures,
    required this.open,
    this.extra,
  });

  final LevelProgress progress;
  final SoundService sound;
  final String title;

  /// Ein Emoji je Level.
  final List<String> pictures;

  /// Der Bildschirm für ein Level (zählt ab 1).
  final Widget Function(int level) open;

  /// Zusätzliche Karte ohne Sterne, immer offen.
  final ({String label, IconData icon, Widget Function() open})? extra;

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
                          count: pictures.length + (extra == null ? 0 : 1),
                          area: c.biggest,
                          builder: (i, size) => i < pictures.length
                              ? _card(context, i + 1, size)
                              : _extraCard(context, size),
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
      );

  Widget _card(BuildContext context, int level, double side) {
    final unlocked = progress.isUnlocked(level);
    final stars = progress.starsFor(level);
    final radius = BorderRadius.circular(side * 0.16);
    return Semantics(
      button: true,
      label: 'Level $level${unlocked ? '' : ', noch gesperrt'}',
      excludeSemantics: true,
      child: Opacity(
        opacity: unlocked ? 1 : 0.45,
        child: Material(
          color: const Color(0xFFFFF8E7),
          borderRadius: radius,
          child: InkWell(
            key: ValueKey('level$level'),
            borderRadius: radius,
            onTap: unlocked ? () => _push(context, open(level)) : null,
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
                        color: _ink,
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, -0.1),
                    child: Text(
                      pictures[level - 1],
                      style: TextStyle(fontSize: side * 0.4, height: 1.2),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, 0.88),
                    child: unlocked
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
                            size: side * 0.2, color: _ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget screen) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen));

  Widget _extraCard(BuildContext context, double side) {
    final radius = BorderRadius.circular(side * 0.16);
    return Material(
      color: const Color(0xFFFFE082),
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => _push(context, extra!.open()),
        child: SizedBox.square(
          dimension: side,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(extra!.icon, size: side * 0.42, color: _ink),
              SizedBox(height: side * 0.05),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: side * 0.08),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    extra!.label,
                    style: TextStyle(
                      fontSize: side * 0.15,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
