import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import 'bot_model.dart';
import 'bot_stage.dart';
import 'command_widgets.dart';
import 'putzbot_levels.dart';
import 'putzbot_progress.dart';
import 'tutor.dart';

const putzbotBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF8FD3EE), Color(0xFFD9F1D0)],
);

/// Kleines Feld für die Karte im Hauptmenü.
final putzbotArtBoard = BotBoard.parse(
  heights: ['12', '11'],
  trash: ['.b', 'c.'],
);

/// Bild für die Karte im Hauptmenü.
class PutzbotArt extends StatelessWidget {
  const PutzbotArt({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: putzbotBackground),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: BotStill(board: putzbotArtBoard),
      ),
    );
  }
}

/// Ein Putzbot-Level spielen: Fernsteuerung (jeder Knopf wirkt sofort)
/// oder Programm (erst planen, dann mit Start abspielen).
class PutzbotGameScreen extends StatefulWidget {
  const PutzbotGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
  });

  final PutzLevel level;
  final PutzbotProgress progress;
  final SoundService sound;

  @override
  State<PutzbotGameScreen> createState() => _PutzbotGameScreenState();
}

class _PutzbotGameScreenState extends State<PutzbotGameScreen>
    with TickerProviderStateMixin {
  PutzLevel get _level => widget.level;
  bool get _remote => _level.mode == PutzMode.remote;
  int get _capacity => _level.capacity;

  late final BotStageController _stage =
      BotStageController(vsync: this, board: _level.board);

  /// Programm-Modus: das Programm. Fernsteuerung: alle gedrückten Knöpfe.
  final List<BotCommand> _program = [];

  /// Nur für Tests.
  @visibleForTesting
  BotStageController get stageForTest => _stage;
  bool _running = false;
  int? _active;
  int _runId = 0;

  /// Fernsteuerung: so viele Knöpfe dürfen auf einmal warten.
  static const _maxQueue = 6;

  /// Fernsteuerung: Knöpfe, die noch ausgeführt werden müssen.
  final List<BotCommand> _queue = [];

  /// Level geschafft: Sterne (zeigt das Ergebnis an), sonst null.
  int? _result;
  bool _won = false;

  /// Was Putzbot gerade erklärt (Level-Text oder ein Hinweis).
  late List<String> _tutorLines = _level.tutor;

  /// Welche Erklärung gerade in der Sprechblase steht.
  int _tutorStep = 0;

  bool get _hasTutor => _tutorLines.isNotEmpty;

  /// Sprechblase offen? Sonst ist der Tutor ein Knopf an der Seite.
  bool _tutorOpen = true;

  /// Zählt hoch, wenn die Erklärung neu beginnt (bricht die alte ab).
  int _tutorRun = 0;
  Timer? _tutorTimer;

  /// So lange bleibt die Blase nach dem letzten Satz noch offen.
  static const tutorLinger = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    if (_hasTutor) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tutorFrom(0));
    }
  }

  /// Wartet [d]; der Timer wird beim Schließen des Bildschirms gestoppt.
  Future<void> _tutorWait(Duration d) {
    final done = Completer<void>();
    _tutorTimer?.cancel();
    _tutorTimer = Timer(d, done.complete);
    return done.future;
  }

  /// Liest ab Satz [step] alles nacheinander vor und fährt danach zur
  /// Seite.
  Future<void> _tutorFrom(int step) async {
    if (!mounted || !_hasTutor) return;
    final run = ++_tutorRun;
    final lines = _tutorLines;
    setState(() {
      _tutorOpen = true;
      _tutorStep = step;
    });
    for (var i = step; i < lines.length; i++) {
      if (i != _tutorStep) setState(() => _tutorStep = i);
      final text = lines[i];
      final spoken = await widget.sound.sayAndWait(text);
      if (!mounted || run != _tutorRun) return;
      // Ohne Stimme Zeit zum Lesen lassen, sonst kurze Pause.
      await _tutorWait(spoken
          ? const Duration(milliseconds: 700)
          : SoundService.readingTime(text));
      if (!mounted || run != _tutorRun) return;
    }
    await _tutorWait(tutorLinger);
    if (!mounted || run != _tutorRun) return;
    setState(() => _tutorOpen = false);
  }

  /// Tutor zurückholen: erklärt das Level nochmal von vorn.
  void _tutorShow() {
    _tutorLines = _level.tutor;
    _tutorFrom(0);
  }

  /// Putzbot sagt einen kurzen Hinweis.
  void _hint(String text) {
    _tutorLines = [text];
    _tutorFrom(0);
  }

  Widget _tutorPanel(double unit, {required bool vertical}) => TutorPanel(
        text: _tutorLines[_tutorStep],
        step: _tutorStep,
        steps: _tutorLines.length,
        unit: unit,
        vertical: vertical,
        onRepeat: () => _tutorFrom(_tutorStep),
        onNext: _tutorStep < _tutorLines.length - 1
            ? () => _tutorFrom(_tutorStep + 1)
            : null,
      );

  static const _tutorMove = Duration(milliseconds: 500);

  @override
  void dispose() {
    _tutorRun++;
    _tutorTimer?.cancel();
    widget.sound.stopSpeaking();
    _runId++;
    _stage.dispose();
    super.dispose();
  }

  void _add(BotCommand c) {
    if (_won) return;
    if (_remote) {
      _press(c);
      return;
    }
    if (_program.length >= _capacity) return;
    setState(() => _program.add(c));
  }

  /// Fernsteuerung: Knopf sofort ausführen (schnell hintereinander
  /// gedrückte Knöpfe warten kurz in einer Schlange).
  Future<void> _press(BotCommand c) async {
    if (_queue.length >= _maxQueue) return;
    setState(() {
      _queue.add(c);
      _program.add(c);
    });
    if (_running) return;
    final id = ++_runId;
    setState(() => _running = true);
    var index = _program.length - _queue.length;
    while (_queue.isNotEmpty) {
      if (id != _runId || !mounted) return;
      setState(() => _active = index);
      await _perform(_queue.first);
      if (id != _runId || !mounted) return;
      _queue.removeAt(0);
      index++;
      if (_stage.world.clean) {
        _queue.clear();
        setState(() {
          _running = false;
          _active = null;
        });
        await _win(_program.length);
        return;
      }
    }
    setState(() {
      _running = false;
      _active = null;
    });
  }

  /// Einen Befehl ausführen, mit Geräusch beim Saugen.
  Future<void> _perform(BotCommand c) {
    if (c == BotCommand.suck) {
      final pose = _stage.world.pose;
      final full = _stage.world.trash.containsKey((pose.x, pose.y));
      widget.sound.play(full ? Sfx.suck : Sfx.suckEmpty);
    }
    return _stage.perform(c);
  }

  /// Level geschafft: jubeln, Sterne speichern und anzeigen.
  Future<void> _win(int used) async {
    final id = _runId;
    final stars = _level.starsFor(used);
    setState(() => _won = true);
    widget.progress.complete(_level, stars);
    widget.sound.play(Sfx.levelDone);
    await _stage.cheer();
    if (!mounted || id != _runId || !_won) return;
    setState(() => _result = stars);
    for (var i = 0; i < stars; i++) {
      Timer(Duration(milliseconds: 300 + 250 * i),
          () => mounted ? widget.sound.play(Sfx.star) : null);
    }
  }

  void _remove(int i) {
    if (_running) return;
    setState(() => _program.removeAt(i));
  }

  /// Anhalten: Das Programm stoppt nach dem laufenden Befehl, der Roboter
  /// bleibt stehen.
  void _stop() {
    _runId++;
    _queue.clear();
    setState(() {
      _running = false;
      _active = null;
    });
  }

  /// Zurücksetzen: Programm anhalten, Roboter hüpft zum Start, der Müll
  /// liegt wieder da.
  Future<void> _resetBoard() async {
    if (_running) _stop();
    _runId++;
    final id = _runId;
    setState(() {
      _won = false;
      _result = null;
      // Bei der Fernsteuerung beginnt die Zählung von vorn.
      if (_remote) _program.clear();
    });
    await _stage.returnToStart();
    if (mounted && id == _runId) setState(() {});
  }

  /// Programm löschen und zurück zum Start.
  void _clearProgram() {
    setState(_program.clear);
    _resetBoard();
  }

  Future<void> _toggleRun() async {
    if (_running) {
      _stop();
      return;
    }
    final id = ++_runId;
    setState(() => _running = true);
    if (!_stage.atStart) {
      await _stage.returnToStart();
      if (id != _runId || !mounted) return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
    for (var i = 0; i < _program.length; i++) {
      if (id != _runId || !mounted) return;
      setState(() => _active = i);
      await _perform(_program[i]);
      await Future<void>.delayed(const Duration(milliseconds: 90));
    }
    if (id != _runId || !mounted) return;
    setState(() {
      _active = null;
      _running = false;
    });
    if (_stage.world.clean) {
      await _win(_program.length);
    } else {
      widget.sound.play(Sfx.wrong);
      _hint('Hmm, da liegt noch Müll. Schau genau hin, wo ich stehen '
          'geblieben bin, und probier es nochmal!');
    }
  }

  /// Nochmal spielen: zurück zum Start, das Programm bleibt.
  void _again() => _resetBoard();

  void _next() {
    final next = nextPutzLevel(_level);
    if (next == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PutzbotGameScreen(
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
        decoration: const BoxDecoration(gradient: putzbotBackground),
        child: SafeArea(
          child: Stack(
            children: [
              LayoutBuilder(builder: _buildLayout),
              if (_result != null)
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, c) => _resultCard(
                      context,
                      min(c.maxWidth, c.maxHeight),
                      portrait: c.maxHeight > c.maxWidth,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BuildContext context, BoxConstraints c) {
    final w = c.maxWidth;
    final h = c.maxHeight;
    return h > w ? _portrait(context, w, h) : _landscape(context, w, h);
  }

  Widget _backButton(BuildContext context, double unit) => IconButton(
        tooltip: 'Zurück',
        iconSize: unit * 7,
        color: const Color(0xFF2E5D6B),
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      );

  Widget _title(double unit) => Text(
        'Level ${_level.world}.${_level.number}',
        style: TextStyle(
          fontSize: unit * 6.5,
          fontWeight: FontWeight.w900,
          color: const Color(0xFF2E5D6B),
        ),
      );

  Widget _runButton(double size) => _remote
      ? const SizedBox.shrink()
      : RunButton(
          running: _running,
          size: size,
          onTap: (_program.isEmpty || _won) && !_running ? null : _toggleRun,
        );

  Widget _palette(double size) => CommandPalette(
        commands: _level.commands,
        size: size,
        enabled: !_won &&
            (_remote ? _queue.length < _maxQueue : !_running) &&
            (_remote || _program.length < _capacity),
        onTap: _add,
      );

  Widget _programPanel(double slotSize, {Widget? trailing}) {
    if (!_remote) {
      return ProgramPanel(
        title: 'Programm',
        program: _program,
        capacity: _capacity,
        slotSize: slotSize,
        activeIndex: _active,
        onRemove: _running || _won ? null : _remove,
        trailing: trailing,
      );
    }
    // Fernsteuerung: die zuletzt gedrückten Knöpfe, ohne Löschen.
    final skip = max(0, _program.length - _capacity);
    final active = _active;
    return ProgramPanel(
      title: 'Gedrückt: ${_program.length}',
      program: _program.sublist(skip),
      capacity: _capacity,
      slotSize: slotSize,
      activeIndex: active == null ? null : active - skip,
    );
  }

  /// Höhe des Programmfelds in Platz-Größen (Titel, Ränder, Reihen).
  double get _panelRows {
    final rows = (_capacity / 4).ceil();
    return 0.84 + 1.14 * rows;
  }

  VoidCallback? get _clear =>
      _program.isEmpty || _remote ? null : _clearProgram;

  Widget _resetButton(double size) => ToolButton(
        icon: Icons.replay_rounded,
        color: const Color(0xFF42A5F5),
        size: size,
        tooltip: 'Zurück zum Start',
        onTap: _stage.atStart && !_running && _program.isEmpty
            ? null
            : _resetBoard,
      );

  /// Ergebnis nach dem Level: Sterne und wie es weitergeht.
  Widget _resultCard(BuildContext context, double side,
      {required bool portrait}) {
    final unit = side / 100;
    final stars = _result ?? 0;
    final next = nextPutzLevel(_level);
    final used = _program.length;
    final what = _remote ? 'Knöpfen' : 'Befehlen';
    Widget button(String label, IconData icon, VoidCallback? onTap,
            {bool primary = false}) =>
        Padding(
          padding: EdgeInsets.only(top: unit * 1.5),
          child: SizedBox(
            width: unit * 48,
            height: unit * 9,
            child: primary
                ? FilledButton.icon(
                    onPressed: onTap,
                    icon: Icon(icon, size: unit * 4.5),
                    label: Text(label, style: TextStyle(fontSize: unit * 3.6)),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF43A047),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: onTap,
                    icon: Icon(icon, size: unit * 4.5),
                    label: Text(label, style: TextStyle(fontSize: unit * 3.6)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF2E5D6B),
                      side:
                          const BorderSide(color: Color(0xFF9ED3C8), width: 2),
                    ),
                  ),
          ),
        );
    // Die Karte lässt das Spielfeld frei, damit man die Feier sieht:
    // quer rechts über dem Programm, hochkant unten.
    return Align(
      alignment: portrait ? Alignment.bottomCenter : Alignment.centerRight,
      child: Padding(
        padding: EdgeInsets.all(unit * 3),
        child: Container(
          padding: EdgeInsets.all(unit * 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(unit * 5),
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), blurRadius: 20),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Park sauber!',
                style: TextStyle(
                  fontSize: unit * 7,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF2E7D6B),
                ),
              ),
              SizedBox(height: unit * 1.5),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: 500 + 250 * i),
                      curve: Curves.elasticOut,
                      builder: (context, t, child) =>
                          Transform.scale(scale: t, child: child),
                      child: Icon(
                        i < stars
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: const Color(0xFFFFC107),
                        size: unit * 14,
                      ),
                    ),
                ],
              ),
              Text(
                'Mit $used $what geschafft.',
                style: TextStyle(
                  fontSize: unit * 3.6,
                  color: const Color(0xFF2E5D6B),
                ),
              ),
              if (stars < 3)
                Text(
                  'Schaffst du es auch mit ${_level.par}?',
                  style: TextStyle(
                    fontSize: unit * 3.6,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF2E5D6B),
                  ),
                ),
              SizedBox(height: unit * 2),
              if (next != null)
                button('Nächstes Level', Icons.arrow_forward_rounded, _next,
                    primary: true),
              button('Nochmal', Icons.replay_rounded, _again,
                  primary: next == null),
              button('Zur Übersicht', Icons.grid_view_rounded,
                  () => Navigator.of(context).maybePop()),
            ],
          ),
        ),
      ),
    );
  }

  /// Querformat (iPad): Spielfeld links, Start und Programm rechts.
  Widget _landscape(BuildContext context, double w, double h) {
    final unit = min(w, h) / 100;
    final pad = unit * 3;

    return Padding(
      padding: EdgeInsets.all(pad),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    _backButton(context, unit),
                    SizedBox(width: unit * 2),
                    _title(unit),
                    SizedBox(width: unit * 3),
                    Flexible(
                      child: Text(
                        _level.title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: unit * 3.2,
                          color: const Color(0xFF2E5D6B),
                        ),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: Row(
                    children: [
                      if (_hasTutor)
                        AnimatedContainer(
                          duration: _tutorMove,
                          curve: Curves.easeInOutCubic,
                          width: _tutorOpen ? unit * 30 : unit * 15,
                          child: AnimatedSwitcher(
                            duration: _tutorMove,
                            transitionBuilder: tutorSlide,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                ...previous,
                                if (current != null) current
                              ],
                            ),
                            child: _tutorOpen
                                // Bei langem Text lieber verkleinern als
                                // abschneiden.
                                ? FittedBox(
                                    key: const ValueKey('open'),
                                    fit: BoxFit.scaleDown,
                                    child: SizedBox(
                                      width: unit * 30,
                                      child: _tutorPanel(unit, vertical: true),
                                    ),
                                  )
                                : Align(
                                    key: const ValueKey('closed'),
                                    alignment: Alignment.bottomLeft,
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        left: unit * 1,
                                        bottom: unit * 4,
                                      ),
                                      child: TutorButton(
                                        size: unit * 12,
                                        onTap: _tutorShow,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      Expanded(child: BotStage(controller: _stage)),
                    ],
                  ),
                ),
                SizedBox(height: unit * 2),
                _palette(unit * 12),
              ],
            ),
          ),
          SizedBox(width: pad),
          Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _resetButton(unit * 14),
                  SizedBox(width: unit * 3),
                  _runButton(unit * 14),
                ],
              ),
              SizedBox(height: unit * 4),
              _programPanel(min(unit * 9.5, unit * 58 / _panelRows)),
              SizedBox(height: unit * 3),
              if (!_remote)
                TextButton.icon(
                  onPressed: _clear,
                  icon: Icon(Icons.delete_outline_rounded, size: unit * 5),
                  label: Text('Leeren', style: TextStyle(fontSize: unit * 3.6)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Hochformat (iPhone, iPad hochkant): Spielfeld oben, darunter links
  /// die Befehle und rechts das Programm.
  Widget _portrait(BuildContext context, double w, double h) {
    final unit = w / 100;
    final pad = unit * 3;
    // Befehle in zwei Spalten, das Programm mit vier Plätzen pro Zeile
    // füllt den Rest der Breite.
    final paletteSize = unit * 14;
    final paletteWidth = paletteSize * 2.22;
    // Breite für vier Plätze pro Reihe, bei langen Programmen höchstens
    // ein gutes Drittel der Höhe.
    final slotSize = min(
      (w - 2 * pad - paletteWidth - pad - 2) / 4.92,
      h * 0.36 / _panelRows,
    );

    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          Row(
            children: [
              _backButton(context, unit),
              SizedBox(width: unit * 1),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _title(unit),
                ),
              ),
              SizedBox(width: unit * 2),
              if (_hasTutor)
                AnimatedSwitcher(
                  duration: _tutorMove,
                  transitionBuilder: (child, a) =>
                      ScaleTransition(scale: a, child: child),
                  child: _tutorOpen
                      ? const SizedBox.shrink()
                      : TutorButton(size: unit * 10, onTap: _tutorShow),
                ),
              const Spacer(),
              _resetButton(unit * 11),
              SizedBox(width: unit * 2.5),
              _runButton(unit * 11),
            ],
          ),
          if (_hasTutor)
            AnimatedSize(
              duration: _tutorMove,
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: _tutorMove,
                transitionBuilder: tutorSlide,
                child: _tutorOpen
                    ? Padding(
                        key: const ValueKey('open'),
                        padding: EdgeInsets.only(top: unit * 1),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: h * 0.24),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: SizedBox(
                              width: w - 2 * pad,
                              child: _tutorPanel(unit * 0.9, vertical: false),
                            ),
                          ),
                        ),
                      )
                    : const SizedBox(
                        key: ValueKey('closed'),
                        width: double.infinity,
                      ),
              ),
            ),
          Expanded(child: BotStage(controller: _stage)),
          SizedBox(height: unit * 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: paletteWidth,
                child: _palette(paletteSize),
              ),
              SizedBox(width: pad),
              _programPanel(
                slotSize,
                trailing: _remote
                    ? null
                    : IconButton(
                        tooltip: 'Leeren',
                        onPressed: _clear,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        iconSize: slotSize * 0.38,
                        color: const Color(0xFF8D6E63),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
