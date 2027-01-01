import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  _Slot({
    required this.letter,
    required this.origin,
    required this.cell,
    required this.clip,
    required this.group,
    required this.row,
  });

  final String letter;

  /// Linke obere Ecke des Buchstabenquadrats auf dem Blatt.
  final Offset origin;

  /// Bereich des Feldes auf dem Blatt (zum Antippen und Einfärben).
  final Rect cell;

  /// Hierauf werden Spur und Striche beschnitten.
  final Rect clip;

  /// Gruppe für die Kür: ein Feld (Buchstaben) bzw. eine Zeile (Name).
  final int group;

  /// Zeile auf dem Blatt (0 oben, 1 unten).
  final int row;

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

  /// Gesamtnote ([TraceChecker.quality]) zum Küren des schönsten Versuchs.
  double quality = 0;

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

/// Erlaubte Zeichen im Namen (alle gibt es in beiden Schnitten der
/// Grundschrift).
final traceNameAllowed = RegExp('[A-Za-zÄÖÜäöüß]');

/// Längster erlaubter Name.
const traceNameMaxLength = 12;

/// Fragt den Namen für „Mein Name“ ab. Liefert `null` bei Abbruch.
Future<String?> askTraceName(BuildContext context, {String? initial}) {
  final controller = TextEditingController(text: initial ?? '');
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final name = controller.text.trim();
        void submit() {
          if (name.isNotEmpty) Navigator.of(context).pop(name);
        }

        return AlertDialog(
          title: const Text('Wie heißt du?'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            maxLength: traceNameMaxLength,
            style: grundschriftStyle(fontSize: 40),
            decoration: const InputDecoration(hintText: 'Dein Name'),
            inputFormatters: [
              FilteringTextInputFormatter.allow(traceNameAllowed),
            ],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: name.isEmpty ? null : submit,
              child: const Text('Los geht’s'),
            ),
          ],
        );
      },
    ),
  );
}

/// Spielbildschirm. Mit [level]: erst den großen, dann den kleinen Buchstaben
/// je viermal nachspuren. Mit [name]: den eigenen Namen zweimal nachspuren.
class TraceScreen extends StatefulWidget {
  const TraceScreen({
    super.key,
    this.level,
    this.name,
    required this.progress,
    required this.sound,
  }) : assert((level == null) != (name == null));

  final LetterLevel? level;
  final String? name;
  final TraceProgress progress;
  final SoundService sound;

  @override
  State<TraceScreen> createState() => _TraceScreenState();
}

class _TraceScreenState extends State<TraceScreen> {
  /// Buchstaben: 0 = groß, 1 = klein. Name: nur Schritt 0.
  int _step = 0;
  int _stepsDone = 0;
  final List<double> _accuracies = [];

  /// Name beim Spezial-Level (änderbar), sonst `null`.
  String? _name;
  bool get _nameMode => _name != null;
  int get _stepCount => _nameMode ? 1 : 2;
  bool get _finished => _stepsDone == _stepCount;

  /// Anzahl der Gruppen für die Kür: 4 Felder bzw. 2 Zeilen.
  int get _groupCount => _nameMode ? 2 : traceRepeats;

  List<_Slot> _slots = [];
  List<double> _rowTops = [];
  _Slot? _active;
  int? _pointer;

  /// Sobald ein Stift benutzt wurde, zählen Finger nicht mehr (Handballen).
  bool _stylusSeen = false;

  double? _sheetSize;
  TraceLayout? _layout;
  int _targetGeneration = 0;

  /// Schritt gerade geschafft (alles grün, keine Eingabe) bzw. Hinweistext.
  bool _stepDone = false;

  /// Das Ergebnis erscheint erst, wenn das fertige Blatt zu sehen war.
  bool _showResult = false;

  /// Die gekürte schönste Gruppe des Schritts.
  int? _bestGroup;

  /// Lob nach einem Schritt (was am schönsten ist).
  String? _praise;
  String? _message;
  final List<Timer> _timers = [];

  LetterLevel get level => widget.level!;
  Color get _penColor => tracePenColors[
      widget.progress.penColor.clamp(0, tracePenColors.length - 1)];

  String get _letter => _step == 0 ? level.upper : level.lower;

  bool _groupDone(int g) =>
      _slots.where((s) => s.group == g).every((s) => s.done);
  int get _groupsDone => [for (var g = 0; g < _groupCount; g++) _groupDone(g)]
      .where((d) => d)
      .length;

  @override
  void initState() {
    super.initState();
    _name = widget.name;
    widget.sound.music(on: false);
    _announce();
  }

  @override
  void dispose() {
    _cancelTimers();
    widget.sound.stopSpeaking();
    super.dispose();
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _announce() => widget.sound.say(
        _nameMode
            ? 'Schreibe deinen Namen zweimal: $_name. '
                'Fang bei jedem Buchstaben beim dicken Punkt an!'
            : _step == 0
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

  /// Felder für die Blattgröße vorbereiten.
  void _ensureSheet(double size) {
    if (_sheetSize == size) return;
    _sheetSize = size;
    _resetSlots();
  }

  /// Vier gleiche Buchstaben in 2 × 2 Feldern.
  (TraceLayout, List<_Slot>, List<double>) _letterSlots(double size) {
    final l = size / 2;
    return (
      TraceLayout(l),
      [
        for (var i = 0; i < traceRepeats; i++)
          () {
            final cell = Offset((i % 2) * l, (i ~/ 2) * l) & Size.square(l);
            return _Slot(
              letter: _letter,
              origin: cell.topLeft,
              cell: cell,
              clip: cell,
              group: i,
              row: i ~/ 2,
            );
          }(),
      ],
      [0, l],
    );
  }

  /// Der Name zweimal, je eine Zeile; die Schrift wird so groß, dass der
  /// Name in die Breite passt.
  (TraceLayout, List<_Slot>, List<double>) _nameSlots(
      double size, String name) {
    final half = size / 2;
    TextPainter measure(double fontSize) => TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: name,
            style: TextStyle(fontFamily: grundschrift, fontSize: fontSize),
          ),
        )..layout();
    var l = half;
    final maxWidth = size * 0.92;
    final width = measure(TraceLayout(l).fontSize).width;
    if (width > maxWidth) l *= maxWidth / width;
    final layout = TraceLayout(l);
    final tp = measure(layout.fontSize);
    final left = (size - tp.width) / 2;
    final boxes = [
      for (var i = 0; i < name.length; i++)
        tp
            .getBoxesForSelection(
                TextSelection(baseOffset: i, extentOffset: i + 1))
            .fold<Rect?>(
                null,
                (r, b) =>
                    r == null ? b.toRect() : r.expandToInclude(b.toRect())),
    ];
    final slots = <_Slot>[];
    final tops = <double>[];
    for (var row = 0; row < 2; row++) {
      final band = Rect.fromLTWH(0, row * half, size, half);
      final top = row * half + (half - l) / 2;
      tops.add(top);
      for (var i = 0; i < name.length; i++) {
        final box = boxes[i] ?? Rect.zero;
        final cx = left + box.center.dx;
        slots.add(_Slot(
          letter: name[i],
          origin: Offset(cx - l / 2, top),
          cell: Rect.fromLTRB(
            i == 0 ? 0 : left + box.left,
            band.top,
            i == name.length - 1 ? size : left + box.right,
            band.bottom,
          ),
          clip: band,
          group: row,
          row: row,
        ));
      }
    }
    return (layout, slots, tops);
  }

  void _resetSlots() {
    final size = _sheetSize;
    if (size == null) return;
    final (layout, slots, tops) =
        _nameMode ? _nameSlots(size, _name!) : _letterSlots(size);
    _layout = layout;
    _slots = slots;
    _rowTops = tops;
    _bestGroup = null;
    _praise = null;
    _active = null;
    _pointer = null;
    final gen = ++_targetGeneration;
    final letters = {for (final s in slots) s.letter}.toList();
    Future.wait([
      for (final l in letters)
        Future.wait<Object?>([layout.buildTarget(l), layout.buildStartDot(l)]),
    ]).then((results) {
      if (!mounted || gen != _targetGeneration) return;
      for (final slot in slots) {
        final r = results[letters.indexOf(slot.letter)];
        slot.start = r[1] as StartDot?;
        slot.checker = layout.checkerFor(r[0]! as List<bool>);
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

  /// Das Feld unter einem Punkt des Blatts.
  _Slot? _slotAt(Offset p) {
    final size = _sheetSize;
    if (size == null || _slots.isEmpty) return null;
    final row = p.dy < size / 2 ? 0 : 1;
    final inRow = _slots.where((s) => s.row == row).toList();
    return inRow.firstWhere(
      (s) => p.dx >= s.cell.left && p.dx < s.cell.right,
      orElse: () => p.dx < inRow.first.cell.left ? inRow.first : inRow.last,
    );
  }

  void _down(PointerDownEvent e) {
    final layout = _layout;
    if (_pointer != null || layout == null || !_accepts(e)) return;
    final slot = _slotAt(e.localPosition);
    if (slot == null || slot.done) return;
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
    if (_slots.any((s) => !s.done)) return;

    _accuracies.addAll(_slots.map((s) => s.accuracy));
    // Das Schönste küren: Feld bzw. Zeile mit der besten Durchschnittsnote.
    double quality(int g) {
      final q = [
        for (final s in _slots)
          if (s.group == g) s.quality,
      ];
      return q.reduce((a, b) => a + b) / q.length;
    }

    var best = 0;
    for (var g = 1; g < _groupCount; g++) {
      if (quality(g) > quality(best)) best = g;
    }
    final String said;
    final String shown;
    if (_nameMode) {
      final row = best == 0 ? 'obere' : 'untere';
      said = 'Super! Am schönsten ist die $row Zeile.';
      shown = 'Am schönsten: die $row Zeile!';
    } else {
      final where = traceSlotNames[best];
      said = 'Super! Am schönsten ist der Buchstabe $where.';
      shown = 'Am schönsten: $where!';
    }
    widget.sound.say(said, interrupt: true);
    setState(() {
      _bestGroup = best;
      _praise = shown;
      _stepsDone++;
      _stepDone = true;
    });
    if (_finished) {
      // Sofort speichern, damit Zurückgehen die Sterne nicht verliert. Der
      // Name zählt nicht zu den Sternen der Buchstaben-Level.
      if (!_nameMode) widget.progress.completeLevel(level.number, _stars);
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
    setState(() => _showResult = true);
    widget.sound.play(Sfx.levelDone);
    for (var i = 0; i < _stars; i++) {
      _later(400 + i * 280, () => widget.sound.play(Sfx.star));
    }
  }

  void _restart() {
    _cancelTimers();
    setState(() {
      _showResult = false;
      _step = 0;
      _stepsDone = 0;
      _accuracies.clear();
      _stepDone = false;
      _message = null;
      _resetSlots();
    });
    _announce();
  }

  Future<void> _changeName() async {
    final name = await askTraceName(context, initial: _name);
    if (name == null || !mounted) return;
    widget.progress.name = name;
    _name = name;
    _restart();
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
                if (_showResult) _buildFinished(c),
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
    var size =
        landscape ? min(h - 2 * pad, w * 0.62) : min(w - 2 * pad, h * 0.62);
    // Hochkant auf dem iPad ist über dem Blatt wenig Platz: Dann rücken die
    // Bedienelemente nebeneinander.
    final compact = !landscape && h - 3 * pad - size < unit * 82;
    if (compact) size = min(size, h - 3 * pad - unit * 40);
    _ensureSheet(size);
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
            layout: _layout!,
            slots: _slots,
            rowTops: _rowTops,
            divider: !_nameMode,
            showChecks: !_nameMode,
            bestGroup: _bestGroup,
            // Neu zeichnen, wenn sich Striche ändern.
            version: Object.hashAll([
              for (final s in _slots) ...[
                s.strokes.length,
                s.strokes.isEmpty ? 0 : s.strokes.last.length,
                s.done,
                s.hint,
              ],
              _bestGroup,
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
              Expanded(child: _buildPanel(unit, compact: compact)),
              SizedBox(height: pad),
              sheet,
            ]),
    );
  }

  Widget _buildPanel(double unit, {bool compact = false}) {
    final card = unit * (compact ? 13 : 20);
    BoxDecoration cardDecoration(bool active, bool done) => BoxDecoration(
          color: _paper,
          borderRadius: BorderRadius.circular(unit * 4),
          border: Border.all(
            color: done
                ? _inkDone
                : (active ? const Color(0xFFFFCA28) : Colors.transparent),
            width: unit * 1,
          ),
        );

    Widget stepCard(int step, String letter) {
      final active = step == _step && !_finished;
      final done = _stepsDone > step;
      return Container(
        width: card,
        height: card,
        decoration: cardDecoration(active, done),
        child: Stack(
          children: [
            Center(
              child: GrundLetter(
                letter,
                box: card * 0.9,
                fontSize: card * 0.6,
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

    Widget nameCard() => Container(
          height: card,
          padding: EdgeInsets.symmetric(horizontal: unit * 3),
          decoration: cardDecoration(!_finished, _finished),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _name!,
                style: grundschriftStyle(
                  fontSize: card * 0.6,
                  color: const Color(0xFF263238),
                ),
              ),
            ),
          ),
        );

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
            minimumSize: Size(0, unit * (compact ? 6 : 9)),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.symmetric(horizontal: unit * 2),
            backgroundColor: Colors.white24,
            foregroundColor: Colors.white,
          ),
        );

    final back = IconButton(
      tooltip: 'Zur Übersicht',
      iconSize: unit * 6,
      color: Colors.white70,
      onPressed: () => Navigator.of(context).pop(),
      icon: const Icon(Icons.arrow_back_rounded),
    );
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        _nameMode ? 'Mein Name' : 'Buchstabe ${level.upper}',
        style: TextStyle(
          fontSize: unit * 6,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );
    final edit = IconButton(
      tooltip: 'Namen ändern',
      iconSize: unit * 5,
      color: Colors.white70,
      onPressed: _changeName,
      icon: const Icon(Icons.edit_rounded),
    );
    // Fortschritt im aktuellen Schritt: ein Kreis je Feld bzw. Zeile.
    final progress = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _groupCount; i++)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: unit * 0.8),
            child: Icon(
              i < _groupsDone
                  ? Icons.check_circle
                  : Icons.radio_button_unchecked,
              color: i < _groupsDone ? _inkDone : Colors.white54,
              size: unit * (compact ? 5 : 6),
            ),
          ),
      ],
    );
    final message = Text(
      _message ??
          (_stepDone
              ? (_praise ?? 'Super!')
              : 'Fang beim dicken Punkt an und fahre die Punkte nach.'),
      textAlign: compact ? TextAlign.left : TextAlign.center,
      style: TextStyle(
        fontSize: unit * (compact ? 3.4 : 4),
        fontWeight: FontWeight.bold,
        color: _message != null
            ? const Color(0xFFFFAB91)
            : (_stepDone ? const Color(0xFFFFD54F) : Colors.white),
      ),
    );
    final clear = button(Icons.cleaning_services_rounded, 'Löschen', _clear);
    final listen = button(Icons.volume_up_rounded, 'Anhören', _announce);

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              back,
              SizedBox(width: unit),
              Expanded(child: title),
              SizedBox(width: unit * 2),
              if (_nameMode) ...[
                edit,
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: unit * 40),
                  child: nameCard(),
                ),
              ] else ...[
                stepCard(0, level.upper),
                SizedBox(width: unit * 2),
                stepCard(1, level.lower),
              ],
            ],
          ),
          Expanded(
            child: Row(
              children: [
                progress,
                SizedBox(width: unit * 2),
                Expanded(child: message),
              ],
            ),
          ),
          Row(
            children: [
              SizedBox(width: unit * 56.5, child: _buildPalette(unit)),
              SizedBox(width: unit * 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [clear, SizedBox(height: unit * 1.2), listen],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            back,
            SizedBox(width: unit),
            Expanded(child: title),
            if (_nameMode) edit,
          ],
        ),
        SizedBox(height: unit * 4),
        if (_nameMode)
          nameCard()
        else
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                stepCard(0, level.upper),
                SizedBox(width: unit * 3),
                stepCard(1, level.lower),
              ],
            ),
          ),
        SizedBox(height: unit * 4),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              progress,
              SizedBox(height: unit * 3),
              Flexible(child: message),
            ],
          ),
        ),
        _buildPalette(unit),
        SizedBox(height: unit * 3),
        Row(
          children: [
            Expanded(child: clear),
            SizedBox(width: unit * 2),
            Expanded(child: listen),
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
    final hasNext =
        !_nameMode && letterLevels.any((l) => l.number == level.number + 1);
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
                _nameMode
                    ? 'Super, $_name!'
                    : '${level.upper} und ${level.lower} geschafft!',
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
              if (_nameMode) button('Namen ändern', _changeName),
              button('Zur Übersicht', () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Schreibblatt: Lineatur, Spur, Punkte und Striche der Felder.
class _SheetPainter extends CustomPainter {
  _SheetPainter({
    required this.layout,
    required this.slots,
    required this.rowTops,
    required this.divider,
    required this.showChecks,
    required this.bestGroup,
    required this.version,
  });

  /// Lage innerhalb eines Buchstabenquadrats.
  final TraceLayout layout;
  final List<_Slot> slots;

  /// Oberkante der Buchstabenquadrate je Zeile (für die Lineatur).
  final List<double> rowTops;

  /// Trennlinie zwischen linken und rechten Feldern (2 × 2).
  final bool divider;

  /// Häkchen in geschafften Feldern.
  final bool showChecks;
  final int? bestGroup;
  final int version;

  static final Map<String, TextPainter> _cache = {};

  TextPainter _glyph(String letter, String family, Color color) =>
      _cache.putIfAbsent(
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
    for (final top in rowTops) {
      for (final y in [layout.capLine, layout.xLine, layout.descLine]) {
        canvas.drawLine(Offset(0, top + y), Offset(size.width, top + y), line);
      }
      canvas.drawLine(Offset(0, top + layout.baseline),
          Offset(size.width, top + layout.baseline), base);
    }
    if (divider) {
      canvas.drawLine(
        Offset(size.width / 2, size.height * 0.025),
        Offset(size.width / 2, size.height * 0.975),
        Paint()
          ..color = const Color(0x33795548)
          ..strokeWidth = size.width * 0.004,
      );
    }

    for (final slot in slots) {
      canvas.save();
      canvas.clipRect(slot.clip);
      if (slot.group == bestGroup) {
        canvas.drawRect(slot.cell, Paint()..color = const Color(0x33FFC107));
      } else if (slot.done) {
        canvas.drawRect(slot.cell, Paint()..color = const Color(0x1443A047));
        if (showChecks) {
          // Häkchen oben rechts im geschafften Feld.
          _paintIcon(canvas, Icons.check_circle, _inkDone, s * 0.13,
              slot.cell.topRight + Offset(-s * 0.17, s * 0.04));
        }
      }
      canvas.translate(slot.origin.dx, slot.origin.dy);
      layout.paintGlyph(canvas, _glyph(slot.letter, grundschrift, _track));
      layout.paintGlyph(canvas, _glyph(slot.letter, grundschriftPunkt, _dots));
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

    // Das Schönste: golden umrandet, mit Pokal.
    final best = [
      for (final slot in slots)
        if (slot.group == bestGroup) slot.cell,
    ];
    if (best.isNotEmpty) {
      final area = best.reduce((a, b) => a.expandToInclude(b));
      final m = min(area.height, s) * 0.02;
      canvas.drawRect(
        area.deflate(m),
        Paint()
          ..color = _gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = m * 1.25,
      );
      final trophy = min(area.height, s) * 0.18;
      _paintIcon(canvas, Icons.emoji_events, _gold, trophy,
          area.topRight + Offset(-trophy * 1.2, m * 1.5));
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
      old.slots != slots ||
      old.bestGroup != bestGroup ||
      old.layout.size != layout.size;
}

/// Karte „Mein Name“ in der Übersicht: beim ersten Mal den Namen abfragen,
/// danach direkt nachspuren. Der Stift ändert den Namen.
class TraceNameCard extends StatelessWidget {
  const TraceNameCard({
    super.key,
    required this.size,
    required this.progress,
    required this.sound,
  });

  final Size size;
  final TraceProgress progress;
  final SoundService sound;

  Future<String?> _ensureName(BuildContext context,
      {bool change = false}) async {
    final current = progress.name;
    if (current != null && !change) return current;
    final name = await askTraceName(context, initial: current);
    if (name != null) progress.name = name;
    return name;
  }

  Future<void> _open(BuildContext context) async {
    final name = await _ensureName(context);
    if (name == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TraceScreen(name: name, progress: progress, sound: sound),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = size.height / 100;
    final radius = BorderRadius.circular(u * 14);
    final name = progress.name;
    return Material(
      color: const Color(0xFFFFF8E7),
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => _open(context),
        child: SizedBox.fromSize(
          size: size,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(u * 10, u * 8, u * 10, u * 8),
                  child: Column(
                    children: [
                      Text(
                        'Mein Name',
                        style: TextStyle(
                          fontSize: u * 13,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF6D4C41),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: name == null
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.edit_rounded,
                                        size: u * 22, color: _ink),
                                    SizedBox(width: u * 4),
                                    Text(
                                      'Namen eingeben',
                                      style: TextStyle(
                                        fontSize: u * 14,
                                        fontWeight: FontWeight.bold,
                                        color: _ink,
                                      ),
                                    ),
                                  ],
                                )
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    name,
                                    style: grundschriftStyle(
                                      fontSize: u * 46,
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
              if (name != null)
                Positioned(
                  top: u * 4,
                  right: u * 4,
                  child: IconButton(
                    tooltip: 'Namen ändern',
                    iconSize: u * 16,
                    color: const Color(0xFF6D4C41),
                    onPressed: () => _ensureName(context, change: true),
                    icon: const Icon(Icons.edit_rounded),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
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
