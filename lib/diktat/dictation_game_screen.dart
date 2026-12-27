import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/sound_service.dart';
import 'dictation_lists_screen.dart';
import 'dictation_store.dart';
import 'school_keyboard.dart';

enum _Phase { typing, right, wrong }

/// Das Diktat: Wort hören, schreiben, prüfen.
class DictationGameScreen extends StatefulWidget {
  const DictationGameScreen({
    super.key,
    required this.list,
    required this.store,
    required this.sound,
    this.random,
  });

  final DictationList list;
  final DictationStore store;
  final SoundService sound;

  /// Für Tests: feste Reihenfolge.
  final Random? random;

  @override
  State<DictationGameScreen> createState() => _DictationGameScreenState();
}

class _DictationGameScreenState extends State<DictationGameScreen> {
  late DictationSession _session;
  String _typed = '';
  bool _shift = false;
  _Phase _phase = _Phase.typing;
  Timer? _timer;

  @visibleForTesting
  DictationWord? get currentForTest => _session.current;

  @override
  void initState() {
    super.initState();
    _session = DictationSession(widget.list, random: widget.random);
    _dictateSoon();
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.sound.stopSpeaking();
    super.dispose();
  }

  void _dictateSoon() {
    if (_session.current == null) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), _dictate);
  }

  void _dictate({bool slow = false}) {
    final word = _session.current;
    if (word == null) return;
    widget.sound.say(word.text, interrupt: true, slow: slow);
  }

  void _key(String c) {
    // Etwas mehr als das Wort lang ist, mindestens 40 Zeichen.
    final limit = max(40, (_session.current?.text.length ?? 0) + 10);
    if (_phase != _Phase.typing || _typed.length >= limit) return;
    setState(() {
      _typed += c;
      _shift = false;
    });
  }

  void _delete() {
    if (_phase != _Phase.typing || _typed.isEmpty) return;
    setState(() => _typed = _typed.substring(0, _typed.length - 1));
  }

  VoidCallback? get _done => switch (_phase) {
        _Phase.typing => _typed.trim().isEmpty ? null : _submit,
        _Phase.right => null,
        _Phase.wrong => _next,
      };

  void _submit() {
    final ok = _session.submit(_typed);
    widget.store.save();
    widget.sound.play(ok ? Sfx.correct : Sfx.wrong);
    setState(() => _phase = ok ? _Phase.right : _Phase.wrong);
    _timer?.cancel();
    if (ok) _timer = Timer(const Duration(milliseconds: 1300), _next);
  }

  void _next() {
    if (!mounted) return;
    setState(() {
      _session.next();
      _typed = '';
      _shift = false;
      _phase = _Phase.typing;
    });
    if (_session.current == null) {
      widget.sound.play(Sfx.levelDone);
    } else {
      _dictateSoon();
    }
  }

  void _restart() {
    widget.store.restart(widget.list);
    setState(() {
      _session = DictationSession(widget.list, random: widget.random);
      _typed = '';
      _phase = _Phase.typing;
    });
    _dictateSoon();
  }

  /// Auch eine angeschlossene Tastatur funktioniert.
  KeyEventResult _onHardwareKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent || _session.current == null) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _done?.call();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _delete();
      return KeyEventResult.handled;
    }
    final c = event.character;
    if (c == null || c.length != 1 || c.codeUnitAt(0) < 32) {
      return KeyEventResult.ignored;
    }
    _key(c);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: dictationBackground),
        child: SafeArea(
          child: Focus(
            autofocus: true,
            onKeyEvent: _onHardwareKey,
            child: ListenableBuilder(
              listenable: widget.sound,
              builder: (context, _) => LayoutBuilder(
                builder: (context, c) => _layout(c.maxWidth, c.maxHeight),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(double w, double h) {
    final unit = min(w, h) / 100;
    final pad = unit * 2;
    final word = _session.current;
    final keyboardW = min(w - 2 * pad, h * 1.35);
    final keyboardH = min(h * 0.48, keyboardW / 11 * 1.3 * 4);
    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          _header(unit),
          SizedBox(height: pad),
          if (word == null)
            Expanded(child: _finished(unit))
          else ...[
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: unit * 125,
                    maxHeight: unit * 50,
                  ),
                  child: Row(
                    children: [
                      _speakers(unit),
                      SizedBox(width: pad),
                      Expanded(child: _paper(unit, word)),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: pad),
            SchoolKeyboard(
              width: keyboardW,
              height: keyboardH,
              shift: _shift,
              enabled: _phase == _Phase.typing,
              extraKeys: SchoolKeyboard.extrasFor(
                  widget.list.words.map((w) => w.text)),
              doneLabel: _phase == _Phase.wrong ? 'Weiter' : 'Fertig',
              onKey: _key,
              onShift: () => setState(() => _shift = !_shift),
              onDelete: _delete,
              onDone: _done,
            ),
          ],
        ],
      ),
    );
  }

  Widget _header(double unit) {
    final total = widget.list.words.length;
    final done = widget.list.doneCount;
    return Row(
      children: [
        IconButton(
          tooltip: 'Zur Übersicht',
          iconSize: unit * 6.5,
          color: Colors.white70,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        SizedBox(width: unit * 2),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(unit * 2),
            child: LinearProgressIndicator(
              value: done / total,
              minHeight: unit * 3,
              backgroundColor: Colors.white24,
              color: const Color(0xFF9CCC65),
            ),
          ),
        ),
        SizedBox(width: unit * 3),
        Text(
          '$done von $total',
          style: TextStyle(
            fontSize: unit * 4.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        SizedBox(width: unit * 2),
      ],
    );
  }

  Widget _speakers(double unit) {
    Widget button(String tooltip, IconData icon, double size, Color color,
            VoidCallback onTap) =>
        Padding(
          padding: EdgeInsets.all(unit),
          child: IconButton.filled(
            tooltip: tooltip,
            iconSize: size,
            onPressed: onTap,
            style: IconButton.styleFrom(
              backgroundColor: color,
              foregroundColor: inkColor,
            ),
            icon: Icon(icon),
          ),
        );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: widget.sound.muted
            ? [
                button('Ton einschalten', Icons.volume_off_rounded, unit * 11,
                    const Color(0xFFFF8A65), () {
                  widget.sound.muted = false;
                  _dictate();
                }),
                Text(
                  'Ton ist aus',
                  style: TextStyle(fontSize: unit * 3.4, color: Colors.white),
                ),
              ]
            : [
                button('Nochmal hören', Icons.volume_up_rounded, unit * 11,
                    const Color(0xFFFFB74D), _dictate),
                TextButton(
                  onPressed: () => _dictate(slow: true),
                  child: Text(
                    'langsam',
                    style: TextStyle(fontSize: unit * 3.6, color: Colors.white),
                  ),
                ),
              ],
      ),
    );
  }

  /// Das Heftblatt mit dem Geschriebenen; nach einem Fehler darunter das
  /// richtige Wort.
  Widget _paper(double unit, DictationWord word) {
    final base = TextStyle(
      fontFamily: schoolFont,
      fontSize: unit * 14,
      height: 1.2,
      color: inkColor,
    );
    const red = Color(0xFFD32F2F);
    const green = Color(0xFF2E7D32);

    /// Hebt die Buchstaben hervor, die nicht zusammenpassen.
    Widget compare(String text, String other, Color color, Color mark) {
      final same = matchingLetters(text, other);
      return Text.rich(
        TextSpan(children: [
          for (var i = 0; i < text.length; i++)
            TextSpan(
              text: text[i],
              style: same[i]
                  ? TextStyle(color: color)
                  : TextStyle(
                      color: mark,
                      backgroundColor: mark.withValues(alpha: 0.18),
                    ),
            ),
        ]),
        style: base,
      );
    }

    Widget line(Widget child) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            constraints: BoxConstraints(minWidth: unit * 60),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFF90CAF9), width: 2),
              ),
            ),
            child: child,
          ),
        );

    final typed = _typed.trim();
    final caseOnly = typed.toLowerCase() == word.text.toLowerCase();
    return Container(
      padding: EdgeInsets.all(unit * 3),
      decoration: BoxDecoration(
        color: paperColor,
        borderRadius: BorderRadius.circular(unit * 3),
        border: Border.all(
          width: unit * 0.8,
          color: switch (_phase) {
            _Phase.typing => Colors.transparent,
            _Phase.right => const Color(0xFF66BB6A),
            _Phase.wrong => const Color(0xFFFFB74D),
          },
        ),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_phase == _Phase.wrong) ...[
                Text(
                  caseOnly ? 'Achte auf groß und klein!' : 'Schau genau hin:',
                  style: TextStyle(fontSize: unit * 4, color: inkColor),
                ),
                line(compare(typed, word.text, Colors.blueGrey, red)),
                SizedBox(height: unit),
                line(compare(word.text, typed, inkColor, green)),
              ] else
                line(Text(
                  _phase == _Phase.typing ? '$_typed|' : _typed,
                  style: base.copyWith(
                      color: _phase == _Phase.right ? green : inkColor),
                )),
              SizedBox(height: unit * 3),
              // Ein Punkt für jedes Mal, das noch richtig sein muss.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < word.needed; i++)
                    Icon(
                      i < word.right
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: unit * 6,
                      color: i < word.right
                          ? const Color(0xFF66BB6A)
                          : Colors.blueGrey.shade200,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _finished(double unit) {
    final tricky = widget.list.words.where((w) => w.wrong > 0).toList()
      ..sort((a, b) => b.wrong.compareTo(a.wrong));
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: unit * 94,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (context, t, child) =>
                    Transform.scale(scale: t, child: child),
                child: Icon(Icons.star_rounded,
                    size: unit * 26, color: Colors.amber),
              ),
              Text(
                'Geschafft!',
                style: TextStyle(
                  fontSize: unit * 8,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Du kannst alle ${wordCount(widget.list.words.length)}.',
                style: TextStyle(fontSize: unit * 4, color: Colors.white),
              ),
              if (tricky.isNotEmpty) ...[
                SizedBox(height: unit * 3),
                Text(
                  'Knifflig waren:',
                  style: TextStyle(fontSize: unit * 3.4, color: Colors.white70),
                ),
                Text(
                  tricky.take(5).map((w) => w.text).join(', '),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: schoolFont,
                    fontSize: unit * 6,
                    color: const Color(0xFFFFE082),
                  ),
                ),
              ],
              SizedBox(height: unit * 5),
              Wrap(
                spacing: unit * 3,
                runSpacing: unit * 2,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Zur Übersicht',
                        style: TextStyle(fontSize: unit * 4)),
                  ),
                  OutlinedButton(
                    onPressed: _restart,
                    style:
                        OutlinedButton.styleFrom(foregroundColor: Colors.white),
                    child: Text('Nochmal üben',
                        style: TextStyle(fontSize: unit * 4)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
