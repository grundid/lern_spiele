import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../buchstaben/letter_levels.dart';
import '../logic/level_progress.dart';
import '../silben/card_level_screen.dart';
import '../silben/memory_card.dart';
import '../silben/round_screen.dart';
import '../widgets/audio_toggles.dart';
import 'type_game.dart';
import 'typewriter.dart';

/// Auswahl: drei Stufen und das freie Blatt.
class TypeLevelScreen extends StatelessWidget {
  const TypeLevelScreen({
    super.key,
    required this.progress,
    required this.sound,
  });

  final LevelProgress progress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) => CardLevelScreen(
        title: 'Silbenschreibmaschine',
        progress: progress,
        sound: sound,
        pictures: const ['👵', '🦕', '🚗'],
        open: (level) =>
            TypeScreen(level: level, progress: progress, sound: sound),
        extra: (
          label: 'Freies Blatt',
          icon: Icons.edit_note_rounded,
          open: () => FreeTypeScreen(sound: sound),
        ),
      );
}

/// Silbenschreibmaschine: Das Kind hört ein Wort und sucht die Silben auf
/// der Tastatur.
class TypeScreen extends RoundScreen {
  const TypeScreen({
    super.key,
    required super.level,
    required this.progress,
    required super.sound,
    super.seed,
  });

  final LevelProgress progress;

  @override
  State<TypeScreen> createState() => _TypeScreenState();
}

class _TypeScreenState extends RoundScreenState<TypeScreen> {
  late TypeGame _game;
  String? _wrong;

  @override
  void reset() {
    _game = TypeGame(widget.level, seed: widget.seed);
    _wrong = null;
  }

  @override
  void onReady() => widget.sound.say(_game.word.text, interrupt: true);

  @override
  String get hint => 'Hör das Wort und schreib es mit den Silbentasten!';
  @override
  String get title => 'Blatt ${widget.level}';
  @override
  IconData get icon => Icons.keyboard_rounded;
  @override
  int get levelCount => typeWords.length;
  @override
  Widget screenFor(int level) =>
      TypeScreen(level: level, progress: widget.progress, sound: widget.sound);
  @override
  void save() => widget.progress.completeLevel(widget.level, stars);
  @override
  int get done => _game.done;
  @override
  int get total => _game.total;
  @override
  int get stars => _game.stars;
  @override
  String get praise => 'Das Blatt ist fertig!';
  @override
  String get summary => switch (_game.mistakes) {
        0 => '${_game.total} Wörter ohne Fehler',
        1 => '${_game.total} Wörter mit 1 Fehler',
        final n => '${_game.total} Wörter mit $n Fehlern',
      };

  Future<void> _onKey(String syllable) async {
    if (_game.solved) return;
    turn++;
    final right = _game.press(syllable);
    setState(() => _wrong = right ? null : syllable);
    if (right) widget.sound.play(Sfx.typeKey);
    if (_game.isFinished) save();
    if (!await speak(syllable) || !_game.solved) return;
    widget.sound.play(Sfx.typeBell);
    if (!await speak(_game.word.text)) return;
    // Am Ende bleibt Zeit, das ganze Blatt anzusehen.
    if (_game.isFinished) {
      return after(const Duration(milliseconds: 1800), finish);
    }
    after(const Duration(milliseconds: 500), () {
      setState(() {
        turn++;
        _game.next();
      });
      onReady();
    });
  }

  @override
  Widget buildBoard(BuildContext context, BoxConstraints c) {
    final word = _game.word;
    return Typewriter(
      keys: keysFor(widget.level),
      onKey: _onKey,
      help: _game.help,
      wrong: _wrong,
      wrongCount: _game.mistakes,
      showAll: _game.isFinished,
      lines: [
        for (final w in _game.words.take(_game.round))
          TypedLine(w.parts, emoji: w.emoji),
        TypedLine(
          word.parts.take(_game.typed).toList(),
          emoji: _game.solved ? word.emoji : null,
          cursor: !_game.solved,
        ),
      ],
      side: (size) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!_game.solved) onReady();
        },
        child: SizedBox.square(
          dimension: size,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                if (word.emoji case final e?)
                  Text(e, style: TextStyle(fontSize: size * 0.5, height: 1.2)),
                // Ohne Ton steht das Wort zum Abschreiben da.
                if (widget.sound.muted)
                  Text(word.text,
                      style: grundschriftStyle(
                          fontSize: size * 0.3, color: Colors.white))
                else
                  Icon(Icons.volume_up_rounded,
                      semanticLabel: 'Wort anhören',
                      size: size * (word.emoji == null ? 0.6 : 0.34),
                      color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Freies Blatt: Das Kind tippt, was es will, und die Maschine liest es vor.
class FreeTypeScreen extends StatefulWidget {
  const FreeTypeScreen({super.key, required this.sound});

  final SoundService sound;

  @override
  State<FreeTypeScreen> createState() => _FreeTypeScreenState();
}

class _FreeTypeScreenState extends State<FreeTypeScreen> {
  /// Längere Wörter werden auf dem Papier zu klein.
  static const _maxSyllables = 6;

  final List<TypedLine> _lines = [];
  final List<String> _current = [];

  @override
  void initState() {
    super.initState();
    widget.sound.say('Schreib, was du willst!', interrupt: true);
  }

  @override
  void dispose() {
    widget.sound.stopSpeaking();
    super.dispose();
  }

  /// Am Wortanfang groß, bekannte Wörter wie gewohnt („lila“).
  List<String> get _parts =>
      wordOf(_current)?.parts ??
      [
        for (final (i, s) in _current.indexed)
          i == 0 ? s[0].toUpperCase() + s.substring(1) : s,
      ];

  void _onKey(String syllable) {
    if (_current.length == _maxSyllables) return _finishWord();
    widget.sound.play(Sfx.typeKey);
    widget.sound.say(syllable, interrupt: true);
    setState(() => _current.add(syllable));
  }

  void _finishWord() {
    if (_current.isEmpty) return;
    final parts = _parts;
    widget.sound.play(Sfx.typeBell);
    widget.sound.say(parts.join(), interrupt: true);
    setState(() {
      _lines.add(TypedLine(parts, emoji: wordOf(_current)?.emoji));
      _current.clear();
    });
  }

  void _delete() {
    if (_current.isEmpty) return;
    setState(_current.removeLast);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: syllableBackground),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            final unit = c.biggest.shortestSide / 100;
            return Padding(
              padding: EdgeInsets.all(unit * 3),
              child: Column(
                children: [
                  _header(unit),
                  SizedBox(height: unit * 2),
                  Expanded(
                    child: Typewriter(
                      keys: keysFor(typeKeyRows.length),
                      onKey: _onKey,
                      lines: [..._lines, TypedLine(_parts, cursor: true)],
                      side: _buttons,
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

  Widget _header(double unit) => Row(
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
                'Freies Blatt',
                style: TextStyle(
                  fontSize: unit * 5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Neues Blatt',
            iconSize: unit * 6,
            color: Colors.white70,
            onPressed: _lines.isEmpty && _current.isEmpty
                ? null
                : () => setState(() {
                      _lines.clear();
                      _current.clear();
                    }),
            icon: const Icon(Icons.note_add_rounded),
          ),
          AudioToggles(sound: widget.sound, size: unit * 6),
        ],
      );

  Widget _buttons(double size) {
    Widget button(String label, IconData icon, Color color, VoidCallback onTap,
            double side) =>
        Tooltip(
          message: label,
          child: Material(
            color: _current.isEmpty ? Colors.white24 : color,
            borderRadius: BorderRadius.circular(side * 0.25),
            child: InkWell(
              borderRadius: BorderRadius.circular(side * 0.25),
              onTap: _current.isEmpty ? null : onTap,
              child: SizedBox.square(
                dimension: side,
                child: Icon(icon, size: side * 0.65, color: Colors.white),
              ),
            ),
          ),
        );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: size * 0.08,
      children: [
        button('Wort vorlesen', Icons.volume_up_rounded,
            const Color(0xFF43A047), _finishWord, size * 0.54),
        button('Silbe löschen', Icons.backspace_rounded,
            const Color(0xFFE57373), _delete, size * 0.36),
      ],
    );
  }
}
