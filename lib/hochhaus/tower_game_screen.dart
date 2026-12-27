import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import 'city_view.dart';
import 'tower_game.dart';
import 'tower_progress.dart';
import 'tower_puzzle.dart';
import 'tower_puzzles.dart';

/// Hintergrund der Hochhausstadt: Abendhimmel.
const towerBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF1B2A4A), Color(0xFF3F5E8C)],
);

/// Was in den ersten Leveln erklärt wird, sonst die Kurzregel.
String towerTip(int level) => switch (level) {
      1 =>
        'Tippe auf ein Feld, dann wird das Hochhaus höher. In jeder Zeile und jeder Spalte steht '
            'jede Höhe genau einmal. Die Zahlen am Rand sagen, wie viele Häuser '
            'du von dort siehst. Hohe Häuser verdecken niedrige dahinter.',
      2 => 'Trick: Steht am Rand eine 1, siehst du nur ein Haus. Dann steht '
          'das höchste ganz vorn.',
      3 => 'Trick: Siehst du bei drei Häusern alle drei, werden sie von dir '
          'aus immer höher: 1, 2, 3.',
      4 => 'Nicht jede Reihe hat eine Randzahl. Denk daran: Jede Höhe kommt '
          'in jeder Reihe nur einmal vor.',
      6 => 'Jetzt gibt es vier Höhen. Schalte Notizen ein, um dir in einem '
          'Feld zu merken, was dort stehen könnte.',
      _ => 'Jede Höhe einmal pro Zeile und Spalte. Die Randzahl sagt, wie '
          'viele Häuser du von dort siehst.',
    };

class TowerGameScreen extends StatefulWidget {
  const TowerGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
  });

  /// Zählt ab 1.
  final int level;
  final TowerProgress progress;
  final SoundService sound;

  @override
  State<TowerGameScreen> createState() => _TowerGameScreenState();
}

class _TowerGameScreenState extends State<TowerGameScreen> {
  late TowerGame _game = TowerGame(towerPuzzles[widget.level - 1]);
  final List<Timer> _timers = [];

  @visibleForTesting
  TowerGame get gameForTest => _game;

  @override
  void initState() {
    super.initState();
    widget.sound.music(on: true);
  }

  @override
  void dispose() {
    _cancelTimers();
    _game.dispose();
    widget.sound.stopSpeaking();
    widget.sound.music(on: false);
    super.dispose();
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  /// Nach einer Eingabe: Ton, und die Feier, wenn alles stimmt. [quiet]:
  /// ohne Fehlerton, weil man beim Hochtippen an falschen Höhen vorbeikommt.
  void _after(void Function() change, {bool quiet = false}) {
    if (_game.isSolved) return;
    final wrongBefore = _problems;
    change();
    final sound = widget.sound;
    if (!_game.isSolved) {
      sound.play(!quiet && _problems > wrongBefore ? Sfx.wrong : Sfx.aim);
      return;
    }
    sound.stopSpeaking();
    sound.play(Sfx.correct);
    widget.progress.completeLevel(widget.level, _game.stars);
    _timers.add(Timer(const Duration(milliseconds: 1000), () {
      sound.play(Sfx.levelDone);
    }));
    for (var i = 0; i < _game.stars; i++) {
      _timers.add(Timer(
        Duration(milliseconds: 2200 + i * 280),
        () => sound.play(Sfx.star),
      ));
    }
  }

  /// Doppelte Höhen und Randzahlen, die nicht stimmen.
  int get _problems {
    var count = _game.duplicates.length;
    for (final side in TowerSide.values) {
      for (var i = 0; i < _game.size; i++) {
        if (_game.puzzle.clues(side)[i] != 0 &&
            _game.clueState(side, i) == ClueState.wrong) {
          count++;
        }
      }
    }
    return count;
  }

  void _restart() {
    _cancelTimers();
    setState(() {
      _game.dispose();
      _game = TowerGame(towerPuzzles[widget.level - 1]);
    });
  }

  void _next() => Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => TowerGameScreen(
            level: widget.level + 1,
            progress: widget.progress,
            sound: widget.sound,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: towerBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: _game,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) => _layout(c.maxWidth, c.maxHeight),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(double w, double h) {
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    if (w > h) {
      final side = min(h - 2 * pad, w * 0.62);
      return Padding(
        padding: EdgeInsets.all(pad),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  _header(unit),
                  Expanded(child: _panel(unit)),
                ],
              ),
            ),
            SizedBox(width: pad),
            _field(side),
          ],
        ),
      );
    }
    final side = min(w - 2 * pad, h * 0.55);
    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          _header(unit),
          SizedBox(height: unit),
          _field(side),
          Expanded(child: _panel(unit)),
        ],
      ),
    );
  }

  /// Das Rätselfeld, nach dem Lösen an derselben Stelle die Stadt.
  Widget _field(double side) => SizedBox.square(
        dimension: side,
        child: _game.isSolved
            ? CityView(puzzle: _game.puzzle, heights: _game.values)
            : TowerBoard(
                game: _game,
                onTap: (i) => _after(() => _game.tapCell(i), quiet: true),
              ),
      );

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
                'Level ${widget.level}',
                style: TextStyle(
                  fontSize: unit * 6,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Vorlesen',
            iconSize: unit * 6,
            color: Colors.white70,
            onPressed: () =>
                widget.sound.say(towerTip(widget.level), interrupt: true),
            icon: const Icon(Icons.record_voice_over_rounded),
          ),
        ],
      );

  /// Erklärung und Zahlenknöpfe; nach dem Lösen das Ergebnis. Passt es
  /// nicht, wird alles gemeinsam verkleinert.
  Widget _panel(double unit) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: unit * 56,
            child: _game.isSolved ? _result(unit) : _controls(unit),
          ),
        ),
      );

  Widget _controls(double unit) {
    final n = _game.size;
    final canEdit = _game.canEdit;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: unit * 2),
        Text(
          towerTip(widget.level),
          textAlign: TextAlign.center,
          style:
              TextStyle(fontSize: unit * 3.2, height: 1.3, color: Colors.white),
        ),
        SizedBox(height: unit * 4),
        Wrap(
          spacing: unit * 2,
          runSpacing: unit * 2,
          alignment: WrapAlignment.center,
          children: [
            for (var v = 1; v <= n; v++)
              _NumberKey(
                value: v,
                size: unit * 14,
                note: _game.noteMode,
                onTap: canEdit ? () => _after(() => _game.enter(v)) : null,
              ),
          ],
        ),
        SizedBox(height: unit * 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _tool(unit, Icons.edit_rounded, 'Notizen',
                active: _game.noteMode, onTap: _game.toggleNoteMode),
            _tool(unit, Icons.backspace_rounded, 'Löschen',
                onTap: canEdit ? _game.erase : null),
            _tool(unit, Icons.lightbulb_rounded, 'Tipp',
                onTap: () => _after(_game.hint)),
          ],
        ),
      ],
    );
  }

  Widget _tool(double unit, IconData icon, String label,
      {bool active = false, VoidCallback? onTap}) {
    final color = active ? const Color(0xFF1B2A4A) : Colors.white;
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Material(
        color: active ? const Color(0xFFFFE082) : Colors.white12,
        borderRadius: BorderRadius.circular(unit * 2.5),
        child: InkWell(
          borderRadius: BorderRadius.circular(unit * 2.5),
          onTap: onTap,
          child: SizedBox(
            width: unit * 17,
            height: unit * 12,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Icon(icon, size: unit * 5, color: color),
                  Text(
                    label,
                    style: TextStyle(fontSize: unit * 2.8, color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _result(double unit) {
    Widget button(String label, VoidCallback onTap, {bool main = false}) {
      final text = Text(label,
          style: TextStyle(fontSize: unit * 3.6, fontWeight: FontWeight.bold));
      return Padding(
        padding: EdgeInsets.only(top: unit * 1.6),
        child: SizedBox(
          width: unit * 45,
          height: unit * 9,
          child: main
              ? FilledButton(onPressed: onTap, child: text)
              : OutlinedButton(
                  onPressed: onTap,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  child: text,
                ),
        ),
      );
    }

    final hasNext = widget.level < towerPuzzles.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Deine Stadt steht!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: unit * 6,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Icon(
                i < _game.stars
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: Colors.amber,
                size: unit * 11,
              ),
          ],
        ),
        Text(
          'Wische über die Stadt, um sie selbst zu drehen.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: unit * 3, color: Colors.white70),
        ),
        SizedBox(height: unit * 2),
        if (hasNext) button('Nächstes Level', _next, main: true),
        button('Nochmal', _restart, main: !hasNext),
        button('Zur Übersicht', () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Zahlenknopf; im Notiz-Modus kleiner beschriftet.
class _NumberKey extends StatelessWidget {
  const _NumberKey({
    required this.value,
    required this.size,
    required this.note,
    required this.onTap,
  });

  final int value;
  final double size;
  final bool note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.22);
    return Tooltip(
      message: 'Höhe $value',
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Material(
          color: towerColor(value),
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: Text(
                  '$value',
                  style: TextStyle(
                    fontSize: size * (note ? 0.34 : 0.6),
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1B2A4A),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Das flache Rätselfeld mit den Randzahlen.
class TowerBoard extends StatelessWidget {
  const TowerBoard({super.key, required this.game, required this.onTap});

  final TowerGame game;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final n = game.size;
      final cell = c.biggest.shortestSide / (n + 2 * clueMargin);
      return GestureDetector(
        onTapUp: (d) {
          final x = (d.localPosition.dx / cell - clueMargin).floor();
          final y = (d.localPosition.dy / cell - clueMargin).floor();
          if (x >= 0 && x < n && y >= 0 && y < n) onTap(y * n + x);
        },
        child: CustomPaint(
          size: Size.square(c.biggest.shortestSide),
          painter: TowerBoardPainter(game),
        ),
      );
    });
  }
}

class TowerBoardPainter extends CustomPainter {
  TowerBoardPainter(this.game);

  final TowerGame game;

  @override
  void paint(Canvas canvas, Size size) {
    final n = game.size;
    final cell = size.width / (n + 2 * clueMargin);
    final origin = Offset(clueMargin * cell, clueMargin * cell);
    final duplicates = game.duplicates;
    final selected = game.selected;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (origin & Size.square(n * cell)).inflate(cell * 0.12),
        Radius.circular(cell * 0.12),
      ),
      Paint()..color = const Color(0xFF546579),
    );
    for (var i = 0; i < n * n; i++) {
      final rect = Rect.fromCenter(
        center: origin + Offset((i % n + 0.5) * cell, (i ~/ n + 0.5) * cell),
        width: cell * 0.88,
        height: cell * 0.88,
      );
      final box = RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.08));
      final inLine = selected != null &&
          (i % n == selected % n || i ~/ n == selected ~/ n);
      canvas.drawRRect(
        box,
        Paint()
          ..color = duplicates.contains(i)
              ? const Color(0xFFFFCDD2)
              : i == selected
                  ? const Color(0xFFFFECB3)
                  : game.isFixed(i)
                      ? const Color(0xFFCFD8DC)
                      : inLine
                          ? const Color(0xFFE1ECF9)
                          : const Color(0xFFF5F8FC),
      );
      if (i == selected) {
        canvas.drawRRect(
          box,
          Paint()
            ..color = const Color(0xFFFFB300)
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.06,
        );
      }
      final v = game.values[i];
      if (v != 0) {
        paintNumber(canvas, '$v', rect.center, cell * 0.5, towerInk(v));
      } else {
        // Merkzahlen: jede Höhe hat ihren festen Platz.
        final cols = n <= 4 ? 2 : 3;
        final rows = (n / cols).ceil();
        for (final note in game.visibleNotes(i)) {
          final k = note - 1;
          paintNumber(
            canvas,
            '$note',
            rect.topLeft +
                Offset(
                  rect.width * (k % cols + 0.5) / cols,
                  rect.height * (k ~/ cols + 0.5) / rows,
                ),
            cell * 0.22,
            const Color(0xFF546E7A),
            weight: FontWeight.w700,
          );
        }
      }
    }

    for (final side in TowerSide.values) {
      for (var i = 0; i < n; i++) {
        final clue = game.puzzle.clues(side)[i];
        if (clue == 0) continue;
        final along = clueMargin + i + 0.5;
        final far = n + clueMargin * 1.5;
        const near = clueMargin * 0.5;
        final center = switch (side) {
              TowerSide.top => Offset(along, near),
              TowerSide.bottom => Offset(along, far),
              TowerSide.left => Offset(near, along),
              TowerSide.right => Offset(far, along),
            } *
            cell;
        final state = game.clueState(side, i);
        if (state == ClueState.wrong) {
          canvas.drawCircle(
              center, cell * 0.32, Paint()..color = const Color(0xFFD32F2F));
        }
        paintNumber(
          canvas,
          '$clue',
          center,
          cell * 0.42,
          switch (state) {
            ClueState.open => const Color(0xFFFFE082),
            ClueState.right => const Color(0xFF9CCC65),
            ClueState.wrong => Colors.white,
          },
        );
      }
    }
  }

  @override
  bool shouldRepaint(TowerBoardPainter old) => true;
}
