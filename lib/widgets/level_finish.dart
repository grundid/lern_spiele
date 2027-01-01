import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';

/// Abschnitte am Ende eines Levels.
enum FinishPhase {
  /// Es wird noch gespielt.
  playing,

  /// Gerade gelöst: kurze Ruhe, damit z. B. das letzte Wort zu hören ist.
  solved,

  /// Der Jingle läuft, das Spielfeld feiert sein Ergebnis.
  celebrating,

  /// Das [FinishPanel] ist da und bleibt, bis das Kind weitertippt.
  result,
}

/// Gemeinsamer Ablauf am Ende eines Levels: Das gelöste Spielfeld bleibt
/// sichtbar, der Jingle spielt, danach kommt das [FinishPanel].
///
/// Gespeichert wird hier nichts – das macht das Spiel sofort beim Lösen.
class LevelFinish extends ChangeNotifier {
  LevelFinish(this.sound, {required TickerProvider vsync})
      : _glow = AnimationController(vsync: vsync, duration: celebration);

  final SoundService sound;
  final AnimationController _glow;

  /// Läuft während der Feier einmal von 0 bis 1, damit das Spielfeld sein
  /// Ergebnis zeigen kann; siehe [glowOf]. Ruht bei reduzierter Bewegung.
  Animation<double> get glow => _glow;

  /// Pause zwischen dem letzten Zug und dem Jingle.
  static const jingleDelay = Duration(milliseconds: 600);

  /// So lange gehört der Bildschirm dem Spielfeld, bevor das Ergebnis kommt.
  static const celebration = Duration(milliseconds: 1400);

  FinishPhase _phase = FinishPhase.playing;
  FinishPhase get phase => _phase;
  bool get isPlaying => _phase == FinishPhase.playing;
  bool get showResult => _phase == FinishPhase.result;

  Timer? _timer;

  /// Wie stark Teil [i] von [count] gerade aufleuchtet, 0 bis 1: einer nach
  /// dem anderen, etwas überlappend.
  double glowOf(int i, int count) {
    const width = 0.3;
    final start = (1 - width) * i / max(1, count - 1);
    final t = (_glow.value - start) / width;
    return t <= 0 || t >= 1 ? 0 : sin(pi * t);
  }

  /// Hält das Ergebnis beim Drehen des Geräts am Leben, sonst würden die
  /// Sterne noch einmal landen. Neu für jeden Durchgang.
  GlobalKey panelKey = GlobalKey();

  void start() {
    if (!isPlaying) return;
    panelKey = GlobalKey();
    _set(FinishPhase.solved);
    _timer = Timer(jingleDelay, () {
      sound.play(Sfx.jingle);
      _timer = Timer(celebration, () => _set(FinishPhase.result));
      if (!_reduceMotion) _glow.forward(from: 0);
      _set(FinishPhase.celebrating);
    });
  }

  /// Ergebnis sofort zeigen. Direkt nach dem Lösen noch ohne Wirkung,
  /// damit ein schneller letzter Tipp nichts überspringt.
  void skip() {
    if (_phase != FinishPhase.celebrating) return;
    _timer?.cancel();
    _set(FinishPhase.result);
  }

  /// Zurück auf Anfang, z. B. bei „Nochmal“.
  void reset() {
    _timer?.cancel();
    _set(FinishPhase.playing);
  }

  void _set(FinishPhase phase) {
    if (phase == _phase) return;
    if (phase != FinishPhase.celebrating) _glow.reset();
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _glow.dispose();
    super.dispose();
  }
}

/// Möchte das Gerät weniger Bewegung zeigen? iOS und Android melden das
/// über verschiedene Schalter.
bool get _reduceMotion {
  final features =
      WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
  return features.disableAnimations || features.reduceMotion;
}

/// Ein Knopf im [FinishPanel].
typedef FinishAction = ({String label, VoidCallback onTap});

/// Das Ergebnis neben oder unter dem Spielfeld. Füllt den Platz, den es
/// bekommt: hochkant alles untereinander, quer die Knöpfe daneben.
///
/// Was gewonnen wurde, kommt als [award] von außen, z. B. [FinishStars].
/// Der erste Knopf ist hervorgehoben.
class FinishPanel extends StatefulWidget {
  const FinishPanel({
    super.key,
    required this.title,
    required this.award,
    required this.actions,
    this.note,
  });

  final String title;
  final String? note;
  final Widget award;
  final List<FinishAction> actions;

  /// So lange reagieren die Knöpfe nach dem Erscheinen noch nicht: Der
  /// letzte schnelle Tipp im Spiel soll keinen davon treffen.
  static const lockTime = Duration(milliseconds: 600);

  @override
  State<FinishPanel> createState() => _FinishPanelState();
}

class _FinishPanelState extends State<FinishPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  )..forward();
  late final CurvedAnimation _curve =
      CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic);

  /// Gesperrt am Anfang und wieder nach dem ersten Tipp, damit ein
  /// Doppeltipp nicht zwei Seiten weit springt.
  bool _locked = true;
  late final Timer _unlock = Timer(
    FinishPanel.lockTime,
    () => setState(() => _locked = false),
  );

  @override
  void initState() {
    super.initState();
    _unlock;
  }

  @override
  void dispose() {
    _unlock.cancel();
    _curve.dispose();
    _enter.dispose();
    super.dispose();
  }

  void _tap(VoidCallback onTap) {
    if (_locked) return;
    setState(() => _locked = true);
    onTap();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Beide Anordnungen in Einheiten; es gewinnt die größere. Nebeneinander
      // werden die Knöpfe höher, darum zählt es bei fast gleicher Größe mehr.
      final tall = min(c.maxWidth / 96, c.maxHeight / 102);
      final wide = min(c.maxWidth / 158, c.maxHeight / 54);
      final sideBySide = wide > tall * 0.9;
      final u = min(sideBySide ? wide : tall, 5.5);
      final result = _buildResult(u);
      // Neben dem Ergebnis ist in der Höhe oft noch Luft: Auf kleinen
      // Handys werden die Knöpfe damit groß genug für Kinderfinger.
      final n = widget.actions.length;
      final room = (c.maxHeight - (n - 1) * u * 2) / n;
      final buttons =
          _buildButtons(u, sideBySide ? max(u * 14, min(48.0, room)) : u * 14);
      return Center(
        child: FadeTransition(
          opacity: _curve,
          child: SlideTransition(
            position: Tween(
              begin: _reduceMotion ? Offset.zero : const Offset(0, 0.12),
              end: Offset.zero,
            ).animate(_curve),
            child: Flex(
              direction: sideBySide ? Axis.horizontal : Axis.vertical,
              mainAxisSize: MainAxisSize.min,
              children: [
                result,
                SizedBox.square(dimension: u * 4),
                buttons,
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _line(String text, double width, double height, TextStyle style) =>
      SizedBox(
        width: width,
        height: height,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: style),
        ),
      );

  Widget _buildResult(double u) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _line(
            widget.title,
            u * 94,
            u * 10,
            TextStyle(
              fontSize: u * 7.5,
              height: 1.1,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          SizedBox(height: u * 2),
          SizedBox(width: u * 90, height: u * 28, child: widget.award),
          if (widget.note case final note?)
            _line(note, u * 94, u * 8,
                TextStyle(fontSize: u * 4.6, color: Colors.white)),
        ],
      );

  Widget _buildButtons(double u, double height) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, action) in widget.actions.indexed) ...[
            if (i > 0) SizedBox(height: u * 2),
            SizedBox(
              width: u * 58,
              height: height,
              child: FilledButton(
                onPressed: () => _tap(action.onTap),
                style: FilledButton.styleFrom(
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.symmetric(horizontal: u * 3),
                  backgroundColor:
                      i == 0 ? Colors.amber : const Color(0xFF2F6F86),
                  foregroundColor:
                      i == 0 ? const Color(0xFF3E2723) : Colors.white,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    action.label,
                    style: TextStyle(
                        fontSize: height * 0.385, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ],
      );
}

/// Drei Plätze, auf denen nacheinander die gewonnenen Sterne landen: groß
/// herein, kurz nachfedern, Funken. Jeder klingt höher als der vorige. Bei
/// allen dreien hüpfen sie zum Schluss noch einmal.
class FinishStars extends StatefulWidget {
  const FinishStars({super.key, required this.stars, required this.sound});

  final int stars;
  final SoundService sound;

  static const count = 3;

  /// Wann Stern [i] aufschlägt, gerechnet ab dem Erscheinen.
  static Duration impact(int i) =>
      Duration(milliseconds: _first + i * _gap + _hit);

  static const _first = 300;
  static const _gap = 500;
  static const _hit = 275;
  static const _land = 500;
  static const _hopGap = 110;
  static const _hop = 500;
  static const _total =
      _first + (count - 1) * (_gap + _hopGap) + _land + 150 + _hop + 200;

  @override
  State<FinishStars> createState() => _FinishStarsState();
}

class _FinishStarsState extends State<FinishStars>
    with SingleTickerProviderStateMixin {
  // „preserve“: Auch bei reduzierter Bewegung sollen die Töne
  // nacheinander kommen.
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: FinishStars._total),
    animationBehavior: AnimationBehavior.preserve,
  );
  int _landed = 0;

  static const _sounds = [Sfx.star, Sfx.star2, Sfx.star3];

  @override
  void initState() {
    super.initState();
    _time
      ..addListener(_playSounds)
      ..forward();
  }

  void _playSounds() {
    final ms = _time.value * FinishStars._total;
    while (_landed < min(widget.stars, FinishStars.count) &&
        ms >= FinishStars.impact(_landed).inMilliseconds) {
      widget.sound.play(_sounds[_landed++]);
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${widget.stars} von ${FinishStars.count} Sternen',
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _StarsPainter(_time, widget.stars, still: _reduceMotion),
        ),
      ),
    );
  }
}

class _StarsPainter extends CustomPainter {
  _StarsPainter(this.time, this.stars, {required this.still})
      : super(repaint: time);

  final Animation<double> time;
  final int stars;

  /// Ohne Flug, Funken und Hüpfen.
  final bool still;

  static const _sparks = 14;
  static const _curve = Cubic(0.5, 0, 0.8, 0.5);

  /// Fünfzackiger Stern mit Radius 1 um den Nullpunkt.
  static final Path _star = () {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 1.0 : 0.48;
      final a = -pi / 2 + i * pi / 5;
      i == 0
          ? path.moveTo(r * cos(a), r * sin(a))
          : path.lineTo(r * cos(a), r * sin(a));
    }
    return path..close();
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final ms = time.value * FinishStars._total;
    final slot = min(size.height, size.width / 3.2);
    final radius = slot * 0.48;
    Offset center(int i) => Offset(
          size.width / 2 + (i - 1) * slot * 1.08,
          size.height / 2 + slot * 0.04,
        );

    for (var i = 0; i < FinishStars.count; i++) {
      _draw(canvas, center(i), radius, const Color(0xFF16385A),
          const Color(0xFF3F7391));
    }
    for (var i = 0; i < min(stars, FinishStars.count); i++) {
      final t = ms - FinishStars._first - i * FinishStars._gap;
      if (t <= 0) continue;
      if (still) {
        if (t >= FinishStars._hit) {
          _draw(
              canvas, center(i), radius, Colors.amber, const Color(0xFFFF8F00));
        }
        continue;
      }
      _paintSparks(canvas, center(i), slot, (t - FinishStars._hit) / 650);
      final (scale, turn, opacity) = _landing(t / FinishStars._land);
      final hop = stars < FinishStars.count ? 0.0 : _hop(ms, i);
      _draw(
        canvas,
        center(i) - Offset(0, slot * 0.15 * hop),
        radius * scale * (1 + 0.06 * hop),
        Colors.amber.withValues(alpha: opacity),
        const Color(0xFFFF8F00).withValues(alpha: opacity),
        turn: turn,
      );
    }
  }

  /// Größe, Drehung (Grad) und Deckkraft beim Landen, [t] von 0 bis 1.
  static (double, double, double) _landing(double t) {
    const frames = [
      (0.0, 3.2, -50.0),
      (0.55, 0.82, 6.0),
      (0.75, 1.14, -3.0),
      (1.0, 1.0, 0.0),
    ];
    if (t >= 1) return (1, 0, 1);
    final i = frames.lastIndexWhere((f) => f.$1 <= t);
    final (t0, s0, r0) = frames[i];
    final (t1, s1, r1) = frames[i + 1];
    final k = _curve.transform((t - t0) / (t1 - t0));
    return (s0 + (s1 - s0) * k, r0 + (r1 - r0) * k, i == 0 ? k : 1);
  }

  /// Der Freudenhüpfer von Stern [i], 0 bis 1.
  static double _hop(double ms, int i) {
    const start = FinishStars._first +
        (FinishStars.count - 1) * FinishStars._gap +
        FinishStars._land +
        150;
    final t = (ms - start - i * FinishStars._hopGap) / FinishStars._hop;
    return t <= 0 || t >= 1 ? 0 : sin(pi * t);
  }

  void _paintSparks(Canvas canvas, Offset center, double slot, double t) {
    if (t <= 0 || t >= 1) return;
    final way = Curves.easeOut.transform(t);
    final paint = Paint()
      ..color = const Color(0xFFFFE082).withValues(alpha: 1 - way);
    for (var k = 0; k < _sparks; k++) {
      canvas.drawCircle(
        center + Offset.fromDirection(k * 2 * pi / _sparks, slot * 0.9 * way),
        slot * 0.04 * (1 - 0.7 * way),
        paint,
      );
    }
  }

  void _draw(
      Canvas canvas, Offset center, double radius, Color fill, Color edge,
      {double turn = 0}) {
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(turn * pi / 180)
      ..scale(radius)
      ..drawPath(_star, Paint()..color = fill)
      ..drawPath(
        _star,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.1
          ..strokeJoin = StrokeJoin.round
          ..color = edge,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_StarsPainter old) =>
      old.stars != stars || old.still != still;
}
