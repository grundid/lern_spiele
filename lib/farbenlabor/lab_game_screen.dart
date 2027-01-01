import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/level_finish.dart';
import 'lab_game.dart';
import 'lab_levels.dart';
import 'lab_progress.dart';
import 'lab_state.dart';
import 'tube_painter.dart';

/// Spielbildschirm des Farbenlabors: Gläser antippen, um Farben umzugießen.
class LabGameScreen extends StatefulWidget {
  const LabGameScreen({
    super.key,
    required this.level,
    required this.progress,
    required this.sound,
  });

  final LabLevel level;
  final LabProgress progress;
  final SoundService sound;

  @override
  State<LabGameScreen> createState() => _LabGameScreenState();
}

class _LabGameScreenState extends State<LabGameScreen>
    with TickerProviderStateMixin {
  late LabGame _game;
  late final LevelFinish _finish;
  late final AnimationController _pourCtrl;
  late final AnimationController _shakeCtrl;

  /// Welle im Zielglas: läuft über das Gießen hinaus und klingt dann ab.
  late final AnimationController _waveCtrl;
  int? _waveTube;
  static const _waveSeconds = 1.8;

  /// Laufender Gießvorgang und Zustand davor (für die Animation).
  Pour? _pour;
  LabState? _before;

  bool get _animating => _pour != null;

  @override
  void initState() {
    super.initState();
    _game = LabGame(widget.level);
    _finish = LevelFinish(widget.sound, vsync: this);
    _pourCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _onPourDone();
      });
    _waveCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (_waveSeconds * 1000).round()),
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    widget.sound.music(on: true);
  }

  @override
  void dispose() {
    _finish.dispose();
    _pourCtrl.dispose();
    _shakeCtrl.dispose();
    _waveCtrl.dispose();
    _game.dispose();
    widget.sound.music(on: false);
    super.dispose();
  }

  void _tap(int i) {
    if (_animating) return;
    if (_game.isSolved) return _finish.skip();
    final before = _game.state;
    final (result, pour) = _game.tap(i);
    final sound = widget.sound;
    switch (result) {
      case LabTapResult.selected:
        sound.play(Sfx.aim);
      case LabTapResult.invalid:
        sound.play(Sfx.wrong);
        _shakeCtrl.forward(from: 0);
      case LabTapResult.poured:
      case LabTapResult.solved:
        // Schon jetzt sichern, falls das Kind beim Umgießen zurückgeht.
        if (_game.isSolved) {
          widget.progress.completeLevel(widget.level.number, _game.stars);
        }
        sound.play(Sfx.pour);
        setState(() {
          _pour = pour;
          _before = before;
        });
        _pourCtrl.forward(from: 0);
        _waveTube = pour!.to;
        _waveCtrl.forward(from: 0);
      case LabTapResult.deselected:
      case LabTapResult.ignored:
        break;
    }
  }

  void _onPourDone() {
    final pour = _pour;
    setState(() {
      _pour = null;
      _before = null;
    });
    if (pour == null) return;
    final sound = widget.sound;
    if (_game.isSolved) {
      sound.music(on: false);
      _finish.start();
    } else if (_game.state.isComplete(pour.to)) {
      sound.play(Sfx.star);
    }
  }

  void _undo() {
    if (_animating) return;
    _game.undo();
    widget.sound.play(Sfx.aim);
  }

  void _addTube() {
    if (_animating) return;
    _game.addTube();
    widget.sound.play(Sfx.aim);
  }

  void _restart() {
    _finish.reset();
    _pourCtrl.stop();
    _waveCtrl.stop();
    _waveTube = null;
    setState(() {
      _pour = null;
      _before = null;
      _game.dispose();
      _game = LabGame(widget.level);
    });
    widget.sound.music(on: true);
  }

  void _nextLevel() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LabGameScreen(
          level: labLevels[widget.level.number],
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
        decoration: const BoxDecoration(gradient: labBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([_game, widget.progress, _finish]),
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) {
                final unit = min(c.maxWidth, c.maxHeight) / 100;
                return Padding(
                  padding: EdgeInsets.all(unit * 3),
                  child: Column(
                    children: [
                      _buildToolbar(unit),
                      SizedBox(height: unit * 2),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, area) =>
                              _buildArea(area.biggest, unit),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(double unit) {
    Widget tool(IconData icon, String label, VoidCallback? onTap) => Padding(
          padding: EdgeInsets.only(left: unit * 1.5),
          child: FilledButton.tonalIcon(
            onPressed: onTap,
            icon: Icon(icon, size: unit * 4.5),
            label: Text(
              label,
              style:
                  TextStyle(fontSize: unit * 3.2, fontWeight: FontWeight.bold),
            ),
            style: FilledButton.styleFrom(
              padding: EdgeInsets.symmetric(
                horizontal: unit * 2.5,
                vertical: unit * 1.8,
              ),
            ),
          ),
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
        Text(
          'Level ${widget.level.number}',
          style: TextStyle(
            fontSize: unit * 6,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        // Im Hochformat reicht der Platz nicht ganz: dann etwas kleiner.
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              children: [
                IconButton(
                  tooltip: widget.progress.symbols
                      ? 'Symbole ausblenden'
                      : 'Symbole einblenden',
                  iconSize: unit * 5.5,
                  color: widget.progress.symbols
                      ? const Color(0xFFFFE082)
                      : Colors.white54,
                  onPressed: () =>
                      widget.progress.symbols = !widget.progress.symbols,
                  icon: const Icon(Icons.category_rounded),
                ),
                tool(
                    Icons.undo_rounded, 'Zurück', _game.canUndo ? _undo : null),
                tool(Icons.refresh_rounded, 'Neu', _restart),
                tool(Icons.add_rounded, 'Glas',
                    _game.canAddTube ? _addTube : null),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Die Gläser; am Ende rücken sie zusammen und machen dem Ergebnis Platz:
  /// im Querformat links, im Hochformat unten.
  Widget _buildArea(Size area, double unit) {
    final landscape = area.width > area.height * 1.1;
    final panel = landscape
        ? Size(min(area.width * 0.45, max(unit * 62, 300)), area.height)
        : Size(area.width, min(area.height * 0.36, unit * 58));
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _finish.showResult ? 1 : 0),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      builder: (context, t, _) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish.skip,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: landscape ? panel.width * t : 0,
              right: 0,
              top: 0,
              bottom: landscape ? 0 : panel.height * t,
              child: LayoutBuilder(
                builder: (context, free) => _buildTubes(free),
              ),
            ),
            if (_finish.showResult)
              Positioned(
                left: 0,
                bottom: 0,
                width: panel.width,
                height: panel.height,
                child: _buildSolved(),
              ),
          ],
        ),
      ),
    );
  }

  /// Ordnet die Gläser in einer oder zwei Reihen an und zeichnet sie.
  Widget _buildTubes(BoxConstraints area) {
    final state = _game.state;
    final n = state.tubes.length;
    final rows = n <= 7 ? 1 : 2;
    final perRow = (n / rows).ceil();
    // Glasbreite so wählen, dass alles passt.
    final byWidth = area.maxWidth / (perRow * 1.9);
    final byHeight = area.maxHeight / rows / (3.9 + 1.2);
    final w = min(byWidth, byHeight).clamp(18.0, 90.0);
    final h = w * 3.9;
    final gapX = w * 0.9;
    final rowH = area.maxHeight / rows;

    final rects = <Rect>[];
    for (var i = 0; i < n; i++) {
      final row = i ~/ perRow;
      final inRow = row == rows - 1 ? n - perRow * (rows - 1) : perRow;
      final col = i % perRow;
      final rowWidth = inRow * w + (inRow - 1) * gapX;
      final x = (area.maxWidth - rowWidth) / 2 + col * (w + gapX);
      final y = row * rowH + (rowH - h) / 2 + w * 0.4;
      rects.add(Rect.fromLTWH(x, y, w, h));
    }

    return AnimatedBuilder(
      animation:
          Listenable.merge([_pourCtrl, _shakeCtrl, _waveCtrl, _finish.glow]),
      builder: (context, _) {
        final pour = _pour;
        final children = <Widget>[];
        Widget? pouringTube;
        for (var i = 0; i < n; i++) {
          final tube = _tubeWidget(i, rects, w, h, pour);
          if (pour != null && i == pour.from) {
            pouringTube = tube;
          } else {
            children.add(tube);
          }
        }
        if (pour != null) {
          children.add(Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _StreamPainter(
                  pour: pour,
                  t: _pourCtrl.value,
                  mouth: _pourMouth(rects[pour.from], rects[pour.to], w, h),
                  target: rects[pour.to],
                  surface: _surfaceY(rects[pour.to], w, h, pour),
                  width: w * 0.2,
                ),
              ),
            ),
          ));
        }
        if (pouringTube != null) children.add(pouringTube);
        return Stack(clipBehavior: Clip.none, children: children);
      },
    );
  }

  /// Ein Glas mit Position, Anheben, Wackeln und Gieß-Bewegung.
  Widget _tubeWidget(int i, List<Rect> rects, double w, double h, Pour? pour) {
    final rect = rects[i];
    final state = _game.state;
    var dx = 0.0;
    var dy = 0.0;
    var angle = 0.0;
    var layers = _layersOf(state.tubes[i]);
    var complete = state.isComplete(i);
    var wave = 0.0;
    var wavePhase = 0.0;

    // Welle im Zielglas: beginnt, wenn der Strahl auftrifft, und klingt
    // nach dem Gießen langsam aus.
    if (i == _waveTube && _waveCtrl.isAnimating) {
      final seconds = _waveCtrl.value * _waveSeconds;
      const start = 0.24; // Strahl trifft auf (0,3 × 0,8 s)
      const stop = 0.6; // Strahl reißt ab (0,75 × 0,8 s)
      final rise = ((seconds - start) / 0.12).clamp(0.0, 1.0);
      final decay = seconds < stop ? 1.0 : exp(-(seconds - stop) * 3.2);
      wave = rise * decay;
      wavePhase = seconds * 15;
    }

    // Zur Feier hüpfen die Gläser der Reihe nach, der Inhalt schwappt.
    final glow = _finish.glowOf(i, rects.length);
    if (glow > 0) {
      dy = -w * 0.35 * glow;
      wave = glow;
      wavePhase = _finish.glow.value * 20;
    }

    if (_game.selected == i) dy = -w * 0.6;
    if (_game.shaking == i && _shakeCtrl.isAnimating) {
      final t = _shakeCtrl.value;
      dx = sin(t * pi * 6) * w * 0.15 * (1 - t);
    }

    if (pour != null && (i == pour.from || i == pour.to)) {
      final before = _before!;
      final t = _pourCtrl.value;
      final f = ((t - 0.3) / 0.45).clamp(0.0, 1.0);
      final flowed = pour.amount * Curves.easeInOut.transform(f);
      if (i == pour.from) {
        layers = _layersOf(before.tubes[i], remove: flowed);
        complete = false;
        // Hinfahren (0–0.3), gießen (0.3–0.75), zurück (0.75–1).
        final goRaw = (t / 0.3).clamp(0.0, 1.0);
        final backRaw = ((t - 0.75) / 0.25).clamp(0.0, 1.0);
        final go = Curves.easeOut.transform(goRaw);
        final back = Curves.easeIn.transform(backRaw);
        final k = go * (1 - back);
        // So weit kippen, dass die oberste Farbe gerade die Öffnung
        // erreicht – je leerer das Glas, desto steiler.
        final dir = rects[pour.to].center.dx >= rect.center.dx ? 1.0 : -1.0;
        final full = before.tubes[i].length.toDouble();
        final remaining = t < 0.3 ? full : max(full - flowed, 0.05);
        final tiltFull =
            TubePainter.pourAngle(w, h, state.capacity, remaining) + 0.05;
        angle = dir * tiltFull * k;
        // Drehpunkt: die untere Kante der Öffnung sitzt über dem Zielglas.
        final lip = _pourMouthAt(rects[pour.to], w, dir);
        final stroke = w * 0.07;
        final corner = Offset(dir * (w / 2 - stroke), -h / 2);
        final rotated = Offset(
          corner.dx * cos(angle) - corner.dy * sin(angle),
          corner.dx * sin(angle) + corner.dy * cos(angle),
        );
        final poseCenter = lip - rotated;
        dx = (poseCenter.dx - rect.center.dx) * k;
        dy = (poseCenter.dy - rect.center.dy) * k;
        // Beim Kippen und Zurückstellen schwappt die Flüssigkeit.
        wave = 0.9 * sin(pi * goRaw) + 0.7 * sin(pi * backRaw);
        wavePhase = t * 22;
      } else {
        layers = _layersOf(before.tubes[i], add: (pour.color, flowed));
        complete = f >= 1 && state.isComplete(i);
      }
    }

    return Positioned(
      left: rect.left + dx,
      top: rect.top + dy,
      width: w,
      height: h,
      child: Transform.rotate(
        angle: angle,
        child: GestureDetector(
          key: ValueKey('tube-$i'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _tap(i),
          child: CustomPaint(
            painter: TubePainter(
              layers: layers,
              capacity: state.capacity,
              symbols: widget.progress.symbols,
              complete: complete,
              selected: _game.selected == i,
              tilt: angle,
              wave: wave,
              wavePhase: wavePhase,
            ),
          ),
        ),
      ),
    );
  }

  /// Schichten eines Glases, optional mit abgegossener oder hinzukommender
  /// Menge (für die Animation).
  List<Layer> _layersOf(List<int> tube,
      {double remove = 0, (int, double)? add}) {
    final layers = <Layer>[];
    for (final c in tube) {
      if (layers.isNotEmpty && layers.last.color == c) {
        layers[layers.length - 1] = (color: c, amount: layers.last.amount + 1);
      } else {
        layers.add((color: c, amount: 1));
      }
    }
    if (remove > 0 && layers.isNotEmpty) {
      final last = layers.removeLast();
      final left = last.amount - remove;
      if (left > 0.001) layers.add((color: last.color, amount: left));
    }
    if (add != null && add.$2 > 0) {
      if (layers.isNotEmpty && layers.last.color == add.$1) {
        layers[layers.length - 1] =
            (color: add.$1, amount: layers.last.amount + add.$2);
      } else {
        layers.add((color: add.$1, amount: add.$2));
      }
    }
    return layers;
  }

  /// Wo die untere Kante der Glasöffnung beim Gießen sitzt.
  Offset _pourMouthAt(Rect target, double w, double dir) =>
      Offset(target.center.dx - dir * w * 0.1, target.top - w * 0.6);

  Offset _pourMouth(Rect source, Rect target, double w, double h) {
    final dir = target.center.dx >= source.center.dx ? 1.0 : -1.0;
    return _pourMouthAt(target, w, dir);
  }

  /// Höhe der Flüssigkeitsoberfläche im Zielglas (für den Strahl).
  double _surfaceY(Rect target, double w, double h, Pour pour) {
    final before = _before!;
    final stroke = w * 0.07;
    final unit = (h - TubePainter.headroom(w) - stroke) / before.capacity;
    final t = _pourCtrl.value;
    final f = ((t - 0.3) / 0.45).clamp(0.0, 1.0);
    final filled = before.tubes[pour.to].length +
        pour.amount * Curves.easeInOut.transform(f);
    return target.bottom - stroke - unit * filled;
  }

  Widget _buildSolved() {
    final hasNext = widget.level.number < labLevels.length;
    return FinishPanel(
      key: _finish.panelKey,
      title: 'Alles sortiert!',
      award: FinishStars(stars: _game.stars, sound: widget.sound),
      note: '${_game.moves} Züge',
      actions: [
        if (hasNext) (label: 'Nächstes Level', onTap: _nextLevel),
        (label: 'Nochmal', onTap: _restart),
        (label: 'Zur Übersicht', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Der Flüssigkeitsstrahl von der Glasöffnung in das Zielglas.
class _StreamPainter extends CustomPainter {
  _StreamPainter({
    required this.pour,
    required this.t,
    required this.mouth,
    required this.target,
    required this.surface,
    required this.width,
  });

  final Pour pour;
  final double t;
  final Offset mouth;
  final Rect target;
  final double surface;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (t < 0.28 || t > 0.8) return;
    // Strahl wächst am Anfang und reißt am Ende von oben her ab.
    final grow = Curves.easeIn.transform(((t - 0.28) / 0.07).clamp(0.0, 1.0));
    final end = ((0.8 - t) / 0.07).clamp(0.0, 1.0);
    final x = target.center.dx;
    final top = mouth.dy + (surface - mouth.dy) * (1 - end);
    final bottom = mouth.dy + (surface - mouth.dy) * grow;
    final color = labColors[pour.color % labColors.length];

    // Verjüngter, leicht zitternder Strahl (fällt schneller, wird dünner).
    final path = Path();
    const steps = 14;
    final left = <Offset>[];
    final right = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final k = i / steps;
      final y = top + (bottom - top) * k;
      final fall = (y - mouth.dy) / max(1, surface - mouth.dy);
      final cx = mouth.dx +
          (x - mouth.dx) * min(1, fall * 2.5) +
          sin(t * 60 + k * 9) * width * 0.08 * fall;
      final half = width * (0.55 - 0.2 * fall);
      left.add(Offset(cx - half, y));
      right.add(Offset(cx + half, y));
    }
    path.moveTo(left.first.dx, left.first.dy);
    for (final p in left.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    for (final p in right.reversed) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
    // Glanzlinie im Strahl
    canvas.drawLine(
      Offset(left.first.dx + width * 0.35, top),
      Offset(x - width * 0.05, bottom),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = width * 0.12
        ..strokeCap = StrokeCap.round,
    );

    // Kleine Spritzer, wo der Strahl auf die Oberfläche trifft.
    if (grow >= 1) {
      final drop = Paint()..color = color;
      for (var i = 0; i < 4; i++) {
        final phase = (t * 9 + i * 0.25) % 1.0;
        final side = i.isEven ? -1.0 : 1.0;
        final dx = side * width * (0.6 + 1.2 * phase);
        final dy = -width * 1.6 * phase * (1 - phase) * 2;
        canvas.drawCircle(
          Offset(x + dx, surface + dy),
          width * 0.16 * (1 - phase),
          drop,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_StreamPainter old) => true;
}
