import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../logic/game_session.dart';
import '../logic/levels.dart';
import '../logic/progress_store.dart';
import 'game_screen.dart';

/// Startbildschirm mit Levelauswahl und Fehler-Training.
class LevelSelectScreen extends StatelessWidget {
  const LevelSelectScreen({
    super.key,
    required this.store,
    required this.sound,
  });

  final ProgressStore store;
  final SoundService sound;

  void _play(BuildContext context, GameSession Function() builder) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(sessionBuilder: builder, sound: sound),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A0E2A), Color(0xFF4A2F6E)],
          ),
        ),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => LayoutBuilder(
              builder: (context, constraints) =>
                  _buildLayout(context, constraints),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BuildContext context, BoxConstraints constraints) {
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    // Grundmaß, an dem sich Abstände und Schriften orientieren.
    final unit = (w < h ? w : h) / 100;
    final pad = unit * 3;
    final gap = unit * 2.5;
    final titleSize = unit * 7.5;
    final subtitleSize = unit * 3;
    final buttonHeight = unit * 9;

    // Platz für das Kartenraster: alles außer Kopfzeile und Button.
    final headerHeight = titleSize * 1.25 + subtitleSize * 1.4 + unit;
    final gridW = w - 2 * pad;
    final gridH = h - 2 * pad - headerHeight - buttonHeight - 2 * gap * 1.5;

    // Spaltenzahl wählen, bei der die Karten am größten werden.
    var bestCols = 5;
    var bestSize = 0.0;
    for (var cols = 2; cols <= levels.length; cols++) {
      final rows = (levels.length / cols).ceil();
      final cw = (gridW - gap * (cols - 1)) / cols;
      final ch = (gridH - gap * (rows - 1)) / rows;
      final size = cw < ch ? cw : ch;
      if (size > bestSize) {
        bestSize = size;
        bestCols = cols;
      }
    }
    final rows = (levels.length / bestCols).ceil();
    final cardW = (gridW - gap * (bestCols - 1)) / bestCols;
    final cardH = (gridH - gap * (rows - 1)) / rows;
    // Karten höchstens 30 % breiter als hoch und umgekehrt.
    final cardWidth = cardW > cardH * 1.3 ? cardH * 1.3 : cardW;
    final cardHeight = cardH > cardWidth * 1.3 ? cardWidth * 1.3 : cardH;

    final layout = Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          Text(
            '1×1 Sternenflug',
            style: TextStyle(
              fontSize: titleSize,
              height: 1.2,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          Text(
            'Fliege durch den Ring mit der richtigen Lösung!',
            style: TextStyle(fontSize: subtitleSize, color: Colors.white70),
          ),
          Expanded(
            child: Center(
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                alignment: WrapAlignment.center,
                children: [
                  for (final level in levels)
                    _LevelCard(
                      level: level,
                      width: cardWidth,
                      height: cardHeight,
                      unlocked: store.isUnlocked(level.number),
                      stars: store.starsFor(level.number),
                      onTap: () => _play(
                        context,
                        () => LevelSession(level, store),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: buttonHeight,
            child: FilledButton.icon(
              onPressed: store.mistakeCount == 0
                  ? null
                  : () => _play(context, () => TrainingSession(store)),
              icon: Icon(Icons.fitness_center, size: buttonHeight * 0.42),
              label: Text(
                store.mistakeCount == 0
                    ? 'Fehler-Training (keine Fehler 🎉)'
                    : 'Fehler-Training (${store.mistakeCount} Aufgaben)',
                style: TextStyle(
                    fontSize: buttonHeight * 0.34, fontWeight: FontWeight.bold),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.deepOrange,
                padding: EdgeInsets.symmetric(horizontal: buttonHeight * 0.45),
              ),
            ),
          ),
        ],
      ),
    );

    return Stack(
      children: [
        layout,
        Positioned(
          top: pad * 0.4,
          right: pad * 0.4,
          child: ListenableBuilder(
            listenable: sound,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip:
                      sound.musicOn ? 'Musik ausschalten' : 'Musik einschalten',
                  iconSize: unit * 6,
                  color: Colors.white70,
                  onPressed: sound.toggleMusic,
                  icon: Icon(
                    sound.musicOn
                        ? Icons.music_note_rounded
                        : Icons.music_off_rounded,
                  ),
                ),
                IconButton(
                  tooltip: sound.muted ? 'Ton einschalten' : 'Ton ausschalten',
                  iconSize: unit * 6,
                  color: Colors.white70,
                  onPressed: sound.toggleMuted,
                  icon: Icon(
                    sound.muted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.width,
    required this.height,
    required this.unlocked,
    required this.stars,
    required this.onTap,
  });

  final LevelDef level;
  final double width;
  final double height;
  final bool unlocked;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = (width < height ? width : height) / 150;
    return Opacity(
      opacity: unlocked ? 1 : 0.45,
      child: Material(
        color: unlocked ? const Color(0xFF29B6F6) : Colors.blueGrey,
        borderRadius: BorderRadius.circular(24 * u),
        child: InkWell(
          borderRadius: BorderRadius.circular(24 * u),
          onTap: unlocked ? onTap : null,
          child: SizedBox(
            width: width,
            height: height,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${level.row}',
                  style: TextStyle(
                    fontSize: 52 * u,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  level.title,
                  style: TextStyle(fontSize: 18 * u, color: Colors.white),
                ),
                SizedBox(height: 6 * u),
                if (unlocked)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Icon(
                          i < stars ? Icons.star : Icons.star_border,
                          color: Colors.amber,
                          size: 24 * u,
                        ),
                    ],
                  )
                else
                  Icon(Icons.lock, color: Colors.white, size: 24 * u),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
