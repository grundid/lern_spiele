import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../buchstaben/letter_levels.dart';
import 'memory_card.dart';
import 'syllable_levels.dart';
import 'syllable_screen.dart';
import 'word_games.dart';

const _paper = Color(0xFFFFF8E7);
const _ink = Color(0xFF263238);
const _wrong = Color(0xFFFFCDD2);

/// Die Silben eines Wortes abwechselnd blau und rot, wie in vielen Fibeln.
const _syllableColors = [Color(0xFF1565C0), Color(0xFFC62828)];

/// Gemeinsamer Ablauf der beiden Wortspiele.
abstract class _WordState<T extends SyllableScreen>
    extends SyllableScreenState<T> {
  WordGame get game;

  @override
  int get done => game.done;
  @override
  int get total => game.total;
  @override
  int get stars => game.stars;
  @override
  String get summary => switch (game.mistakes) {
        0 => '${game.total} Wörter ohne Fehler',
        1 => '${game.total} Wörter mit 1 Fehler',
        final n => '${game.total} Wörter mit $n Fehlern',
      };

  /// Das Wort ist gelöst: vorlesen, dann weiter.
  Future<void> solved() async {
    widget.sound.play(Sfx.correct);
    if (!await speak(game.word.text)) return;
    after(const Duration(milliseconds: 600), () {
      if (game.isFinished) return finish();
      setState(() {
        turn++;
        game.next();
      });
      onReady();
    });
  }
}

BoxDecoration _box(double size, Color color, Color border) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(size * 0.16),
      border: Border.all(color: border, width: size * 0.045),
    );

/// Wörter bauen: Das Wort wird vorgelesen, das Kind setzt es aus Silben
/// zusammen.
class BuildScreen extends SyllableScreen {
  const BuildScreen({
    super.key,
    required super.level,
    required super.progress,
    required super.sound,
    super.seed,
  });

  @override
  State<BuildScreen> createState() => _BuildScreenState();
}

class _BuildScreenState extends _WordState<BuildScreen> {
  @override
  late BuildGame game;
  int? _wrongTile;

  @override
  void reset() {
    game = BuildGame(level.stage, seed: widget.seed);
    _wrongTile = null;
  }

  @override
  void onReady() => widget.sound.say(game.word.text, interrupt: true);

  @override
  String get praise => 'Alle Wörter gebaut!';

  Future<void> _onTap(int i) async {
    if (game.solved || game.used.contains(i)) return;
    turn++;
    final right = game.tap(i);
    setState(() => _wrongTile = right ? null : i);
    if (game.isFinished) save();
    if (!right) widget.sound.play(Sfx.wrong);
    if (!await speak(game.tiles[i])) {
      return;
    }
    if (game.solved) return solved();
    if (!right) setState(() => _wrongTile = null);
  }

  @override
  Widget buildBoard(BuildContext context, BoxConstraints c) {
    final word = game.word;
    final n = game.tiles.length;
    final wide = c.maxWidth > c.maxHeight;
    // Hochkant liegen die Kacheln in zwei Reihen.
    final perRow = wide ? n : 3;
    final size =
        min(c.maxWidth / (perRow + 0.6), c.maxHeight / (wide ? 3.8 : 5))
            .clamp(0.0, 220.0);
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        GestureDetector(
          onTap: () {
            if (!game.solved) onReady();
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (word.emoji case final e?)
                Text(e, style: TextStyle(fontSize: size * 0.7, height: 1.2)),
              SizedBox(width: size * 0.2),
              // Ohne Ton steht das Wort zum Abschreiben da.
              if (widget.sound.muted)
                Text(
                  word.text,
                  style: grundschriftStyle(
                      fontSize: size * 0.5, color: Colors.white),
                )
              else
                Icon(Icons.volume_up_rounded,
                    semanticLabel: 'Wort anhören',
                    size: size * 0.7,
                    color: Colors.white),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, part) in word.parts.indexed)
              Container(
                width: size,
                height: size,
                margin: EdgeInsets.symmetric(horizontal: size * 0.03),
                decoration: i < game.used.length
                    ? _box(size, const Color(0xFFDFF5E1), matchColor)
                    : _box(size, Colors.white12, Colors.white54),
                child: i < game.used.length
                    ? _syllable(part, size, _syllableColors[i % 2])
                    : null,
              ),
          ],
        ),
        SizedBox(
          width: perRow * size * 1.14,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: size * 0.12,
            runSpacing: size * 0.12,
            children: [
              for (final (i, tile) in game.tiles.indexed)
                GestureDetector(
                  key: ValueKey('tile$i'),
                  onTapDown: (_) => _onTap(i),
                  child: AnimatedOpacity(
                    opacity: game.used.contains(i) ? 0.15 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      width: size,
                      height: size,
                      decoration: _wrongTile == i
                          ? _box(size, _wrong, const Color(0xFFE53935))
                          : _box(size, _paper, const Color(0xFFFFB74D)),
                      child: _syllable(tile, size, _ink),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _syllable(String text, double size, Color color) => Center(
        child: GrundLetter(
          text,
          box: size * 0.9,
          fontSize: size * syllableScale(text),
          color: color,
        ),
      );
}

/// Wörter lesen: Das Kind liest das Wort allein und tippt auf das Bild.
/// Erst danach wird es vorgelesen.
class ReadScreen extends SyllableScreen {
  const ReadScreen({
    super.key,
    required super.level,
    required super.progress,
    required super.sound,
    super.seed,
  });

  @override
  State<ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends _WordState<ReadScreen> {
  @override
  late ReadGame game;

  @override
  void reset() => game = ReadGame(level.stage, seed: widget.seed);

  @override
  String get praise => 'Alle Wörter gelesen!';

  void _onTap(int i) {
    if (game.solved || game.wrong.contains(i)) return;
    turn++;
    final right = game.tap(i);
    setState(() {});
    if (!right) return widget.sound.play(Sfx.wrong);
    if (game.isFinished) save();
    widget.sound.stopSpeaking();
    solved();
  }

  @override
  Widget buildBoard(BuildContext context, BoxConstraints c) {
    final wide = c.maxWidth > c.maxHeight;
    final wordHeight = c.maxHeight * (wide ? 0.42 : 0.26);
    final size = (wide
            ? min(c.maxWidth / 4.6, c.maxHeight * 0.48)
            : min(c.maxWidth / 2.3, c.maxHeight * 0.32))
        .clamp(0.0, 300.0);
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Container(
          height: wordHeight,
          padding: EdgeInsets.symmetric(horizontal: wordHeight * 0.3),
          decoration: BoxDecoration(
            color: _paper,
            borderRadius: BorderRadius.circular(wordHeight * 0.12),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: GrundLetter(
              game.word.text,
              box: wordHeight * 0.9,
              fontSize: wordHeight * 0.58,
              span: TextSpan(children: [
                for (final (i, p) in game.word.parts.indexed)
                  TextSpan(
                      text: p, style: TextStyle(color: _syllableColors[i % 2])),
              ]),
            ),
          ),
        ),
        SizedBox(
          width: size * (wide ? 4.5 : 2.2),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: size * 0.1,
            runSpacing: size * 0.1,
            children: [
              for (final (i, choice) in game.choices.indexed)
                _picture(i, choice, size),
            ],
          ),
        ),
      ],
    );
  }

  Widget _picture(int i, SyllableWord choice, double size) {
    final right = game.solved && choice == game.word;
    final wrong = game.wrong.contains(i);
    return GestureDetector(
      key: ValueKey('bild$i'),
      onTapDown: (_) => _onTap(i),
      child: Opacity(
        opacity: wrong ? 0.4 : 1,
        child: Container(
          width: size,
          height: size,
          decoration: right
              ? _box(size, const Color(0xFFDFF5E1), matchColor)
              : _box(size, wrong ? _wrong : _paper, const Color(0xFFFFB74D)),
          alignment: Alignment.center,
          child: Text(choice.emoji!,
              style: TextStyle(fontSize: size * 0.52, height: 1.2)),
        ),
      ),
    );
  }
}
