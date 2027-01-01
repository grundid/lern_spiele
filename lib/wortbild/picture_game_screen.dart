import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../buchstaben/letter_levels.dart';
import '../silben/memory_card.dart';
import '../silben/round_screen.dart';
import '../silben/syllable_game.dart' show Flip;
import '../silben/syllable_levels.dart';
import 'picture_game.dart';
import 'picture_levels.dart';
import '../logic/level_progress.dart';

/// Wortkarten haben eine blaue, Bildkarten eine orange Rückseite: So deckt
/// das Kind immer ein Wort und ein Bild auf.
MemoryCard pictureMemoryCard(
  SyllableWord word, {
  Key? key,
  required bool isPicture,
  required double size,
  bool open = false,
  bool matched = false,
  bool speaking = false,
  VoidCallback? onTap,
}) =>
    MemoryCard(
      key: key,
      text: isPicture ? 'Bild: ${word.text}' : word.text,
      size: size,
      open: open,
      matched: matched,
      speaking: speaking,
      onTap: onTap,
      backIcon: isPicture ? Icons.image_rounded : Icons.abc_rounded,
      backColors: isPicture
          ? const [Color(0xFFFFB74D), Color(0xFFE65100)]
          : const [Color(0xFF4FC3F7), Color(0xFF0277BD)],
      closedLabel: isPicture ? 'Verdecktes Bild' : 'Verdecktes Wort',
      face: isPicture
          ? Text(word.emoji!,
              style: TextStyle(fontSize: size * 0.52, height: 1.2))
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: size * 0.04),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: GrundLetter(
                  word.text,
                  box: size * 0.8,
                  fontSize: size * 0.38,
                  span: TextSpan(children: [
                    for (final (i, p) in word.parts.indexed)
                      TextSpan(
                          text: p,
                          style: TextStyle(color: syllableColors[i % 2])),
                  ]),
                ),
              ),
            ),
    );

/// Wort-Bild-Memory: Die Karten bleiben stumm, das Kind liest selbst. Erst
/// das gefundene Paar wird vorgelesen.
class PictureGameScreen extends RoundScreen {
  const PictureGameScreen({
    super.key,
    required super.level,
    required this.progress,
    required super.sound,
    super.seed,
  });

  final LevelProgress progress;

  @override
  State<PictureGameScreen> createState() => _PictureGameScreenState();
}

class _PictureGameScreenState extends RoundScreenState<PictureGameScreen> {
  /// So lange bleiben zwei falsche Karten offen: Zeit zum Lesen.
  static const _look = Duration(milliseconds: 2500);

  late PictureGame _game;

  /// Dieses Wort wird gerade vorgelesen.
  SyllableWord? _speaking;

  /// Zuletzt gefundenes Paar, steht in der Kopfzeile.
  SyllableWord? _found;

  @override
  void reset() {
    _game = PictureGame(wordsFor(widget.level), seed: widget.seed);
    _speaking = _found = null;
  }

  @override
  String get hint => 'Lies das Wort und finde das passende Bild!';
  @override
  String get title => _found?.text ?? 'Level ${widget.level}';
  @override
  IconData get icon => Icons.style_rounded;
  @override
  int get levelCount => pictureLevelWords.length;
  @override
  Widget screenFor(int level) => PictureGameScreen(
      level: level, progress: widget.progress, sound: widget.sound);
  @override
  void save() => widget.progress.completeLevel(widget.level, stars);
  @override
  int get done => _game.found;
  @override
  int get total => _game.pairs;
  @override
  int get stars => _game.stars;
  @override
  String get praise => 'Alle Paare gefunden!';
  @override
  String get summary => '${_game.pairs} Paare in ${_game.moves} Zügen';

  Future<void> _onTap(int i) async {
    if (showResult) return;
    turn++;
    final flip = _game.flip(i);
    final card = _game.cards[i];
    if (_game.isFinished && flip == Flip.match) save();
    setState(() {
      // Ein gefundenes Paar lässt sich durch Antippen noch einmal anhören.
      _speaking = card.matched ? card.word : null;
      if (flip == Flip.match) _found = card.word;
    });
    if (card.matched) {
      if (flip == Flip.match) widget.sound.play(Sfx.correct);
      if (!await speak(card.word.text)) return;
      setState(() => _speaking = null);
    }
    if (_game.isFinished) {
      after(const Duration(milliseconds: 500), finish);
    } else if (_game.hasMiss) {
      final now = turn;
      after(_look, () {
        if (now == turn) setState(_game.hide);
      });
    }
  }

  @override
  Widget buildBoard(BuildContext context, BoxConstraints c) => CardGrid(
        count: _game.cards.length,
        area: c.biggest,
        builder: (i, size) {
          final card = _game.cards[i];
          return pictureMemoryCard(
            card.word,
            key: ValueKey(i),
            isPicture: card.isPicture,
            size: size,
            open: card.open,
            matched: card.matched,
            speaking: _speaking == card.word,
            onTap: () => _onTap(i),
          );
        },
      );
}
