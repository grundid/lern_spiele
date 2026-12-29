import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import 'memory_card.dart';
import 'syllable_game.dart';
import 'syllable_screen.dart';

/// Silbenmemory: Jede aufgedeckte Silbe wird vorgelesen, zu jedem Paar
/// auch ein Wort, in dem sie vorkommt.
class SyllableGameScreen extends SyllableScreen {
  const SyllableGameScreen({
    super.key,
    required super.level,
    required super.progress,
    required super.sound,
    super.seed,
  });

  @override
  State<SyllableGameScreen> createState() => _SyllableGameScreenState();
}

class _SyllableGameScreenState extends SyllableScreenState<SyllableGameScreen> {
  /// So lange bleiben zwei falsche Karten nach dem Vorlesen noch offen.
  static const _look = Duration(milliseconds: 1100);

  late SyllableGame _game;
  int? _speaking;

  /// Zuletzt gefundenes Paar, steht in der Kopfzeile.
  String? _found;

  @override
  void reset() {
    _game = SyllableGame(level, seed: widget.seed);
    _speaking = null;
    _found = null;
  }

  @override
  String get title => switch (_found) {
        final s? => '$s wie in ${_game.example(s).text}',
        null => super.title,
      };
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
    final syllable = _game.cards[i].syllable;
    setState(() => _speaking = i);
    if (_game.isFinished && flip == Flip.match) save();
    if (!await speak(syllable)) return;
    setState(() {
      _speaking = null;
      if (flip == Flip.match) _found = syllable;
    });
    if (flip == Flip.match) {
      widget.sound.play(Sfx.correct);
      if (!await speak(_game.example(syllable).text)) return;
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

  /// Alle Karten so groß wie möglich, ohne halbe Reihe.
  @override
  Widget buildBoard(BuildContext context, BoxConstraints c) {
    final n = _game.cards.length;
    var cols = n, cell = 0.0;
    for (var k = 1; k <= n; k++) {
      if (n % k != 0) continue;
      final size = min(c.maxWidth / k, c.maxHeight / (n ~/ k));
      if (size > cell) (cols, cell) = (k, size);
    }
    cell = min(cell, min(c.maxWidth, c.maxHeight) * 0.4);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < n ~/ cols; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = r * cols; i < (r + 1) * cols; i++)
                  Padding(
                    padding: EdgeInsets.all(cell * 0.05),
                    child: MemoryCard(
                      key: ValueKey(i),
                      text: _game.cards[i].syllable,
                      size: cell * 0.9,
                      open: _game.cards[i].open,
                      matched: _game.cards[i].matched,
                      speaking: _speaking == i,
                      onTap: () => _onTap(i),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
