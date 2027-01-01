import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../buchstaben/letter_levels.dart';
import '../nachspuren/trace_progress.dart';
import '../nachspuren/trace_screen.dart' show traceBackground;
import 'coloring_data.dart';
import 'coloring_sheet.dart';

const _paper = Color(0xFFFFF8E7);
const _brown = Color(0xFF6D4C41);
const _dark = Color(0xFF3E2723);

/// Geübt ist ein Buchstabe, sobald er beim Nachspuren geschafft wurde.
Set<String> practisedLetters(TraceProgress progress) => {
      for (final level in letterLevels)
        if (progress.starsFor(level.number) > 0) level.upper,
    };

/// Verteilt Buchstaben auf die Farben, am liebsten schon geübte.
Map<String, String> mixSigns(
        ColoringPicture picture, Set<String> practised, Random random) =>
    assignSigns(
      picture,
      pickHelpers(picture.letter, practised,
          signs: picture.colors.length, random: random),
    );

/// Vorschau des A4-Blattes zu einem Bild, mit Drucken und Teilen.
class ColoringPrintScreen extends StatefulWidget {
  const ColoringPrintScreen({
    super.key,
    required this.data,
    required this.picture,
    required this.signs,
    required this.onSigns,
    required this.progress,
  });

  final ColoringData data;
  final ColoringPicture picture;

  /// Zeichen je Farbe; [onSigns] meldet andere Buchstaben zurück.
  final Map<String, String> signs;
  final ValueChanged<Map<String, String>> onSigns;
  final TraceProgress progress;

  @override
  State<ColoringPrintScreen> createState() => _ColoringPrintScreenState();
}

class _ColoringPrintScreenState extends State<ColoringPrintScreen> {
  final _random = Random();
  final _shareKey = GlobalKey();
  late final _practised = practisedLetters(widget.progress);
  late Map<String, String> _signs = widget.signs;
  bool _colored = true;
  bool _busy = false;

  ColoringPicture get picture => widget.picture;

  void _mix() {
    _signs = mixSigns(picture, _practised, _random);
    widget.onSigns(_signs);
  }

  /// Die Buchstaben neben dem eigenen, die im Bild vorkommen.
  List<String> get _helpers => {
        for (final sign in _signs.values) sign[0].toUpperCase(),
      }.where((l) => l != picture.letter).toList();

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
              tooltip: 'Zurück zum Ausmalen',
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
    final missing = _helpers.where((h) => !_practised.contains(h));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF0277BD),
                      textStyle: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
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
            // Das Farbschema der App ist dunkel, seine Schrift also hell.
            foregroundColor: _dark,
            selectedForegroundColor: _dark,
            side: const BorderSide(color: _brown),
            padding: const EdgeInsets.symmetric(vertical: 12),
            textStyle:
                const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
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
