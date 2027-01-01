import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/level_finish.dart';
import 'slide_game.dart';
import 'slide_levels.dart';
import 'slide_progress.dart';

/// Hintergrund des Schiebepuzzles.
const slideBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0D2137), Color(0xFF1F4E79)],
);

/// Farben der Zahlen-Plättchen: eine Farbe pro Zeile (wie im Hunderterfeld,
/// jede Zeile ein Zehner).
const rowColors = [
  Color(0xFFEF5350),
  Color(0xFFFFA726),
  Color(0xFFFFD54F),
  Color(0xFF9CCC65),
  Color(0xFF26A69A),
  Color(0xFF29B6F6),
  Color(0xFF5C6BC0),
  Color(0xFFAB47BC),
  Color(0xFFEC407A),
  Color(0xFF8D6E63),
];

/// Lädt ein Bild aus den Assets als ui.Image (zum Zerschneiden).
Future<ui.Image> loadAssetImage(String asset) {
  final completer = Completer<ui.Image>();
  final stream = AssetImage(asset).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (info, _) {
      completer.complete(info.image);
      stream.removeListener(listener);
    },
    onError: (e, s) {
      completer.completeError(e, s);
      stream.removeListener(listener);
    },
  );
  stream.addListener(listener);
  return completer.future;
}

/// Spielbildschirm für Zahlen- und Bild-Puzzles.
class SlideGameScreen extends StatefulWidget {
  const SlideGameScreen.numbers({
    super.key,
    required this.size,
    required this.progress,
    required this.sound,
  })  : picture = null,
        pictureNumber = null;

  const SlideGameScreen.picture({
    super.key,
    required PictureLevel this.picture,
    required int this.pictureNumber,
    required this.progress,
    required this.sound,
  }) : size = 0;

  final int size;
  final PictureLevel? picture;
  final int? pictureNumber;
  final SlideProgress progress;
  final SoundService sound;

  bool get isPicture => picture != null;
  int get boardSize => picture?.size ?? size;

  @override
  State<SlideGameScreen> createState() => _SlideGameScreenState();
}

class _SlideGameScreenState extends State<SlideGameScreen>
    with SingleTickerProviderStateMixin {
  late SlideGame _game;
  late final LevelFinish _finish;
  ui.Image? _image;
  Timer? _clock;
  bool _showNumbers = false;
  bool _newRecord = false;

  @override
  void initState() {
    super.initState();
    _game = SlideGame(widget.boardSize);
    _finish = LevelFinish(widget.sound, vsync: this);
    final picture = widget.picture;
    if (picture != null) {
      loadAssetImage(picture.asset).then((img) {
        if (mounted) setState(() => _image = img);
      });
    }
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_game.started && !_game.isSolved && mounted) setState(() {});
    });
    widget.sound.music(on: true);
  }

  @override
  void dispose() {
    _clock?.cancel();
    _finish.dispose();
    _game.dispose();
    widget.sound.music(on: false);
    widget.sound.stopSpeaking();
    super.dispose();
  }

  void _tap(int pos) {
    if (_game.isSolved) return _finish.skip();
    final tile = _game.board.tiles[pos];
    final moved = _game.tap(pos);
    if (moved == 0) return;
    widget.sound.play(Sfx.aim);
    if (!widget.isPicture && widget.progress.readAloud) {
      widget.sound.say('$tile', interrupt: true);
    }
    if (_game.isSolved) _onSolved();
  }

  void _onSolved() {
    widget.sound.music(on: false);
    if (widget.isPicture) {
      widget.progress
          .completePicture(widget.pictureNumber!, _game.pictureStars);
    } else {
      _newRecord = widget.progress
          .addNumberResult(widget.size, _game.moves, _game.seconds);
    }
    _finish.start();
    setState(() {});
  }

  void _toggleNumbers() {
    setState(() => _showNumbers = !_showNumbers);
    if (_showNumbers) _game.markNumbersUsed();
  }

  void _restart() {
    _finish.reset();
    setState(() {
      _game.dispose();
      _game = SlideGame(widget.boardSize);
      _newRecord = false;
      _showNumbers = false;
    });
    widget.sound.music(on: true);
  }

  void _nextPicture() {
    final next = widget.pictureNumber!; // Index des nächsten Levels
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SlideGameScreen.picture(
          picture: pictureLevels[next],
          pictureNumber: next + 1,
          progress: widget.progress,
          sound: widget.sound,
        ),
      ),
    );
  }

  String get _title => widget.picture?.title ?? _numberTitle(widget.size);

  static String _numberTitle(int size) =>
      size == 10 ? 'Hunderterbrett' : '$size×$size · 1–${size * size - 1}';

  static String _time(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: slideBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([_game, widget.progress, _finish]),
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) => _buildLayout(c),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BoxConstraints c) {
    final w = c.maxWidth;
    final h = c.maxHeight;
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    final landscape = w > h * 1.1;
    Widget board(double size) => _Board(
          game: _game,
          size: size,
          image: _image,
          isPicture: widget.isPicture,
          showNumbers: !widget.isPicture || _showNumbers,
          finish: _finish,
          onTap: _tap,
        );
    if (landscape) {
      final boardSize = min(h - 2 * pad, w * 0.62);
      return Padding(
        padding: EdgeInsets.all(pad),
        child: Row(
          // Infos links (mit Zurück-Knopf oben links), Spielfeld rechts.
          children: [
            Expanded(child: _buildPanel(unit)),
            SizedBox(width: pad * 1.5),
            board(boardSize),
          ],
        ),
      );
    }
    final boardSize = min(w - 2 * pad, h * 0.62);
    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          _buildHeader(unit),
          SizedBox(height: unit * 2),
          board(boardSize),
          SizedBox(height: unit * 2),
          Expanded(child: _buildSide(unit)),
        ],
      ),
    );
  }

  /// Züge, Vorlage und Schalter, am Ende an derselben Stelle das Ergebnis.
  Widget _buildSide(double unit) => _finish.showResult
      ? _buildSolved()
      : SingleChildScrollView(child: _buildInfo(unit));

  Widget _buildPanel(double unit) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(unit),
          SizedBox(height: unit * 3),
          Expanded(child: _buildSide(unit)),
        ],
      );

  Widget _buildHeader(double unit) => Row(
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
                _title,
                style: TextStyle(
                  fontSize: unit * 5.5,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      );

  Widget _buildInfo(double unit) {
    final text = TextStyle(fontSize: unit * 3.4, color: Colors.white);
    final picture = widget.picture;
    final record =
        picture == null ? widget.progress.recordFor(widget.size) : null;
    Widget stat(IconData icon, String value) => Padding(
          padding: EdgeInsets.only(right: unit * 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white70, size: unit * 4.5),
              SizedBox(width: unit),
              Text(
                value,
                style: TextStyle(
                  fontSize: unit * 4.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            stat(Icons.swap_horiz_rounded, '${_game.moves}'),
            stat(Icons.timer_outlined, _time(_game.seconds)),
          ],
        ),
        if (record != null) ...[
          SizedBox(height: unit),
          Text(
            'Rekord: ${record.moves} Züge in ${_time(record.seconds)}',
            style: text.copyWith(color: Colors.white70),
          ),
        ],
        SizedBox(height: unit * 2.5),
        if (picture != null) ...[
          // Vorlage: das fertige Bild klein daneben
          ClipRRect(
            borderRadius: BorderRadius.circular(unit * 2),
            child: SizedBox(
              width: unit * 30,
              height: unit * 30,
              child: _image == null
                  ? const ColoredBox(color: Colors.white10)
                  : RawImage(image: _image, fit: BoxFit.cover),
            ),
          ),
          SizedBox(height: unit),
          Text(
            '${picture.region} · ${picture.credit}',
            style: text.copyWith(fontSize: unit * 2.4, color: Colors.white54),
          ),
          SizedBox(height: unit * 2),
          _switchRow(unit, 'Zahlen auf den Bildteilen', _showNumbers,
              (_) => _toggleNumbers()),
        ] else ...[
          Text(
            'Schiebe die Zahlen in die richtige Reihenfolge: '
            'von 1 oben links bis ${widget.size * widget.size - 1}, '
            'die Lücke bleibt unten rechts.',
            style: text,
          ),
          SizedBox(height: unit * 2),
          _switchRow(unit, 'Zahlen vorlesen', widget.progress.readAloud,
              (v) => widget.progress.readAloud = v),
        ],
        SizedBox(height: unit * 2),
        FilledButton.tonalIcon(
          onPressed: _restart,
          icon: Icon(Icons.shuffle_rounded, size: unit * 4.5),
          label: Text(
            'Neu mischen',
            style: TextStyle(fontSize: unit * 3.4, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _switchRow(double unit, String label, bool value,
          ValueChanged<bool> onChanged) =>
      Row(
        children: [
          Switch(value: value, onChanged: onChanged),
          SizedBox(width: unit),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: unit * 3.4, color: Colors.white),
            ),
          ),
        ],
      );

  Widget _buildSolved() {
    final picture = widget.isPicture;
    final hasNext = picture && widget.pictureNumber! < pictureLevels.length;
    final moves = '${_game.moves} Züge';
    final time = _time(_game.seconds);
    final record = widget.progress.recordFor(widget.size);
    return FinishPanel(
      key: _finish.panelKey,
      title: 'Geschafft!',
      // Im Zahlen-Modus gibt es keine Sterne, dort zählt der Rekord.
      award: picture
          ? FinishStars(stars: _game.pictureStars, sound: widget.sound)
          : _MovesAndTime(moves: moves, time: time),
      note: picture
          ? '$moves in $time'
          : _newRecord
              ? 'Neuer Rekord!'
              : record == null
                  ? null
                  : 'Rekord: ${record.moves} Züge in ${_time(record.seconds)}',
      actions: [
        if (hasNext) (label: 'Nächstes Bild', onTap: _nextPicture),
        (label: 'Nochmal', onTap: _restart),
        (label: 'Zur Übersicht', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Züge und Zeit groß an der Stelle der Sterne.
class _MovesAndTime extends StatelessWidget {
  const _MovesAndTime({required this.moves, required this.time});

  final String moves;
  final String time;

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.amber, size: 34),
            const SizedBox(width: 10),
            Text(
              text,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ],
        );
    return FittedBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(Icons.swap_horiz_rounded, moves),
          line(Icons.timer_outlined, time),
        ],
      ),
    );
  }
}

/// Das Brett: Plättchen gleiten animiert an ihre neue Position.
class _Board extends StatelessWidget {
  const _Board({
    required this.game,
    required this.size,
    required this.image,
    required this.isPicture,
    required this.showNumbers,
    required this.finish,
    required this.onTap,
  });

  final SlideGame game;
  final double size;
  final ui.Image? image;
  final bool isPicture;
  final bool showNumbers;
  final LevelFinish finish;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final n = game.size;
    final gap = size * 0.006 + 1;
    final cell = (size - gap * (n + 1)) / n;
    final board = game.board;
    final positions = <int, int>{
      for (var pos = 0; pos < board.tiles.length; pos++) board.tiles[pos]: pos,
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(size * 0.025),
      ),
      child: Stack(
        children: [
          for (var tile = 1; tile < n * n; tile++)
            AnimatedPositioned(
              key: ValueKey(tile),
              duration: const Duration(milliseconds: 110),
              curve: Curves.easeOut,
              left: gap + (positions[tile]! % n) * (cell + gap),
              top: gap + (positions[tile]! ~/ n) * (cell + gap),
              width: cell,
              height: cell,
              child: GestureDetector(
                onTapDown: (_) => onTap(positions[tile]!),
                // Am Ende leuchten die Zahlen der Reihe nach auf.
                child: AnimatedBuilder(
                  animation: finish.glow,
                  builder: (context, child) => Transform.scale(
                    scale: isPicture
                        ? 1
                        : 1 + 0.12 * finish.glowOf(tile - 1, n * n - 1),
                    child: child,
                  ),
                  child: _Tile(
                    tile: tile,
                    n: n,
                    cell: cell,
                    home: board.isHome(positions[tile]!),
                    image: isPicture ? image : null,
                    showNumber: showNumbers,
                    solved: game.isSolved,
                  ),
                ),
              ),
            ),
          // Geschafft: Das letzte Bildteil füllt die Lücke.
          if (isPicture && game.isSolved && image != null)
            Positioned(
              left: gap + (n - 1) * (cell + gap),
              top: gap + (n - 1) * (cell + gap),
              width: cell,
              height: cell,
              child: CustomPaint(painter: _PicturePiece(image!, n * n, n)),
            ),
          // Zur Feier wird daraus das ganze Bild, ohne Fugen und Zahlen.
          if (isPicture && image != null)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity:
                      finish.isPlaying || finish.phase == FinishPhase.solved
                          ? 0
                          : 1,
                  duration: Duration(milliseconds: finish.isPlaying ? 0 : 500),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(size * 0.025),
                    child: CustomPaint(painter: _PicturePiece(image!, 1, 1)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.tile,
    required this.n,
    required this.cell,
    required this.home,
    required this.image,
    required this.showNumber,
    required this.solved,
  });

  final int tile;
  final int n;
  final double cell;
  final bool home;
  final ui.Image? image;
  final bool showNumber;
  final bool solved;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(cell * (image == null ? 0.16 : 0.08));
    final homeRow = (tile - 1) ~/ n;
    if (image == null) {
      final color = rowColors[homeRow % rowColors.length];
      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: color,
          borderRadius: radius,
          border: Border.all(
            color: home ? Colors.white : Colors.black.withValues(alpha: 0.15),
            width: max(1.5, cell * (home ? 0.06 : 0.03)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: cell * 0.06,
              offset: Offset(0, cell * 0.03),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          '$tile',
          style: TextStyle(
            fontSize: cell * (tile >= 10 ? 0.42 : 0.5),
            fontWeight: FontWeight.w900,
            color: const Color(0xFF1B2631),
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: solved ? BorderRadius.zero : radius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _PicturePiece(image!, tile, n)),
          if (showNumber)
            Align(
              alignment: Alignment.topLeft,
              child: Container(
                margin: EdgeInsets.all(cell * 0.06),
                padding: EdgeInsets.symmetric(horizontal: cell * 0.06),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(cell * 0.08),
                ),
                child: Text(
                  '$tile',
                  style: TextStyle(
                    fontSize: cell * 0.24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Zeichnet den passenden Ausschnitt des Fotos für ein Plättchen.
/// Das Foto wird mittig quadratisch zugeschnitten.
class _PicturePiece extends CustomPainter {
  _PicturePiece(this.image, this.tile, this.n);

  final ui.Image image;
  final int tile;
  final int n;

  @override
  void paint(Canvas canvas, Size size) {
    final side = min(image.width, image.height).toDouble();
    final left = (image.width - side) / 2;
    final top = (image.height - side) / 2;
    final piece = side / n;
    final home = tile - 1;
    final src = Rect.fromLTWH(
      left + (home % n) * piece,
      top + (home ~/ n) * piece,
      piece,
      piece,
    );
    canvas.drawImageRect(
      image,
      src,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_PicturePiece old) =>
      old.image != image || old.tile != tile || old.n != n;
}
