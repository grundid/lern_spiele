import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import 'round_screen.dart';
import 'syllable_game_screen.dart';
import 'syllable_levels.dart';
import 'syllable_progress.dart';
import 'word_game_screens.dart';

IconData taskIcon(SyllableTask task) => switch (task) {
      SyllableTask.memory => Icons.style_rounded,
      SyllableTask.build => Icons.extension_rounded,
      SyllableTask.read => Icons.menu_book_rounded,
    };

/// Ein Spielbildschirm des Silbenmemorys.
abstract class SyllableScreen extends RoundScreen {
  const SyllableScreen({
    super.key,
    required super.level,
    required this.progress,
    required super.sound,
    super.seed,
  });

  /// Der passende Bildschirm für [level] (zählt ab 1).
  static Widget forLevel(
    int level, {
    required SyllableProgress progress,
    required SoundService sound,
    int? seed,
  }) =>
      switch (syllableLevels[level - 1].task) {
        SyllableTask.memory => SyllableGameScreen(
            level: level, progress: progress, sound: sound, seed: seed),
        SyllableTask.build => BuildScreen(
            level: level, progress: progress, sound: sound, seed: seed),
        SyllableTask.read => ReadScreen(
            level: level, progress: progress, sound: sound, seed: seed),
      };

  final SyllableProgress progress;
}

/// Was alle Spielarten des Silbenmemorys gemeinsam haben.
abstract class SyllableScreenState<T extends SyllableScreen>
    extends RoundScreenState<T> {
  SyllableLevel get level => syllableLevels[widget.level - 1];

  @override
  String get hint => level.task.hint;
  @override
  String get title => 'Stufe ${level.stage.number} – ${level.task.label}';
  @override
  IconData get icon => taskIcon(level.task);
  @override
  int get levelCount => syllableLevels.length;
  @override
  Widget screenFor(int level) => SyllableScreen.forLevel(level,
      progress: widget.progress, sound: widget.sound);
  @override
  void save() => widget.progress.completeLevel(widget.level, stars);
}
