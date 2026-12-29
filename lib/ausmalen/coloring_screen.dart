import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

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

/// Geübt ist ein Buchstabe, sobald er beim Nachspuren geschafft wurde.
Set<String> practisedLetters(TraceProgress progress) => {
      for (final level in letterLevels)
        if (progress.starsFor(level.number) > 0) level.upper,
    };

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
                        childAspectRatio: 1.12,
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
                                  builder: (_) => ColoringSheetScreen(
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
                  child: FittedBox(
                    child: ExcludeSemantics(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: GrundLetter(
                          picture.word,
                          box: 34,
                          fontSize: 28,
                          color: const Color(0xFFE65100),
                        ),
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
}

/// Vorschau eines Blattes mit Drucken und Teilen.
class ColoringSheetScreen extends StatefulWidget {
  const ColoringSheetScreen({
    super.key,
    required this.data,
    required this.picture,
    required this.progress,
    required this.sound,
  });

  final ColoringData data;
  final ColoringPicture picture;
  final TraceProgress progress;
  final SoundService sound;

  @override
  State<ColoringSheetScreen> createState() => _ColoringSheetScreenState();
}

class _ColoringSheetScreenState extends State<ColoringSheetScreen> {
  final _random = Random();
  final _shareKey = GlobalKey();
  late final _practised = practisedLetters(widget.progress);
  late Map<String, String> _signs;
  bool _colored = true;
  bool _busy = false;

  ColoringPicture get picture => widget.picture;

  @override
  void initState() {
    super.initState();
    // Ein angefangenes Bild behält seine Buchstaben.
    final saved = widget.progress.coloringFor(picture.letter);
    if (saved != null &&
        saved.done.isNotEmpty &&
        saved.signs.keys.toSet().containsAll(picture.colors)) {
      _signs = saved.signs;
    } else {
      _mix();
    }
    final name = letterNames[picture.letter.toLowerCase()]!;
    widget.sound.say('$name wie ${picture.word}.', interrupt: true);
  }

  @override
  void dispose() {
    widget.sound.stopSpeaking();
    super.dispose();
  }

  void _mix() {
    final helpers = pickHelpers(
      picture.letter,
      _practised,
      signs: picture.colors.length,
      random: _random,
    );
    _signs = assignSigns(picture, helpers);
  }

  /// Die Buchstaben neben dem eigenen, die im Bild vorkommen.
  List<String> get _helpers => {
        for (final sign in _signs.values) sign[0].toUpperCase(),
      }.where((l) => l != picture.letter).toList();

  Future<void> _paint() async {
    widget.sound.stopSpeaking();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ColoringPaintScreen(
          data: widget.data,
          picture: picture,
          signs: _signs,
          progress: widget.progress,
          sound: widget.sound,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Gibt es genug geübte Buchstaben, um andere auszuwählen?
  bool get _canMix =>
      _practised.where((l) => l != picture.letter).length >
      _helpers.where(_practised.contains).length;

  Future<void> _export(Future<void> Function(String name) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action('Buchstabe ${picture.letter} ${picture.word}');
    } catch (e) {
      debugPrint('Ausmalblatt: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Das hat leider nicht geklappt.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List> _pdf() =>
      buildSheetPdf(widget.data, picture, _signs, coloredPencils: _colored);

  Future<void> _print() => _export((name) async {
        final bytes = await _pdf();
        await Printing.layoutPdf(
          name: name,
          format: PdfPageFormat.a4,
          dynamicLayout: false,
          onLayout: (_) => bytes,
        );
      });

  Future<void> _share() => _export((name) async {
        // Auf dem iPad zeigt das Teilen-Fenster auf den Knopf.
        final box = _shareKey.currentContext!.findRenderObject()! as RenderBox;
        final bounds = box.localToGlobal(Offset.zero) & box.size;
        await Printing.sharePdf(
          bytes: await _pdf(),
          filename: '$name.pdf',
          bounds: bounds,
        );
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: traceBackground),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            final unit = min(c.maxWidth, c.maxHeight) / 100;
            final wide = c.maxWidth > c.maxHeight;
            final sheet = Padding(
              padding: EdgeInsets.all(unit * 2),
              child: Center(
                child: AspectRatio(
                  aspectRatio: sheetSize.aspectRatio,
                  child: InteractiveViewer(
                    maxScale: 5,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: SheetPainter(widget.data, picture, _signs,
                            coloredPencils: _colored),
                        isComplex: true,
                      ),
                    ),
                  ),
                ),
              ),
            );
            final back = IconButton(
              tooltip: 'Zurück zu den Bildern',
              iconSize: unit * 6,
              color: Colors.white70,
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded),
            );
            return wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      back,
                      Expanded(child: sheet),
                      SizedBox(
                        width: min(340, c.maxWidth * .4),
                        height: c.maxHeight,
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: _controls(),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Align(alignment: Alignment.centerLeft, child: back),
                      Expanded(child: sheet),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: _controls(),
                        ),
                      ),
                    ],
                  );
          }),
        ),
      ),
    );
  }

  Widget _controls() {
    // Nur was wirklich im Bild steht; vom letzten Buchstaben passt manchmal
    // nur noch der große hinein.
    final own = signsOf(picture.letter);
    final others = _signs.values.where((s) => !own.contains(s)).join('  ');
    final saved = widget.progress.coloringFor(picture.letter);
    final started = saved != null && saved.done.isNotEmpty;
    final missing = _helpers.where((h) => !_practised.contains(h));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFFCA28),
            foregroundColor: const Color(0xFF4E342E),
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle:
                const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          onPressed: _paint,
          icon: const Icon(Icons.brush_rounded),
          label: Text(started ? 'Weitermalen' : 'Ausmalen'),
        ),
        const SizedBox(height: 12),
        Material(
          color: _paper,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                const Text(
                  'Außerdem im Bild',
                  style: TextStyle(fontWeight: FontWeight.w700, color: _brown),
                ),
                FittedBox(
                  child: GrundLetter(others,
                      box: 46, fontSize: 36, color: const Color(0xFF0277BD)),
                ),
                if (missing.isNotEmpty)
                  Text(
                    'Noch nicht nachgespurt: ${missing.join(', ')}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: _brown),
                  ),
                if (_canMix)
                  TextButton.icon(
                    onPressed: () => setState(_mix),
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('Andere Buchstaben'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          style: SegmentedButton.styleFrom(
            backgroundColor: _paper,
            selectedBackgroundColor: const Color(0xFFFFCA28),
          ),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('Bunte Stifte')),
            ButtonSegment(value: false, label: Text('Schwarz-weiß')),
          ],
          selected: {_colored},
          onSelectionChanged: (s) => setState(() => _colored = s.single),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF43A047),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                onPressed: _busy ? null : _print,
                icon: const Icon(Icons.print_rounded),
                label: const Text('Drucken'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton.tonal(
                key: _shareKey,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(fontSize: 18),
                ),
                onPressed: _busy ? null : _share,
                child: const Text('Teilen'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
