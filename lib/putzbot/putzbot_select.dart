import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'bot_stage.dart';
import 'putzbot_levels.dart';
import 'putzbot_progress.dart';
import 'putzbot_screen.dart';

const _ink = Color(0xFF2E5D6B);

/// Kopfzeile der Auswahl-Bildschirme: Zurück, Titel, Ton.
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.unit,
    required this.sound,
  });

  final String title;
  final String subtitle;
  final double unit;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Zurück',
          iconSize: unit * 7,
          color: _ink,
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        SizedBox(width: unit * 1.5),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: unit * 6.5,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: unit * 3.2, color: _ink),
              ),
            ],
          ),
        ),
        AudioToggles(sound: sound, size: unit * 6),
      ],
    );
  }
}

Widget _stars(int stars, double size) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
            color: const Color(0xFFFFC107),
            size: size,
          ),
      ],
    );

/// Putzbot: Übersicht der Welten.
class PutzbotWorldScreen extends StatelessWidget {
  const PutzbotWorldScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final PutzbotProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: putzbotBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                final h = c.maxHeight;
                final unit = min(w, h) / 100;
                final pad = unit * 3;
                final cols = w > h ? 4 : 2;
                return Padding(
                  padding: EdgeInsets.all(pad),
                  child: Column(
                    children: [
                      _Header(
                        title: 'Putzbot',
                        subtitle: 'Programmiere den Roboter und räum den '
                            'Park auf!',
                        unit: unit,
                        sound: sound,
                      ),
                      SizedBox(height: unit * 2),
                      Expanded(
                        child: LayoutBuilder(builder: (context, area) {
                          // Karten so hoch, dass alle Reihen auf den
                          // Bildschirm passen (aber nicht zu flach).
                          final gap = unit * 2.5;
                          final rows = (putzbotWorlds.length / cols).ceil();
                          final cardW =
                              (area.maxWidth - gap * (cols - 1)) / cols;
                          final cardH = max(
                            (area.maxHeight - gap * (rows - 1)) / rows,
                            cardW / 1.7,
                          );
                          return GridView.count(
                            crossAxisCount: cols,
                            mainAxisSpacing: gap,
                            crossAxisSpacing: gap,
                            childAspectRatio: cardW / cardH,
                            padding: EdgeInsets.zero,
                            children: [
                              for (final world in putzbotWorlds)
                                _WorldCard(
                                  world: world,
                                  progress: progress,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => PutzbotLevelScreen(
                                        world: world,
                                        progress: progress,
                                        sound: sound,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        }),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _WorldCard extends StatelessWidget {
  const _WorldCard({
    required this.world,
    required this.progress,
    required this.onTap,
  });

  final PutzWorld world;
  final PutzbotProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final open = progress.isWorldUnlocked(world);
    final color = world.color;
    return LayoutBuilder(builder: (context, c) {
      // Bei flachen Karten (Hochformat) richtet sich die Größe nach der
      // Höhe, damit der Text hineinpasst.
      final u = min(c.maxWidth, c.maxHeight * 1.3) / 100;
      final radius = BorderRadius.circular(u * 8);
      final stars = progress.worldStars(world);
      return Opacity(
        opacity: open ? 1 : 0.55,
        child: Material(
          color: color,
          borderRadius: radius,
          elevation: open ? 3 : 0,
          child: InkWell(
            borderRadius: radius,
            onTap: open ? onTap : null,
            child: Padding(
              padding: EdgeInsets.all(u * 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: u * 18,
                        height: u * 18,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${world.number}',
                          style: TextStyle(
                            fontSize: u * 10,
                            fontWeight: FontWeight.w900,
                            color: color,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (!world.available)
                        _Badge(text: 'Bald', u: u)
                      else if (!open)
                        Icon(Icons.lock_rounded,
                            color: Colors.white, size: u * 12),
                    ],
                  ),
                  const Spacer(),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      world.title,
                      style: TextStyle(
                        fontSize: u * 11,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    world.concept,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: u * 6.5,
                      height: 1.2,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  if (world.available) ...[
                    SizedBox(height: u * 2),
                    Row(
                      children: [
                        Icon(Icons.star_rounded,
                            color: const Color(0xFFFFE082), size: u * 9),
                        SizedBox(width: u * 1),
                        Text(
                          '$stars / ${world.levels.length * 3}',
                          style: TextStyle(
                            fontSize: u * 7,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.u});

  final String text;
  final double u;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: u * 4, vertical: u * 1.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(u * 5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: u * 6,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Putzbot: die Level einer Welt.
class PutzbotLevelScreen extends StatelessWidget {
  const PutzbotLevelScreen({
    super.key,
    required this.world,
    required this.progress,
    required this.sound,
  });

  final PutzWorld world;
  final PutzbotProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: putzbotBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                final h = c.maxHeight;
                final unit = min(w, h) / 100;
                final pad = unit * 3;
                final count = world.levels.length;
                // Querformat: bis zu 5 nebeneinander, Hochformat: 2 oder
                // bei vielen Leveln 3.
                final cols = w > h ? min(count, 5) : (count > 6 ? 3 : 2);
                return Padding(
                  padding: EdgeInsets.all(pad),
                  child: Column(
                    children: [
                      _Header(
                        title: 'Welt ${world.number}: ${world.title}',
                        subtitle: world.concept,
                        unit: unit,
                        sound: sound,
                      ),
                      SizedBox(height: unit * 3),
                      Expanded(
                        child: LayoutBuilder(builder: (context, area) {
                          // Karten so groß, dass alle auf den Bildschirm
                          // passen, aber nicht breiter als hoch.
                          final gap = unit * 2.5;
                          final rows = (count / cols).ceil();
                          final cardW =
                              (area.maxWidth - gap * (cols - 1)) / cols;
                          final fitH =
                              (area.maxHeight - gap * (rows - 1)) / rows;
                          final cardH =
                              max(min(fitH, cardW * 1.25), cardW * 0.8);
                          return Center(
                            child: GridView.count(
                              shrinkWrap: true,
                              crossAxisCount: cols,
                              mainAxisSpacing: gap,
                              crossAxisSpacing: gap,
                              childAspectRatio: cardW / cardH,
                              children: [
                                for (final level in world.levels)
                                  _LevelCard(
                                    level: level,
                                    open: progress.isUnlocked(level),
                                    stars: progress.starsFor(level),
                                    color: world.color,
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => PutzbotGameScreen(
                                          level: level,
                                          progress: progress,
                                          sound: sound,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.open,
    required this.stars,
    required this.color,
    required this.onTap,
  });

  final PutzLevel level;
  final bool open;
  final int stars;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Bei flachen Karten richtet sich die Größe nach der Höhe.
      final u = min(c.maxWidth, c.maxHeight * 0.82) / 100;
      final radius = BorderRadius.circular(u * 9);
      return Opacity(
        opacity: open ? 1 : 0.5,
        child: Material(
          color: Colors.white,
          borderRadius: radius,
          elevation: open ? 3 : 0,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: open ? onTap : null,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  color: color,
                  padding: EdgeInsets.symmetric(vertical: u * 3),
                  alignment: Alignment.center,
                  child: Text(
                    '${level.world}.${level.number}',
                    style: TextStyle(
                      fontSize: u * 11,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Padding(
                        padding: EdgeInsets.all(u * 4),
                        child: BotStill(board: level.board),
                      ),
                      if (!open)
                        Center(
                          child: Icon(Icons.lock_rounded,
                              color: _ink, size: u * 22),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: u * 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      level.title,
                      style: TextStyle(
                        fontSize: u * 9,
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: u * 1),
                _stars(stars, u * 13),
                SizedBox(height: u * 4),
              ],
            ),
          ),
        ),
      );
    });
  }
}
