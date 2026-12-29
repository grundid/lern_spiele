import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import 'memory_card.dart';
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
abstract class SyllableScreen extends StatefulWidget {
  const SyllableScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
    this.seed,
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

  /// Zählt ab 1.
  final int level;
  final SyllableProgress progress;
  final SoundService sound;

  /// Für Tests: feste Verteilung.
  final int? seed;
}

/// Gemeinsamer Ablauf: Kopfzeile, Spielfeld, Ergebnis.
abstract class SyllableScreenState<T extends SyllableScreen> extends State<T> {
  final List<Timer> _timers = [];
  bool _showResult = false;

  /// Zählt die Antipper: Ein neuer bricht das Warten des alten ab.
  int turn = 0;

  SyllableLevel get level => syllableLevels[widget.level - 1];
  bool get showResult => _showResult;

  String get title => 'Stufe ${level.stage.number} – ${level.task.label}';
  int get done;
  int get total;
  int get stars;
  String get praise;
  String get summary;

  /// Mischt neu.
  void reset();
  Widget buildBoard(BuildContext context, BoxConstraints c);

  /// Nach dem Vorlesen der Aufgabe.
  void onReady() {}

  @override
  void initState() {
    super.initState();
    reset();
    _announce();
  }

  Future<void> _announce() async {
    final now = turn;
    await widget.sound.sayAndWait(level.task.hint);
    if (mounted && now == turn) onReady();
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

  void after(Duration time, VoidCallback run) => _timers.add(Timer(time, run));

  /// Liest [text] vor und wartet. Falsch, wenn inzwischen weitergetippt
  /// wurde.
  Future<bool> speak(String text) async {
    final now = turn;
    final spoken = await widget.sound.sayAndWait(text);
    if (!spoken) await Future<void>.delayed(const Duration(milliseconds: 500));
    return mounted && now == turn;
  }

  /// Speichert sofort, damit Zurückgehen die Sterne nicht verliert.
  void save() => widget.progress.completeLevel(widget.level, stars);

  void finish() {
    if (_showResult) return;
    setState(() => _showResult = true);
    widget.sound.play(Sfx.levelDone);
    for (var i = 0; i < stars; i++) {
      after(Duration(milliseconds: 500 + i * 280),
          () => widget.sound.play(Sfx.star));
    }
  }

  void _restart() {
    _cancelTimers();
    setState(() {
      turn++;
      reset();
      _showResult = false;
    });
    onReady();
  }

  void _next() => Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => SyllableScreen.forLevel(
            widget.level + 1,
            progress: widget.progress,
            sound: widget.sound,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: syllableBackground),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              final unit = min(c.maxWidth, c.maxHeight) / 100;
              return Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.all(unit * 3),
                    child: Column(
                      children: [
                        _header(unit),
                        SizedBox(height: unit * 2),
                        Expanded(child: LayoutBuilder(builder: buildBoard)),
                      ],
                    ),
                  ),
                  if (_showResult) _result(unit),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(double unit) {
    final style = TextStyle(
      fontSize: unit * 5,
      fontWeight: FontWeight.w900,
      color: Colors.white,
    );
    return Row(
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
              title,
              style: style,
            ),
          ),
        ),
        SizedBox(width: unit * 2),
        Icon(taskIcon(level.task), size: unit * 6, color: matchColor),
        SizedBox(width: unit),
        Text('$done / $total', style: style),
      ],
    );
  }

  Widget _result(double unit) {
    Widget button(String label, VoidCallback onTap) => Padding(
          padding: EdgeInsets.symmetric(vertical: unit),
          child: SizedBox(
            width: unit * 45,
            height: unit * 9,
            child: FilledButton(
              onPressed: onTap,
              child: FittedBox(
                child: Text(
                  label,
                  style: TextStyle(
                      fontSize: unit * 3.6, fontWeight: FontWeight.bold),
                ),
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
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  praise,
                  style: TextStyle(
                    fontSize: unit * 7,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              SizedBox(height: unit * 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < stars ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: unit * 10,
                    ),
                ],
              ),
              SizedBox(height: unit),
              Text(
                summary,
                style: TextStyle(fontSize: unit * 3.6, color: Colors.white),
              ),
              SizedBox(height: unit * 3),
              if (widget.level < syllableLevels.length)
                button('Nächstes Level', _next),
              button('Nochmal', _restart),
              button('Zur Übersicht', () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }
}
