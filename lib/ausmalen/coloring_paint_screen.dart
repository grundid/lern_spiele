import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sound_service.dart';
import '../buchstaben/letter_levels.dart';
import '../nachspuren/trace_progress.dart';
import '../nachspuren/trace_screen.dart' show traceBackground;
import '../widgets/audio_toggles.dart';
import 'coloring_data.dart';
import 'coloring_fields.dart';
import 'coloring_print_screen.dart';
import 'coloring_sheet.dart';

const _paper = Color(0xFFFFF8E7);
const _dark = Color(0xFF263238);
const _fillTime = Duration(milliseconds: 450);

/// Malen nach Buchstaben: Stift wählen und alle Felder mit seinem Buchstaben
/// antippen. Der Stand wird nach jedem Feld gespeichert.
class ColoringPaintScreen extends StatefulWidget {
  const ColoringPaintScreen({
    super.key,
    required this.data,
    required this.picture,
    this.signs,
    required this.progress,
    required this.sound,
  });

  final ColoringData data;
  final ColoringPicture picture;

  /// Zeichen je Farbe; sonst die des angefangenen Bildes oder neu gemischt.
  final Map<String, String>? signs;
  final TraceProgress progress;
  final SoundService sound;

  @override
  State<ColoringPaintScreen> createState() => _ColoringPaintScreenState();
}

class _ColoringPaintScreenState extends State<ColoringPaintScreen>
    with SingleTickerProviderStateMixin {
  static const _start = 'Nimm einen Stift und tippe auf seine Buchstaben!';

  final _view = TransformationController();
  final _repaint = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_tick);

  late Map<String, String> _signs;
  ColoringFields? _fields;
  late ui.Picture _base;

  /// Ausgemalte Felder.
  final Set<int> _done = {};

  /// Felder, in denen sich die Farbe gerade ausbreitet: Ort und Beginn.
  final Map<int, (Offset, DateTime)> _spreading = {};
  String? _pen;
  String _message = _start;
  int _wrongInRow = 0;

  /// Dieser Stift wackelt, wenn das Kind ihn nicht findet.
  String? _suggested;
  Timer? _suggestTimer;

  ColoringPicture get picture => widget.picture;
  bool get _finished =>
      _fields != null && _done.length == _fields!.fields.length;

  @override
  void initState() {
    super.initState();
    _signs = widget.signs ?? _chooseSigns();
    final recorder = ui.PictureRecorder();
    drawPicture(CanvasSurface(Canvas(recorder)), widget.data, picture,
        fillOf: (i) => picture.parts[i].fill ?? 0xFFFFFFFF);
    _base = recorder.endRecording();
    _load();
  }

  /// Ein angefangenes Bild behält seine Buchstaben.
  Map<String, String> _chooseSigns() {
    final saved = widget.progress.coloringFor(picture.letter);
    if (saved != null &&
        saved.done.isNotEmpty &&
        saved.signs.keys.toSet().containsAll(picture.colors)) {
      return saved.signs;
    }
    return mixSigns(picture, practisedLetters(widget.progress), Random());
  }

  /// Öffnet das Blatt zum Ausdrucken, mit denselben Buchstaben.
  void _openPrint() {
    widget.sound.stopSpeaking();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ColoringPrintScreen(
          data: widget.data,
          picture: picture,
          signs: _signs,
          progress: widget.progress,
          onSigns: (signs) {
            setState(() {
              _signs = signs;
              if (!_finished) {
                _pen = null;
                _suggested = null;
                _message = _start;
              }
            });
            _repaint.value++;
            if (_done.isNotEmpty && !_finished) _save();
          },
        ),
      ),
    );
  }

  Future<void> _load() async {
    final fields = await ColoringFields.build(widget.data, picture);
    if (!mounted) {
      fields.dispose();
      return;
    }
    final saved = widget.progress.coloringFor(picture.letter);
    setState(() {
      _fields = fields;
      if (saved != null) {
        for (final (i, f) in fields.fields.indexed) {
          if (f.spots.any(saved.done.contains)) _done.add(i);
        }
      }
    });
    if (_done.isNotEmpty) setState(() => _message = 'Hier geht es weiter!');
    final name = letterNames[picture.letter.toLowerCase()]!;
    widget.sound.say('$name wie ${picture.word}. $_message', interrupt: true);
  }

  @override
  void dispose() {
    widget.sound.stopSpeaking();
    _suggestTimer?.cancel();
    _ticker.dispose();
    _view.dispose();
    _repaint.dispose();
    _fields?.dispose();
    _base.dispose();
    super.dispose();
  }

  void _tick(Duration _) {
    final now = DateTime.now();
    _spreading.removeWhere((_, s) => now.difference(s.$2) > _fillTime);
    if (_spreading.isEmpty) _ticker.stop();
    _repaint.value++;
  }

  void _animate() {
    if (!_ticker.isActive) _ticker.start();
  }

  int _left(String color) {
    final fields = _fields?.fields ?? const [];
    var n = 0;
    for (var i = 0; i < fields.length; i++) {
      if (fields[i].color == color && !_done.contains(i)) n++;
    }
    return n;
  }

  void _choose(String color) {
    widget.sound.play(Sfx.tick);
    widget.sound.say(spokenSign(_signs[color]!), interrupt: true);
    setState(() {
      _pen = color;
      _suggested = null;
      _wrongInRow = 0;
      _message = _left(color) == 0
          ? 'Mit diesem Stift bist du fertig.'
          : 'Male alle Felder mit ${_signs[color]!.split('').join(' und ')} aus!';
    });
  }

  /// [p] im Bild, [scale] = Bildschirmpunkte je Bildeinheit (mit Zoom).
  void _tap(Offset p, double scale) {
    final fields = _fields;
    if (fields == null || _finished) return;
    final pen = _pen;
    if (pen == null) {
      setState(() => _message = 'Nimm zuerst einen Stift!');
      widget.sound.say(_message, interrupt: true);
      return;
    }
    bool open(int f) => !_done.contains(f);
    bool fits(int f) => open(f) && fields.fields[f].color == pen;
    final hit = fields.fieldAt(p);
    final onOpen = hit != null && open(hit);
    // Knapp daneben zählt auch, vor allem bei kleinen Feldern.
    final target = onOpen && fits(hit)
        ? hit
        : fields.nearest(p, (onOpen ? 8 : 22) / scale, fits);
    if (target != null) {
      _fill(target, p);
    } else if (onOpen) {
      _wrong(fields.fields[hit], p);
    }
  }

  void _fill(int field, Offset from) {
    final color = _fields!.fields[field].color;
    setState(() {
      _done.add(field);
      _spreading[field] = (from, DateTime.now());
      _wrongInRow = 0;
      _suggested = null;
    });
    _animate();
    _save();
    if (_finished) {
      _message = 'Super! Dein Bild ist fertig.';
      _view.value = Matrix4.identity();
      widget.sound.play(Sfx.levelDone);
      widget.sound.say(_message, interrupt: true);
    } else if (_left(color) == 0) {
      _message = 'Toll! Nimm jetzt einen anderen Stift.';
      widget.sound.play(Sfx.star);
      widget.sound.say(_message, interrupt: true);
    } else {
      widget.sound.play(Sfx.pour);
    }
  }

  void _wrong(ColoringField field, Offset p) {
    // Der Buchstabe, der dem Finger am nächsten ist.
    final spot = field.spots.reduce((a, b) {
      double d(int i) =>
          (Offset(picture.spots[i].x, picture.spots[i].y) - p).distance;
      return d(a) <= d(b) ? a : b;
    });
    final letter = spotLetter(picture, _signs, spot);
    _wrongInRow++;
    widget.sound.play(Sfx.wrong);
    widget.sound.say('Hier steht ein ${spokenSign(letter)}.', interrupt: true);
    setState(() {
      _message = 'Hier steht ein $letter. Welcher Stift passt?';
      if (_wrongInRow >= 2) _suggested = field.color;
    });
    if (_suggested != null) {
      _suggestTimer?.cancel();
      _suggestTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _suggested = null);
      });
    }
  }

  void _save() {
    final fields = _fields!.fields;
    widget.progress.saveColoring(
      picture.letter,
      SavedColoring(
        _signs,
        {
          if (!_finished)
            for (final f in _done) ...fields[f].spots,
        },
        finished: _finished ||
            (widget.progress.coloringFor(picture.letter)?.finished ?? false),
      ),
    );
  }

  void _restart() {
    setState(() {
      _done.clear();
      _spreading.clear();
      _pen = null;
      _message = _start;
    });
    _save();
    widget.sound.say(_start, interrupt: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: traceBackground),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            final unit = min(c.maxWidth, c.maxHeight) / 100;
            final wide = c.maxWidth > c.maxHeight * 1.1;
            final pad = unit * 2.5;
            final body = _fields == null
                ? const Center(child: CircularProgressIndicator())
                : _picture();
            final panel = _finished ? _finishedPanel(unit) : _pens(unit, wide);
            return Padding(
              padding: EdgeInsets.fromLTRB(pad, unit, pad, pad),
              child: Column(
                children: [
                  _header(unit, narrow: c.maxWidth < 600),
                  SizedBox(height: unit),
                  Expanded(
                    child: wide
                        ? Row(
                            children: [
                              Expanded(child: body),
                              SizedBox(width: pad),
                              SizedBox(width: c.maxWidth * .26, child: panel),
                            ],
                          )
                        : Column(
                            children: [
                              Expanded(child: body),
                              SizedBox(height: pad),
                              SizedBox(height: unit * 48, child: panel),
                            ],
                          ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  /// Auf schmalen Bildschirmen steht der Hinweis unter den Symbolen.
  Widget _header(double unit, {required bool narrow}) {
    final size = unit * (narrow ? 4.4 : 3.6);
    // Immer Platz für zwei Zeilen, damit das Bild beim Textwechsel nicht
    // springt.
    final message = SizedBox(
      height: size * 2.5,
      child: Center(
        child: Text(
          _message,
          textAlign: TextAlign.center,
          maxLines: 2,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: size,
            height: 1.2,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
    final icons = Row(
      children: [
        IconButton(
          tooltip: 'Zurück',
          iconSize: unit * 6,
          color: Colors.white70,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        Expanded(child: narrow ? const SizedBox() : message),
        AudioToggles(sound: widget.sound, size: unit * 6),
        IconButton(
          tooltip: 'Blatt ausdrucken',
          iconSize: unit * 6,
          color: Colors.white,
          onPressed: _openPrint,
          icon: const Icon(Icons.print_rounded),
        ),
      ],
    );
    return narrow ? Column(children: [icons, message]) : icons;
  }

  Widget _picture() {
    final data = widget.data;
    return Center(
      child: AspectRatio(
        aspectRatio: data.width / data.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: LayoutBuilder(builder: (context, c) {
            final k = c.maxWidth / data.width;
            return InteractiveViewer(
              transformationController: _view,
              maxScale: 5,
              child: GestureDetector(
                key: const ValueKey('ausmalbild'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _tap(
                    d.localPosition / k, k * _view.value.getMaxScaleOnAxis()),
                child: CustomPaint(
                  size: Size(c.maxWidth, c.maxHeight),
                  painter: _PaintPainter(this, _repaint),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _pens(double unit, bool wide) {
    final columns = wide ? 2 : 3;
    final colors = picture.colors;
    final gap = unit * 2;
    return Column(
      children: [
        for (var i = 0; i < colors.length; i += columns) ...[
          if (i > 0) SizedBox(height: gap),
          Expanded(
            child: Row(
              children: [
                for (var k = i; k < i + columns; k++) ...[
                  if (k > i) SizedBox(width: gap),
                  Expanded(
                    child: k < colors.length
                        ? _penCard(colors[k], unit)
                        : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _penCard(String color, double unit) {
    final sign = _signs[color]!;
    final selected = color == _pen;
    final left = _left(color);
    final ready = _fields != null && left == 0;
    final radius = BorderRadius.circular(unit * 4);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Stift $color, ${sign.split('').join(' und ')}',
      child: ExcludeSemantics(
        child: AnimatedScale(
          scale: color == _suggested ? 1.12 : (selected ? 1.04 : 1),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          child: Material(
            color: Color(widget.data.palette[color]!),
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: selected
                    ? Colors.white
                    : (color == _suggested
                        ? const Color(0xFFFFD54F)
                        : Colors.black26),
                width: selected || color == _suggested ? unit * 1.2 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _choose(color),
              child: Padding(
                padding: EdgeInsets.all(unit * 2),
                child: FittedBox(
                  child: Container(
                    width: 96,
                    height: 72,
                    decoration: BoxDecoration(
                      color: _paper,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Stack(
                      children: [
                        Center(
                          child: GrundLetter(
                            sign,
                            box: 72,
                            fontSize: 48,
                            color: ready ? Colors.black26 : _dark,
                          ),
                        ),
                        Positioned(
                          right: 5,
                          bottom: 3,
                          child: ready
                              ? const Icon(Icons.check_circle,
                                  color: Color(0xFF43A047), size: 24)
                              : Text(
                                  '$left',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black45,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _finishedPanel(double unit) {
    Widget button(String label, VoidCallback onTap) => SizedBox(
          width: 230,
          height: 52,
          child: FilledButton(
            onPressed: onTap,
            child: Text(label,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          ),
        );
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, color: Colors.amber, size: 84),
            const Text(
              'Geschafft!',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            button('Anderes Bild', () => Navigator.of(context).pop()),
            const SizedBox(height: 10),
            button('Nochmal malen', _restart),
          ],
        ),
      ),
    );
  }
}

class _PaintPainter extends CustomPainter {
  _PaintPainter(this.state, Listenable repaint) : super(repaint: repaint);

  final _ColoringPaintScreenState state;

  @override
  void paint(Canvas canvas, Size size) {
    final data = state.widget.data;
    final picture = state.picture;
    final fields = state._fields!.fields;
    final now = DateTime.now();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    canvas.scale(size.width / data.width);
    final hidden = <int>{};
    for (final i in state._done) {
      final f = fields[i];
      final spreading = state._spreading[i];
      if (spreading == null) {
        f.draw(canvas);
        hidden.addAll(f.spots);
        continue;
      }
      // Die Farbe breitet sich vom Finger her aus.
      final (from, since) = spreading;
      final t = min(
          1.0, now.difference(since).inMilliseconds / _fillTime.inMilliseconds);
      final b = f.bounds;
      final reach = [b.topLeft, b.topRight, b.bottomLeft, b.bottomRight]
          .map((c) => (c - from).distance)
          .reduce(max);
      canvas.save();
      canvas.clipPath(Path()
        ..addOval(Rect.fromCircle(
            center: from, radius: reach * Curves.easeOut.transform(t))));
      f.draw(canvas);
      canvas.restore();
      if (t > .5) hidden.addAll(f.spots);
    }

    drawLinesOver(canvas, state._base, Size(data.width, data.height));
    drawSpots(CanvasSurface(canvas), data, picture, state._signs, skip: hidden);
  }

  @override
  bool shouldRepaint(_PaintPainter old) => true;
}
