import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../buchstaben/letter_levels.dart';
import '../nachspuren/trace_progress.dart';
import '../nachspuren/trace_screen.dart' show traceBackground;
import '../widgets/audio_toggles.dart';
import 'coloring_data.dart';
import 'coloring_paint_screen.dart';
import 'coloring_sheet.dart';

const _paper = Color(0xFFFFF8E7);
const _brown = Color(0xFF6D4C41);

/// Karte „Ausmalblätter“ in der Übersicht des Nachspurens.
class ColoringCard extends StatelessWidget {
  const ColoringCard({
    super.key,
    required this.size,
    required this.progress,
    required this.sound,
  });

  final Size size;
  final TraceProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    final u = size.height / 100;
    final radius = BorderRadius.circular(u * 14);
    return Material(
      color: _paper,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ColoringSelectScreen(progress: progress, sound: sound),
          ),
        ),
        child: SizedBox.fromSize(
          size: size,
          child: Padding(
            padding: EdgeInsets.all(u * 8),
            child: Column(
              children: [
                Text(
                  'Ausmalblätter',
                  style: TextStyle(
                    fontSize: u * 13,
                    fontWeight: FontWeight.w900,
                    color: _brown,
                  ),
                ),
                Expanded(
                  child: FittedBox(
                    child: Row(
                      children: [
                        for (final color in const [
                          Color(0xFFEF5350),
                          Color(0xFFFF9A3C),
                          Color(0xFF5DBB63),
                          Color(0xFF3F8FD8),
                        ])
                          Icon(Icons.edit_rounded, color: color),
                        const SizedBox(width: 8),
                        const Icon(Icons.brush_rounded, color: _brown),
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

/// Auswahl des Ausmalblattes: ein Bild je Buchstabe.
class ColoringSelectScreen extends StatelessWidget {
  const ColoringSelectScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final TraceProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: traceBackground),
        child: SafeArea(
          child: FutureBuilder(
            initialData: ColoringData.loaded,
            future: ColoringData.load(),
            builder: (context, snapshot) => ListenableBuilder(
              listenable: progress,
              builder: (context, _) => LayoutBuilder(
                builder: (context, c) => _build(context, c, snapshot.data),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(BuildContext context, BoxConstraints c, ColoringData? data) {
    final unit = min(c.maxWidth, c.maxHeight) / 100;
    final pad = unit * 3;
    final gap = unit * 2;
    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(pad, pad, pad, 0),
          child: Column(
            children: [
              Text(
                'Ausmalblätter',
                style: TextStyle(
                  fontSize: unit * 6.5,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Such dir ein Bild aus!',
                style: TextStyle(fontSize: unit * 3, color: Colors.white70),
              ),
              SizedBox(height: unit * 2),
              Expanded(
                child: data == null
                    ? const Center(child: CircularProgressIndicator())
                    : GridView.extent(
                        maxCrossAxisExtent: max(150, unit * 26),
                        childAspectRatio: .92,
                        mainAxisSpacing: gap,
                        crossAxisSpacing: gap,
                        padding: EdgeInsets.only(bottom: pad),
                        children: [
                          for (final picture in data.pictures.values)
                            _PictureCard(
                              data: data,
                              picture: picture,
                              coloring: progress.coloringFor(picture.letter),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ColoringPaintScreen(
                                    data: data,
                                    picture: picture,
                                    progress: progress,
                                    sound: sound,
                                  ),
                                ),
                              ),
                            ),
                        ],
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
  }
}

class _PictureCard extends StatelessWidget {
  const _PictureCard({
    required this.data,
    required this.picture,
    required this.coloring,
    required this.onTap,
  });

  final ColoringData data;
  final ColoringPicture picture;
  final SavedColoring? coloring;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Stern = fertig ausgemalt, Pinsel = angefangen.
    final badge = switch (coloring) {
      SavedColoring(finished: true) =>
        const Icon(Icons.star_rounded, color: Colors.amber, size: 28),
      SavedColoring(:final done) when done.isNotEmpty =>
        const Icon(Icons.brush_rounded, color: _brown, size: 20),
      _ => null,
    };
    return Semantics(
      button: true,
      label: picture.word,
      child: Material(
        color: _paper,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, c) => Column(
              children: [
                AspectRatio(
                  aspectRatio: data.width / data.height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: PicturePainter(data, picture),
                          isComplex: true,
                        ),
                      ),
                      if (badge != null)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: _paper,
                            child: badge,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ExcludeSemantics(
                    child: Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: c.maxWidth * .05),
                      child: Row(
                        children: [
                          _letters(c.maxWidth),
                          SizedBox(width: c.maxWidth * .04),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: GrundLetter(
                                picture.word,
                                box: c.maxWidth * .15,
                                fontSize: c.maxWidth * .115,
                                color: _brown,
                              ),
                            ),
                          ),
                        ],
                      ),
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

  /// Der Buchstabe groß und klein, in den Farben des Nachspurens.
  Widget _letters(double width) => GrundLetter(
        '',
        box: width * .3,
        fontSize: width * .2,
        span: TextSpan(children: [
          TextSpan(
            text: picture.letter,
            style: const TextStyle(color: Color(0xFFE65100)),
          ),
          TextSpan(
            text: picture.letter.toLowerCase(),
            style: const TextStyle(color: Color(0xFF0277BD)),
          ),
        ]),
      );
}
