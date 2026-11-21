import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'slide_game_screen.dart';
import 'slide_levels.dart';
import 'slide_progress.dart';

/// Gemeinsamer Rahmen der Menüs: Hintergrund, Titel, Zurück, Ton.
class _MenuFrame extends StatelessWidget {
  const _MenuFrame({
    required this.title,
    required this.subtitle,
    required this.sound,
    required this.listenable,
    required this.builder,
  });

  final String title;
  final String subtitle;
  final SoundService sound;
  final Listenable listenable;
  final Widget Function(BuildContext, Size area, double unit) builder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: slideBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: listenable,
            builder: (context, _) => LayoutBuilder(builder: (context, c) {
              final unit = min(c.maxWidth, c.maxHeight) / 100;
              final pad = unit * 3;
              final titleSize = unit * 7.5;
              final subtitleSize = unit * 3;
              final header = titleSize * 1.25 + subtitleSize * 1.4 + unit * 3;
              return Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.all(pad),
                    child: Column(
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: titleSize,
                            height: 1.2,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: TextStyle(
                              fontSize: subtitleSize, color: Colors.white70),
                        ),
                        SizedBox(height: unit * 3),
                        Expanded(
                          child: Center(
                            child: builder(
                              context,
                              Size(c.maxWidth - 2 * pad,
                                  c.maxHeight - 2 * pad - header),
                              unit,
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
                      tooltip: 'Zurück',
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
            }),
          ),
        ),
      ),
    );
  }
}

/// Größte Kartengröße für [count] Karten im Bereich [area].
(int cols, double w, double h) _grid(Size area, int count, double gap,
    {double aspect = 1}) {
  var best = (1, 0.0, 0.0);
  for (var cols = 1; cols <= count; cols++) {
    final rows = (count / cols).ceil();
    var w = (area.width - gap * (cols - 1)) / cols;
    var h = (area.height - gap * (rows - 1)) / rows;
    w = min(w, h * aspect);
    h = w / aspect;
    if (w > best.$2) best = (cols, w, h);
  }
  return best;
}

/// Einstieg: Zahlen (Lernen) oder Bilder (Unterhaltung).
class SlideModeScreen extends StatelessWidget {
  const SlideModeScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final SlideProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return _MenuFrame(
      title: 'Schiebepuzzle',
      subtitle: 'Schiebe die Teile, bis alles an seinem Platz ist!',
      sound: sound,
      listenable: progress,
      builder: (context, area, unit) {
        final (_, w, h) = _grid(area, 2, unit * 4, aspect: 0.9);
        Widget card(String title, String text, Widget art, List<Color> colors,
                Widget Function() open) =>
            _BigCard(
              width: w,
              height: h,
              title: title,
              text: text,
              art: art,
              colors: colors,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => open()),
              ),
            );
        return Wrap(
          spacing: unit * 4,
          runSpacing: unit * 4,
          children: [
            card(
              'Zahlen',
              'Lernen: von 3×3 bis zum Hunderterbrett',
              const SlideNumberArt(),
              const [Color(0xFF29B6F6), Color(0xFF1A3D7C)],
              () => SlideNumberLevelsScreen(progress: progress, sound: sound),
            ),
            card(
              'Bilder',
              'Fotos aus Deutschland zusammenschieben',
              const _PictureArt(),
              const [Color(0xFFFFA726), Color(0xFF6D2E5B)],
              () => SlidePictureLevelsScreen(progress: progress, sound: sound),
            ),
          ],
        );
      },
    );
  }
}

class _BigCard extends StatelessWidget {
  const _BigCard({
    required this.width,
    required this.height,
    required this.title,
    required this.text,
    required this.art,
    required this.colors,
    required this.onTap,
  });

  final double width;
  final double height;
  final String title;
  final String text;
  final Widget art;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = min(width, height) / 100;
    final radius = BorderRadius.circular(u * 7);
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        elevation: 8,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(u * 6),
              child: Column(
                children: [
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(u * 6),
                        child: art,
                      ),
                    ),
                  ),
                  SizedBox(height: u * 4),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: u * 11,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: u * 5, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kleines 3×3-Zahlenfeld mit Lücke.
class SlideNumberArt extends StatelessWidget {
  const SlideNumberArt({super.key});

  static const _tiles = [1, 2, 3, 4, 5, 6, 7, 8, 0];

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black26,
      child: LayoutBuilder(builder: (context, c) {
        final cell = c.maxWidth / 3;
        return Stack(
          children: [
            for (var i = 0; i < 9; i++)
              if (_tiles[i] != 0)
                Positioned(
                  left: (i % 3) * cell + cell * 0.05,
                  top: (i ~/ 3) * cell + cell * 0.05,
                  width: cell * 0.9,
                  height: cell * 0.9,
                  child: Container(
                    decoration: BoxDecoration(
                      color: rowColors[i ~/ 3],
                      borderRadius: BorderRadius.circular(cell * 0.16),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${_tiles[i]}',
                      style: TextStyle(
                        fontSize: cell * 0.5,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF1B2631),
                      ),
                    ),
                  ),
                ),
          ],
        );
      }),
    );
  }
}

/// Erstes Bild-Level als Vorschau (falls vorhanden).
class _PictureArt extends StatelessWidget {
  const _PictureArt();

  @override
  Widget build(BuildContext context) {
    if (pictureLevels.isEmpty) {
      return const ColoredBox(
        color: Colors.black26,
        child: Icon(Icons.landscape_rounded, color: Colors.white54, size: 64),
      );
    }
    return Image.asset(pictureLevels.first.asset, fit: BoxFit.cover);
  }
}

/// Zahlen-Modus: alle Größen sind sofort spielbar.
class SlideNumberLevelsScreen extends StatelessWidget {
  const SlideNumberLevelsScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final SlideProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return _MenuFrame(
      title: 'Zahlen-Puzzle',
      subtitle: 'Wähle eine Größe – alle sind frei!',
      sound: sound,
      listenable: progress,
      builder: (context, area, unit) {
        final gap = unit * 2.5;
        final (_, w, h) = _grid(area, numberSizes.length, gap, aspect: 1.15);
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: WrapAlignment.center,
          children: [
            for (final size in numberSizes)
              _LevelCard(
                width: w,
                height: h,
                color: rowColors[(size - 3) % rowColors.length],
                big: size == 10 ? '100' : '$size×$size',
                line: size == 10
                    ? 'Hunderterbrett'
                    : 'Zahlen 1–${size * size - 1}',
                footer: switch (progress.recordFor(size)) {
                  null => null,
                  final r => 'Rekord: ${r.moves} Züge',
                },
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SlideGameScreen.numbers(
                      size: size,
                      progress: progress,
                      sound: sound,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Bilder-Modus: ein Bild schaltet das nächste frei.
class SlidePictureLevelsScreen extends StatelessWidget {
  const SlidePictureLevelsScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final SlideProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return _MenuFrame(
      title: 'Bilder-Puzzle',
      subtitle: 'Landschaften und Städte aus Deutschland',
      sound: sound,
      listenable: progress,
      builder: (context, area, unit) {
        final levels = numberedPictureLevels;
        if (levels.isEmpty) {
          return Text(
            'Noch keine Bilder vorhanden.',
            style: TextStyle(fontSize: unit * 4, color: Colors.white70),
          );
        }
        final gap = unit * 2.5;
        final (_, w, h) = _grid(
          Size(area.width, area.height - unit * 11),
          levels.length,
          gap,
          aspect: 1.0,
        );
        final grid = Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: WrapAlignment.center,
          children: [
            for (final (number, level) in levels)
              _PictureCard(
                number: number,
                level: level,
                width: w,
                height: h,
                unlocked: progress.isPictureUnlocked(number),
                stars: progress.pictureStars(number),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SlideGameScreen.picture(
                      picture: level,
                      pictureNumber: number,
                      progress: progress,
                      sound: sound,
                    ),
                  ),
                ),
              ),
          ],
        );
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: area.width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                grid,
                SizedBox(height: unit * 2),
                TextButton.icon(
                  onPressed: () => _showCredits(context),
                  icon: const Icon(Icons.info_outline_rounded),
                  label: Text(
                    'Bildnachweise',
                    style: TextStyle(fontSize: unit * 3),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showCredits(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bildnachweise'),
        content: SizedBox(
          width: 560,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final (number, level) in numberedPictureLevels)
                ListTile(
                  dense: true,
                  title: Text('$number. ${level.title}'),
                  subtitle: Text(
                    level.source.isEmpty
                        ? level.credit
                        : '${level.credit}\n${level.source}',
                  ),
                ),
              const ListTile(
                dense: true,
                subtitle: Text(
                  'Lizenzen: creativecommons.org/licenses/by/2.0, /2.5, '
                  '/3.0 und /4.0 (jeweils deutsche Fassung verfügbar).',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Schließen'),
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.width,
    required this.height,
    required this.color,
    required this.big,
    required this.line,
    required this.onTap,
    this.footer,
  });

  final double width;
  final double height;
  final Color color;
  final String big;
  final String line;
  final String? footer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = min(width, height) / 100;
    final radius = BorderRadius.circular(u * 14);
    return Material(
      color: color,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                big,
                style: TextStyle(
                  fontSize: u * 26,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF1B2631),
                ),
              ),
              Text(
                line,
                style: TextStyle(
                  fontSize: u * 10,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1B2631),
                ),
              ),
              if (footer != null)
                Padding(
                  padding: EdgeInsets.only(top: u * 3),
                  child: Text(
                    footer!,
                    style: TextStyle(
                      fontSize: u * 8,
                      color: const Color(0xFF1B2631).withValues(alpha: 0.8),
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

class _PictureCard extends StatelessWidget {
  const _PictureCard({
    required this.number,
    required this.level,
    required this.width,
    required this.height,
    required this.unlocked,
    required this.stars,
    required this.onTap,
  });

  final int number;
  final PictureLevel level;
  final double width;
  final double height;
  final bool unlocked;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = min(width, height) / 100;
    final radius = BorderRadius.circular(u * 10);
    return Opacity(
      opacity: unlocked ? 1 : 0.5,
      child: Material(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: unlocked ? onTap : null,
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  level.asset,
                  fit: BoxFit.cover,
                  cacheWidth: 400,
                  color: unlocked ? null : Colors.grey,
                  colorBlendMode: unlocked ? null : BlendMode.saturation,
                ),
                // Unten: Titel, Größe, Sterne auf dunklem Verlauf
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(u * 5, u * 10, u * 5, u * 4),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black87],
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          level.title,
                          maxLines: 2,
                          style: TextStyle(
                            fontSize: u * 9,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              '$number · ${level.size}×${level.size}',
                              style: TextStyle(
                                  fontSize: u * 7, color: Colors.white70),
                            ),
                            const Spacer(),
                            if (unlocked)
                              for (var i = 0; i < 3; i++)
                                Icon(
                                  i < stars ? Icons.star : Icons.star_border,
                                  color: Colors.amber,
                                  size: u * 10,
                                )
                            else
                              Icon(Icons.lock,
                                  color: Colors.white, size: u * 10),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
