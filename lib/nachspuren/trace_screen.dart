import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../buchstaben/letter_levels.dart';
import 'trace_checker.dart';
import 'trace_progress.dart';

/// Schriftfamilie der gepunkteten Grundschrift (Schnitt „Punkt“).
const grundschriftPunkt = 'GrundschriftPunkt';

/// Hintergrund des Nachspurens (Menü und Spiel).
const traceBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF1B3A4B), Color(0xFF3F7D58)],
);

const _paper = Color(0xFFFFF8E7);
const _track = Color(0xFFEDE0C8);
const _dots = Color(0xFF5D4037);
const _ink = Color(0xFF1E88E5);
const _inkDone = Color(0xFF43A047);

/// Darunter liegt zu viel neben der Spur: noch einmal versuchen.
const traceMinAccuracy = 0.55;

/// Sterne aus der schlechtesten Genauigkeit eines Levels.
int traceStars(double accuracy) =>
    accuracy >= 0.85 ? 3 : (accuracy >= 0.7 ? 2 : 1);

/// Lage des Buchstabens auf dem Schreibblatt (quadratisch, Kantenlänge
/// [size]): Schriftgröße und Schreiblinien.
class TraceLayout {
  TraceLayout(this.size)
      : fontSize = size * 0.66,
        capLine = size * 0.13;

  final double size;
  final double fontSize;

  /// Oberlinie (Höhe der Großbuchstaben).
  final double capLine;
  double get baseline => capLine + fontSize * 0.807;
  double get xLine => baseline - fontSize * 0.43;
  double get descLine => baseline + fontSize * 0.27;

  /// Strichbreite beim Zeichnen.
  double get inkWidth => fontSize * 0.075;

  TextPainter glyph(String letter, String family, Color color) =>
      TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: letter,
          style: TextStyle(fontFamily: family, fontSize: fontSize, color: color),
        ),
      )..layout();

  /// Zeichnet den Buchstaben mittig auf die Grundlinie.
  void paintGlyph(Canvas canvas, TextPainter tp) {
    final base = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.paint(canvas, Offset((size - tp.width) / 2, baseline - base));
  }

  /// Rastert die Spur (Grundschrift Regular) für den [TraceChecker].
  Future<TraceChecker> buildChecker(String letter) async {
    const cells = 120;
    final cell = size / cells;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)..scale(1 / cell);
    paintGlyph(canvas, glyph(letter, grundschrift, Colors.black));
    final image = await rec.endRecording().toImage(cells, cells);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    final bytes = data!.buffer.asUint8List();
    return TraceChecker(
      width: cells,
      height: cells,
      target: [for (var i = 0; i < cells * cells; i++) bytes[i * 4 + 3] > 80],
      // Seitlich darf die Linie gut eine Strichbreite danebenliegen …
      tolerance: fontSize * 0.06 / cell,
      // … aber kein Stück der Mittellinie länger als 0,08 em fehlen.
      maxGap: (fontSize * 0.08 / cell).round(),
    );
  }
}

/// Spielbildschirm: erst den großen, dann den kleinen Buchstaben nachspuren.
class TraceScreen extends StatefulWidget {
  const TraceScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
  });

  final LetterLevel level;
  final TraceProgress progress;
  final SoundService sound;

  @override
  State<TraceScreen> createState() => _TraceScreenState();
}

class _TraceScreenState extends State<TraceScreen> {
  /// 0 = großer Buchstabe, 1 = kleiner Buchstabe.
  int _step = 0;
  final List<double> _accuracies = [];
  bool get _finished => _accuracies.length == 2;

  final List<List<Offset>> _strokes = [];
  int? _pointer;

  /// Sobald ein Stift benutzt wurde, zählen Finger nicht mehr (Handballen).
  bool _stylusSeen = false;

  TraceChecker? _checker;
  TraceLayout? _layout;
  int _checkerGeneration = 0;

  /// Gerade geschafft (grün, keine Eingabe) bzw. Hinweistext.
  bool _done = false;
  String? _message;
  final List<Timer> _timers = [];

  LetterLevel get level => widget.level;
  String get _letter => _step == 0 ? level.upper : level.lower;

  @override
  void initState() {
    super.initState();
    widget.sound.music(on: false);
    _announce();
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    widget.sound.stopSpeaking();
    super.dispose();
  }

  void _announce() => widget.sound.say(
        _step == 0
            ? 'Spure das große ${level.name} nach. Fang beim dicken Punkt an!'
            : 'Jetzt das kleine ${level.name}.',
        interrupt: true,
      );

  void _later(int ms, VoidCallback f) => _timers.add(Timer(
        Duration(milliseconds: ms),
        () {
          if (mounted) f();
        },
      ));

  /// Spur für Buchstabe und Größe vorbereiten (asynchron).
  void _ensureChecker(TraceLayout layout) {
    if (_layout?.size == layout.size && _checker != null) return;
    if (_layout?.size == layout.size) return; // wird gerade erstellt
    _layout = layout;
    _rebuildChecker();
  }

  void _rebuildChecker() {
    final layout = _layout;
    if (layout == null) return;
    final gen = ++_checkerGeneration;
    _checker = null;
    layout.buildChecker(_letter).then((c) {
      if (!mounted || gen != _checkerGeneration) return;
      // Bereits Gezeichnetes nachtragen.
      _replay(c, layout);
      setState(() => _checker = c);
    });
  }

  void _replay(TraceChecker c, TraceLayout layout) {
    final cell = layout.size / c.width;
    for (final s in _strokes) {
      c.addPoint(s.first / cell);
      for (var i = 1; i < s.length; i++) {
        c.addSegment(s[i - 1] / cell, s[i] / cell);
      }
    }
  }

  void _clear() {
    setState(() {
      _strokes.clear();
      _checker?.clear();
      _message = null;
    });
  }

  bool _accepts(PointerEvent e) {
    if (_done || _finished) return false;
    if (e.kind == PointerDeviceKind.stylus ||
        e.kind == PointerDeviceKind.invertedStylus) {
      _stylusSeen = true;
      return true;
    }
    return !_stylusSeen || e.kind != PointerDeviceKind.touch;
  }

  void _down(PointerDownEvent e) {
    if (_pointer != null || !_accepts(e)) return;
    _pointer = e.pointer;
    final p = e.localPosition;
    setState(() {
      _message = null;
      _strokes.add([p]);
    });
    final c = _checker;
    if (c != null) c.addPoint(p / (_layout!.size / c.width));
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    final stroke = _strokes.last;
    final p = e.localPosition;
    if ((p - stroke.last).distance < 1.5) return;
    final c = _checker;
    if (c != null) {
      final cell = _layout!.size / c.width;
      c.addSegment(stroke.last / cell, p / cell);
    }
    setState(() => stroke.add(p));
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final c = _checker;
    if (c == null || !c.complete) return;
    if (c.accuracy < traceMinAccuracy) {
      widget.sound.play(Sfx.wrong);
      widget.sound.say(
        'Das war noch etwas ungenau. Versuch es noch einmal!',
        interrupt: true,
      );
      setState(() => _message = 'Noch etwas ungenau – nochmal!');
      _later(900, _clear);
      return;
    }
    _accuracies.add(c.accuracy);
    widget.sound.play(Sfx.correct);
    widget.sound.say('Super!', interrupt: true);
    setState(() => _done = true);
    if (_finished) {
      _later(900, _onFinished);
    } else {
      _later(1500, () {
        setState(() {
          _step = 1;
          _done = false;
          _strokes.clear();
        });
        _rebuildChecker();
        _announce();
      });
    }
  }

  int get _stars => traceStars(_accuracies.reduce(min));

  void _onFinished() {
    widget.progress.completeLevel(level.number, _stars);
    setState(() {});
    widget.sound.play(Sfx.levelDone);
    for (var i = 0; i < _stars; i++) {
      _later(400 + i * 280, () => widget.sound.play(Sfx.star));
    }
  }

  void _restart() {
    setState(() {
      _step = 0;
      _accuracies.clear();
      _strokes.clear();
      _done = false;
      _message = null;
    });
    _rebuildChecker();
    _announce();
  }

  void _nextLevel() {
    final next = letterLevels.firstWhere((l) => l.number == level.number + 1);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TraceScreen(
          level: next,
          progress: widget.progress,
          sound: widget.sound,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: traceBackground),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                _buildLayout(c),
                if (_finished && _done) _buildFinished(c),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BoxConstraints c) {
    final w = c.maxWidth;
    final h = c.maxHeight;
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    final landscape = w > h * 1.1;
    final size =
        landscape ? min(h - 2 * pad, w * 0.62) : min(w - 2 * pad, h * 0.62);
    final layout = TraceLayout(size);
    _ensureChecker(layout);
    final sheet = Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.04),
        child: CustomPaint(
          size: Size.square(size),
          painter: _SheetPainter(
            layout: layout,
            letter: _letter,
            strokes: _strokes,
            done: _done,
            // Neu zeichnen, wenn sich Striche ändern.
            version: Object.hashAll([
              _strokes.length,
              _strokes.isEmpty ? 0 : _strokes.last.length,
              _done,
            ]),
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.all(pad),
      child: landscape
          ? Row(children: [
              Expanded(child: _buildPanel(unit)),
              SizedBox(width: pad * 1.5),
              sheet,
            ])
          : Column(children: [
              Expanded(child: _buildPanel(unit)),
              SizedBox(height: pad),
              sheet,
            ]),
    );
  }

  Widget _buildPanel(double unit) {
    Widget stepCard(int step, String letter) {
      final active = step == _step && !_finished;
      final done = _accuracies.length > step;
      return Container(
        width: unit * 20,
        height: unit * 20,
        decoration: BoxDecoration(
          color: _paper,
          borderRadius: BorderRadius.circular(unit * 4),
          border: Border.all(
            color: done
                ? _inkDone
                : (active ? const Color(0xFFFFCA28) : Colors.transparent),
            width: unit * 1,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: GrundLetter(
                letter,
                box: unit * 18,
                fontSize: unit * 12,
                color: const Color(0xFF263238),
              ),
            ),
            if (done)
              Positioned(
                right: unit,
                top: unit,
                child: Icon(Icons.check_circle,
                    color: _inkDone, size: unit * 5),
              ),
          ],
        ),
      );
    }

    Widget button(IconData icon, String label, VoidCallback onTap) =>
        FilledButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: unit * 4.5),
          label: Text(
            label,
            style: TextStyle(fontSize: unit * 3.4, fontWeight: FontWeight.bold),
          ),
          style: FilledButton.styleFrom(
            minimumSize: Size(0, unit * 9),
            backgroundColor: Colors.white24,
            foregroundColor: Colors.white,
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Zur Übersicht',
              iconSize: unit * 6,
              color: Colors.white70,
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            SizedBox(width: unit),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Buchstabe ${level.upper}',
                  style: TextStyle(
                    fontSize: unit * 6,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: unit * 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            stepCard(0, level.upper),
            SizedBox(width: unit * 3),
            stepCard(1, level.lower),
          ],
        ),
        SizedBox(height: unit * 4),
        Expanded(
          child: Center(
            child: Text(
              _message ??
                  (_done
                      ? 'Super!'
                      : 'Fang beim dicken Punkt an und fahre die Punkte nach.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: unit * 4,
                fontWeight: FontWeight.bold,
                color: _message != null
                    ? const Color(0xFFFFAB91)
                    : (_done ? const Color(0xFFA5D6A7) : Colors.white),
              ),
            ),
          ),
        ),
        button(Icons.cleaning_services_rounded, 'Löschen', _clear),
        SizedBox(height: unit * 2),
        button(Icons.volume_up_rounded, 'Anhören', _announce),
      ],
    );
  }

  Widget _buildFinished(BoxConstraints c) {
    final unit = min(c.maxWidth, c.maxHeight) / 100;
    final hasNext = letterLevels.any((l) => l.number == level.number + 1);
    Widget button(String label, VoidCallback onTap) => Padding(
          padding: EdgeInsets.symmetric(vertical: unit),
          child: SizedBox(
            width: unit * 45,
            height: unit * 9,
            child: FilledButton(
              onPressed: onTap,
              child: Text(
                label,
                style: TextStyle(
                    fontSize: unit * 3.6, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        );
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black54,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${level.upper} und ${level.lower} geschafft!',
                style: TextStyle(
                  fontSize: unit * 7,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: unit * 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < _stars ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: unit * 10,
                    ),
                ],
              ),
              SizedBox(height: unit * 3),
              if (hasNext) button('Nächster Buchstabe', _nextLevel),
              button('Nochmal', _restart),
              button('Zur Übersicht', () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Schreibblatt mit Lineatur, Spur, Punkten und den gezeichneten Strichen.
class _SheetPainter extends CustomPainter {
  _SheetPainter({
    required this.layout,
    required this.letter,
    required this.strokes,
    required this.done,
    required this.version,
  });

  final TraceLayout layout;
  final String letter;
  final List<List<Offset>> strokes;
  final bool done;
  final int version;

  static final Map<String, TextPainter> _cache = {};

  TextPainter _glyph(String family, Color color) => _cache.putIfAbsent(
        '$family|$letter|${layout.fontSize.toStringAsFixed(1)}',
        () => layout.glyph(letter, family, color),
      );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _paper);

    // Lineatur: Ober-, Mittel-, Grund- und Unterlinie.
    final line = Paint()
      ..color = const Color(0x552196F3)
      ..strokeWidth = size.width * 0.003;
    for (final y in [layout.capLine, layout.xLine, layout.descLine]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    canvas.drawLine(
      Offset(0, layout.baseline),
      Offset(size.width, layout.baseline),
      line
        ..color = const Color(0x992196F3)
        ..strokeWidth = size.width * 0.005,
    );

    layout.paintGlyph(canvas, _glyph(grundschrift, _track));
    layout.paintGlyph(canvas, _glyph(grundschriftPunkt, _dots));

    final ink = Paint()
      ..color = done ? _inkDone : _ink
      ..strokeWidth = layout.inkWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.length == 1) {
        canvas.drawCircle(
            s.first, layout.inkWidth / 2, Paint()..color = ink.color);
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, ink);
    }
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.version != version ||
      old.letter != letter ||
      old.layout.size != layout.size;
}

/// Kleines Bild für die Hauptmenü-Karte: gepunktetes A, halb nachgespurt.
class TraceArt extends StatelessWidget {
  const TraceArt({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final s = c.maxWidth;
      return Container(
        color: _paper,
        child: Stack(
          children: [
            for (final family in [grundschrift, grundschriftPunkt])
              Positioned.fill(
                child: GrundLetter(
                  'A',
                  box: s,
                  fontSize: s * 0.75,
                  color: family == grundschrift ? _track : _dots,
                  span: TextSpan(
                    text: 'A',
                    style: TextStyle(fontFamily: family),
                  ),
                ),
              ),
            Positioned(
              right: s * 0.06,
              bottom: s * 0.06,
              child: Icon(Icons.edit_rounded, size: s * 0.28, color: _ink),
            ),
          ],
        ),
      );
    });
  }
}
