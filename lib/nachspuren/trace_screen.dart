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

/// Stiftfarben zur Auswahl (2 Reihen à 8).
const tracePenColors = [
  Color(0xFF1E88E5), // Blau
  Color(0xFF0D47A1), // Dunkelblau
  Color(0xFF00ACC1), // Türkis
  Color(0xFF00897B), // Petrol
  Color(0xFF43A047), // Grün
  Color(0xFF7CB342), // Hellgrün
  Color(0xFFFBC02D), // Gelb
  Color(0xFFFB8C00), // Orange
  Color(0xFFF4511E), // Tieforange
  Color(0xFFE53935), // Rot
  Color(0xFFD81B60), // Pink
  Color(0xFFF06292), // Rosa
  Color(0xFF8E24AA), // Lila
  Color(0xFF5E35B1), // Violett
  Color(0xFF6D4C41), // Braun
  Color(0xFF212121), // Schwarz
];
const _inkDone = Color(0xFF43A047);
const _gold = Color(0xFFFFB300);

/// Darunter liegt zu viel neben der Spur: noch einmal versuchen.
const traceMinAccuracy = 0.55;

/// Sterne aus der durchschnittlichen Genauigkeit eines Levels.
int traceStars(double accuracy) =>
    accuracy >= 0.85 ? 3 : (accuracy >= 0.7 ? 2 : 1);

/// So oft wird jeder Buchstabe pro Schritt nachgespurt (2 × 2 Felder).
const traceRepeats = 4;

/// Lage der Felder, für die Ansage des schönsten Buchstabens.
const traceSlotNames = [
  'oben links',
  'oben rechts',
  'unten links',
  'unten rechts'
];

/// Lage des Buchstabens in einem Feld des Schreibblatts (quadratisch,
/// Kantenlänge [size]): Schriftgröße und Schreiblinien.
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

  static const cells = 120;
  double get cell => size / cells;

  TextPainter glyph(String letter, String family, Color color) => TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: letter,
          style:
              TextStyle(fontFamily: family, fontSize: fontSize, color: color),
        ),
      )..layout();

  /// Zeichnet den Buchstaben mittig auf die Grundlinie.
  void paintGlyph(Canvas canvas, TextPainter tp) {
    final base = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.paint(canvas, Offset((size - tp.width) / 2, baseline - base));
  }

  /// Rastert die Spur (Grundschrift Regular) auf [cells] × [cells] Zellen.
  Future<List<bool>> buildTarget(
    String letter, {
    String family = grundschrift,
  }) async {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)..scale(1 / cell);
    paintGlyph(canvas, glyph(letter, family, Colors.black));
    final image = await rec.endRecording().toImage(cells, cells);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    final bytes = data!.buffer.asUint8List();
    return [for (var i = 0; i < cells * cells; i++) bytes[i * 4 + 3] > 80];
  }

  /// Prüfer für eine gerasterte Spur aus [buildTarget].
  TraceChecker checkerFor(List<bool> target) => TraceChecker(
        width: cells,
        height: cells,
        target: target,
        // Seitlich darf die Linie gut eine Strichbreite danebenliegen …
        tolerance: fontSize * 0.07 / cell,
        // … aber kein Stück der Mittellinie länger als 0,08 em fehlen.
        maxGap: (fontSize * 0.08 / cell).round(),
      );

  Future<TraceChecker> buildChecker(String letter) async =>
      checkerFor(await buildTarget(letter));

  /// Der dicke Anfangspunkt aus dem Schnitt „Punkt“ (in Rasterzellen).
  Future<StartDot?> buildStartDot(String letter) async => findStartDot(
      await buildTarget(letter, family: grundschriftPunkt), cells, cells);

  /// Spielraum um den Anfangspunkt (in Rasterzellen), damit ihn auch ein
  /// Kinderfinger sicher trifft.
  double get startSlack => fontSize * 0.07 / cell;
}

/// Ein Feld des Schreibblatts mit einem Buchstaben zum Nachspuren.
class _Slot {
  _Slot(this.origin);

  /// Linke obere Ecke auf dem Blatt.
  final Offset origin;

  /// Striche in Feldkoordinaten.
  final List<List<Offset>> strokes = [];

  /// Farbe je Strich (gleich lang wie [strokes]).
  final List<Color> colors = [];
  TraceChecker? checker;
  StartDot? start;

  /// Kurz hervorgehoben, wenn nicht beim Anfangspunkt begonnen wurde.
  bool hint = false;
  bool done = false;
  double accuracy = 0;

  /// Gesamtnote ([TraceChecker.quality]) zum Küren des schönsten Buchstabens.
  double quality = 0;

  /// Der schönste der vier Buchstaben dieses Schritts.
  bool best = false;

  void clear() {
    strokes.clear();
    colors.clear();
    checker?.clear();
  }

  void replay(double cell) {
    final c = checker;
    if (c == null) return;
    for (final s in strokes) {
      c.addPoint(s.first / cell);
      for (var i = 1; i < s.length; i++) {
        c.addSegment(s[i - 1] / cell, s[i] / cell);
      }
    }
  }
}

/// Spielbildschirm: erst den großen, dann den kleinen Buchstaben je viermal
/// nachspuren.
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
  int _stepsDone = 0;
  final List<double> _accuracies = [];
  bool get _finished => _stepsDone == 2;

  List<_Slot> _slots = [];
  _Slot? _active;
  int? _pointer;

  /// Sobald ein Stift benutzt wurde, zählen Finger nicht mehr (Handballen).
  bool _stylusSeen = false;

  TraceLayout? _layout;
  int _targetGeneration = 0;

  /// Schritt gerade geschafft (alles grün, keine Eingabe) bzw. Hinweistext.
  bool _stepDone = false;

  /// Lob nach einem Schritt (welcher Buchstabe am schönsten ist).
  String? _praise;
  String? _message;
  final List<Timer> _timers = [];

  LetterLevel get level => widget.level;
  Color get _penColor => tracePenColors[
      widget.progress.penColor.clamp(0, tracePenColors.length - 1)];

  String get _letter => _step == 0 ? level.upper : level.lower;
  int get _slotsDone => _slots.where((s) => s.done).length;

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
            ? 'Spure das große ${level.name} viermal nach. '
                'Fang immer beim dicken Punkt an!'
            : 'Jetzt das kleine ${level.name}, auch viermal.',
        interrupt: true,
      );

  void _later(int ms, VoidCallback f) => _timers.add(Timer(
        Duration(milliseconds: ms),
        () {
          if (mounted) f();
        },
      ));

  /// Felder für Größe und Buchstaben vorbereiten.
  void _ensureSlots(TraceLayout layout) {
    if (_layout?.size == layout.size) return;
    _layout = layout;
    _resetSlots();
  }

  void _resetSlots() {
    final layout = _layout;
    if (layout == null) return;
    final s = layout.size;
    _slots = [
      for (var i = 0; i < traceRepeats; i++)
        _Slot(Offset((i % 2) * s, (i ~/ 2) * s)),
    ];
    _active = null;
    _pointer = null;
    final gen = ++_targetGeneration;
    final slots = _slots;
    Future.wait([
      layout.buildTarget(_letter),
      layout.buildStartDot(_letter),
    ]).then((r) {
      if (!mounted || gen != _targetGeneration) return;
      final target = r[0] as List<bool>;
      final start = r[1] as StartDot?;
      for (final slot in slots) {
        slot.start = start;
        slot.checker = layout.checkerFor(target);
        // Bereits Gezeichnetes nachtragen.
        slot.replay(layout.cell);
      }
      setState(() {});
    });
  }

  /// Löscht alle noch nicht geschafften Felder.
  void _clear() {
    setState(() {
      for (final s in _slots) {
        if (!s.done) s.clear();
      }
      _message = null;
    });
  }

  bool _accepts(PointerEvent e) {
    if (_stepDone || _finished) return false;
    if (e.kind == PointerDeviceKind.stylus ||
        e.kind == PointerDeviceKind.invertedStylus) {
      _stylusSeen = true;
      return true;
    }
    return !_stylusSeen || e.kind != PointerDeviceKind.touch;
  }

  void _down(PointerDownEvent e) {
    final layout = _layout;
    if (_pointer != null || layout == null || !_accepts(e)) return;
    final s = layout.size;
    final col = (e.localPosition.dx / s).floor().clamp(0, 1);
    final row = (e.localPosition.dy / s).floor().clamp(0, 1);
    final slot = _slots[row * 2 + col];
    if (slot.done) return;
    final p = e.localPosition - slot.origin;
    // Der erste Strich muss beim dicken Anfangspunkt beginnen.
    final start = slot.start;
    if (slot.strokes.isEmpty &&
        start != null &&
        !start.contains(p / layout.cell, slack: layout.startSlack)) {
      _wrongStart(slot);
      return;
    }
    _pointer = e.pointer;
    _active = slot;
    setState(() {
      _message = null;
      slot.strokes.add([p]);
      slot.colors.add(_penColor);
    });
    slot.checker?.addPoint(p / layout.cell);
  }

  DateTime? _lastStartHint;

  void _wrongStart(_Slot slot) {
    widget.sound.play(Sfx.wrong);
    // Nicht bei jedem Antippen erneut vorlesen.
    final now = DateTime.now();
    if (_lastStartHint == null ||
        now.difference(_lastStartHint!) > const Duration(seconds: 4)) {
      _lastStartHint = now;
      widget.sound.say('Fang beim dicken Punkt an!', interrupt: true);
    }
    setState(() {
      _message = 'Fang beim dicken Punkt an!';
      slot.hint = true;
    });
    _later(1200, () => setState(() => slot.hint = false));
  }

  void _move(PointerMoveEvent e) {
    final slot = _active;
    if (e.pointer != _pointer || slot == null) return;
    final stroke = slot.strokes.last;
    final p = e.localPosition - slot.origin;
    if ((p - stroke.last).distance < 1.5) return;
    final cell = _layout!.cell;
    slot.checker?.addSegment(stroke.last / cell, p / cell);
    setState(() => stroke.add(p));
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final slot = _active;
    _active = null;
    final c = slot?.checker;
    if (slot == null || c == null || !c.complete) return;
    if (c.accuracy < traceMinAccuracy) {
      widget.sound.play(Sfx.wrong);
      widget.sound.say(
        'Das war noch etwas ungenau. Versuch es noch einmal!',
        interrupt: true,
      );
      setState(() => _message = 'Noch etwas ungenau – nochmal!');
      _later(900, () => setState(slot.clear));
      return;
    }
    widget.sound.play(Sfx.correct);
    setState(() {
      slot.done = true;
      slot.accuracy = c.accuracy;
      slot.quality = c.quality;
    });
    if (_slotsDone < _slots.length) return;

    _accuracies.addAll(_slots.map((s) => s.accuracy));
    // Den schönsten der vier Buchstaben küren.
    var best = 0;
    for (var i = 1; i < _slots.length; i++) {
      if (_slots[i].quality > _slots[best].quality) best = i;
    }
    final where = traceSlotNames[best];
    widget.sound.say(
      'Super! Am schönsten ist der Buchstabe $where.',
      interrupt: true,
    );
    setState(() {
      _slots[best].best = true;
      _praise = 'Am schönsten: $where!';
      _stepsDone++;
      _stepDone = true;
    });
    if (_finished) {
      _later(3000, _onFinished);
    } else {
      _later(3500, () {
        setState(() {
          _step = 1;
          _stepDone = false;
          _resetSlots();
        });
        _announce();
      });
    }
  }

  int get _stars =>
      traceStars(_accuracies.reduce((a, b) => a + b) / _accuracies.length);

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
      _stepsDone = 0;
      _accuracies.clear();
      _stepDone = false;
      _message = null;
      _resetSlots();
    });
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
                if (_finished && _stepDone) _buildFinished(c),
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
    final layout = TraceLayout(size / 2);
    _ensureSlots(layout);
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
            slots: _slots,
            // Neu zeichnen, wenn sich Striche ändern.
            version: Object.hashAll([
              for (final s in _slots) ...[
                s.strokes.length,
                s.strokes.isEmpty ? 0 : s.strokes.last.length,
                s.done,
                s.hint,
                s.best,
              ],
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
      final done = _stepsDone > step;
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
                child:
                    Icon(Icons.check_circle, color: _inkDone, size: unit * 5),
              ),
          ],
        ),
      );
    }

    Widget button(IconData icon, String label, VoidCallback onTap) =>
        FilledButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: unit * 4.5),
          label: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style:
                  TextStyle(fontSize: unit * 3.4, fontWeight: FontWeight.bold),
            ),
          ),
          style: FilledButton.styleFrom(
            minimumSize: Size(0, unit * 9),
            padding: EdgeInsets.symmetric(horizontal: unit * 2),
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
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Fortschritt im aktuellen Schritt: ein Kreis je Feld.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < traceRepeats; i++)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: unit * 0.8),
                      child: Icon(
                        i < _slotsDone
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: i < _slotsDone ? _inkDone : Colors.white54,
                        size: unit * 6,
                      ),
                    ),
                ],
              ),
              SizedBox(height: unit * 3),
              Flexible(
                child: Text(
                  _message ??
                      (_stepDone
                          ? (_praise ?? 'Super!')
                          : 'Fang beim dicken Punkt an und fahre die Punkte nach.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: unit * 4,
                    fontWeight: FontWeight.bold,
                    color: _message != null
                        ? const Color(0xFFFFAB91)
                        : (_stepDone ? const Color(0xFFFFD54F) : Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
        _buildPalette(unit),
        SizedBox(height: unit * 3),
        Row(
          children: [
            Expanded(
              child: button(Icons.cleaning_services_rounded, 'Löschen', _clear),
            ),
            SizedBox(width: unit * 2),
            Expanded(
              child: button(Icons.volume_up_rounded, 'Anhören', _announce),
            ),
          ],
        ),
      ],
    );
  }

  /// 16 Stiftfarben in zwei Reihen.
  Widget _buildPalette(double unit) {
    final selected = widget.progress.penColor;
    return LayoutBuilder(builder: (context, c) {
      const perRow = 8;
      final gap = unit * 1.2;
      final d = min(unit * 6, (c.maxWidth - gap * (perRow - 1)) / perRow);
      Widget swatch(int i) {
        final active = i == selected;
        return GestureDetector(
          onTap: () => setState(() => widget.progress.penColor = i),
          child: Container(
            width: d,
            height: d,
            decoration: BoxDecoration(
              color: tracePenColors[i],
              shape: BoxShape.circle,
              border: Border.all(
                color: active ? Colors.white : Colors.white24,
                width: active ? d * 0.14 : d * 0.04,
              ),
              boxShadow: active
                  ? const [BoxShadow(color: Colors.black38, blurRadius: 6)]
                  : null,
            ),
            child: active
                ? Icon(Icons.edit_rounded, color: Colors.white, size: d * 0.5)
                : null,
          ),
        );
      }

      return Column(
        children: [
          for (var row = 0; row < 2; row++)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : gap),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < perRow; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    swatch(row * perRow + i),
                  ],
                ],
              ),
            ),
        ],
      );
    });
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

/// Schreibblatt mit 2 × 2 Feldern: Lineatur, Spur, Punkte und Striche.
class _SheetPainter extends CustomPainter {
  _SheetPainter({
    required this.layout,
    required this.letter,
    required this.slots,
    required this.version,
  });

  /// Lage innerhalb eines Feldes.
  final TraceLayout layout;
  final String letter;
  final List<_Slot> slots;
  final int version;

  static final Map<String, TextPainter> _cache = {};

  TextPainter _glyph(String family, Color color) => _cache.putIfAbsent(
        '$family|$letter|${layout.fontSize.toStringAsFixed(1)}',
        () => layout.glyph(letter, family, color),
      );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _paper);
    final s = layout.size;

    // Lineatur je Zeile: Ober-, Mittel-, Grund- und Unterlinie.
    final line = Paint()
      ..color = const Color(0x552196F3)
      ..strokeWidth = size.width * 0.003;
    final base = Paint()
      ..color = const Color(0x992196F3)
      ..strokeWidth = size.width * 0.005;
    for (final top in [0.0, s]) {
      for (final y in [layout.capLine, layout.xLine, layout.descLine]) {
        canvas.drawLine(Offset(0, top + y), Offset(size.width, top + y), line);
      }
      canvas.drawLine(Offset(0, top + layout.baseline),
          Offset(size.width, top + layout.baseline), base);
    }
    // Trennlinie zwischen linken und rechten Feldern.
    canvas.drawLine(
      Offset(s, s * 0.05),
      Offset(s, size.height - s * 0.05),
      Paint()
        ..color = const Color(0x33795548)
        ..strokeWidth = size.width * 0.004,
    );

    final track = _glyph(grundschrift, _track);
    final dots = _glyph(grundschriftPunkt, _dots);
    for (final slot in slots) {
      canvas.save();
      canvas.translate(slot.origin.dx, slot.origin.dy);
      canvas.clipRect(Offset.zero & Size.square(s));
      if (slot.best) {
        // Der schönste Buchstabe: golden umrandet, mit Pokal.
        canvas.drawRect(
          Offset.zero & Size.square(s),
          Paint()..color = const Color(0x33FFC107),
        );
        canvas.drawRect(
          (Offset.zero & Size.square(s)).deflate(s * 0.02),
          Paint()
            ..color = _gold
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.025,
        );
        _paintIcon(canvas, Icons.emoji_events, _gold, s * 0.18,
            Offset(s * 0.78, s * 0.03));
      } else if (slot.done) {
        canvas.drawRect(
          Offset.zero & Size.square(s),
          Paint()..color = const Color(0x1443A047),
        );
        // Häkchen oben rechts im geschafften Feld.
        _paintIcon(canvas, Icons.check_circle, _inkDone, s * 0.13,
            Offset(s * 0.83, s * 0.04));
      }
      layout.paintGlyph(canvas, track);
      layout.paintGlyph(canvas, dots);
      final start = slot.start;
      if (slot.hint && start != null) {
        // Anfangspunkt hervorheben.
        final c = start.center * layout.cell;
        final r = start.radius * layout.cell;
        canvas.drawCircle(c, r * 2.4, Paint()..color = const Color(0x55FFB300));
        canvas.drawCircle(
          c,
          r * 2.4,
          Paint()
            ..color = const Color(0xFFFF8F00)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.35,
        );
      }

      final ink = Paint()
        ..strokeWidth = layout.inkWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < slot.strokes.length; i++) {
        final st = slot.strokes[i];
        ink.color = slot.colors[i];
        if (st.length == 1) {
          canvas.drawCircle(
              st.first, layout.inkWidth / 2, Paint()..color = ink.color);
          continue;
        }
        final path = Path()..moveTo(st.first.dx, st.first.dy);
        for (final p in st.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, ink);
      }
      canvas.restore();
    }
  }

  static void _paintIcon(
      Canvas canvas, IconData icon, Color color, double size, Offset at) {
    TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          color: color,
        ),
      ),
    )
      ..layout()
      ..paint(canvas, at);
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.version != version ||
      old.letter != letter ||
      old.slots != slots ||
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
