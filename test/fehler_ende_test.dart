import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/buchstaben/letter_levels.dart';
import 'package:ein_mal_eins/farbenlabor/lab_game_screen.dart';
import 'package:ein_mal_eins/farbenlabor/lab_levels.dart';
import 'package:ein_mal_eins/farbenlabor/lab_progress.dart';
import 'package:ein_mal_eins/mengenmagnet/blob_painter.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_game_screen.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_levels.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_progress.dart';
import 'package:ein_mal_eins/nachspuren/trace_progress.dart';
import 'package:ein_mal_eins/nachspuren/trace_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Das Schreibblatt: die Fläche, die auf Finger reagiert.
final _sheet = find.byWidgetPredicate((w) =>
    w is Listener && w.onPointerMove != null && w.onPointerCancel != null);

/// Wartet, bis die Spuren gerastert sind (echte Bilder, echte Zeit).
Future<void> _raster(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
}

/// Spurt [letter] in allen vier Feldern genau nach.
Future<void> _traceAll(WidgetTester tester, String letter) async {
  await _raster(tester);
  final rect = tester.getRect(_sheet.first);
  final layout = TraceLayout(rect.width / 2);
  final (target, dot) = (await tester.runAsync(() async => (
        await layout.buildTarget(letter),
        await layout.buildStartDot(letter),
      )))!;
  const n = TraceLayout.cells;
  for (var field = 0; field < traceRepeats; field++) {
    final origin = rect.topLeft +
        Offset((field % 2) * 1.0, (field ~/ 2) * 1.0) * layout.size;
    final open = [
      for (var y = 0; y < n; y += 2)
        for (var x = 0; x < n; x += 2)
          if (target[y * n + x]) Offset(x + 0.5, y + 0.5),
    ];
    var at = dot!.center;
    var pen = await tester.startGesture(origin + at * layout.cell);
    while (open.isNotEmpty) {
      final next =
          open.reduce((a, b) => (a - at).distance <= (b - at).distance ? a : b);
      open.remove(next);
      if ((next - at).distance > 5) {
        await pen.up();
        pen = await tester.startGesture(origin + next * layout.cell);
      } else {
        await pen.moveTo(origin + next * layout.cell);
      }
      at = next;
    }
    await pen.up();
    await tester.pump();
  }
}

void main() {
  setUpAll(() async {
    for (final (family, file) in [
      ('Grundschrift', 'Regular'),
      ('GrundschriftPunkt', 'Punkt'),
    ]) {
      await (FontLoader(family)
            ..addFont(rootBundle.load('assets/fonts/Grundschrift-$file.otf')))
          .load();
    }
  });

  final l = letterLevels.firstWhere((l) => l.upper == 'L');

  Future<TraceProgress> traced(WidgetTester tester, List<Sfx> played) async {
    _size(tester, const Size(1180, 820));
    final progress = TraceProgress.inMemory();
    await tester.pumpWidget(MaterialApp(
      home: TraceScreen(
        level: l,
        progress: progress,
        sound: SoundService.disabled()..onPlay = played.add,
      ),
    ));
    await _traceAll(tester, l.upper);
    expect(progress.starsFor(l.number), 0);
    await tester.pump(const Duration(milliseconds: 3600));
    await _traceAll(tester, l.lower);
    return progress;
  }

  testWidgets('Nachspuren: Sterne sind sofort gespeichert', (tester) async {
    final progress = await traced(tester, []);
    expect(progress.starsFor(l.number), greaterThan(0));
    // Wer jetzt zurückgeht, behält sie.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(progress.starsFor(l.number), greaterThan(0));
  });

  testWidgets('Nachspuren: erst das fertige Blatt, dann das Ergebnis',
      (tester) async {
    final played = <Sfx>[];
    await traced(tester, played);
    played.clear();
    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.text('Nochmal'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Nochmal'), findsOneWidget);
    expect(played, [Sfx.levelDone]);
    // „Nochmal“ bricht die ausstehenden Sterntöne ab.
    await tester.tap(find.text('Nochmal'));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Nochmal'), findsNothing);
    expect(played, [Sfx.levelDone]);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [
    Size(820, 1180), Size(768, 1024), Size(402, 874), Size(375, 667), //
    Size(1180, 820), Size(667, 375),
  ]) {
    testWidgets('Farbenlabor: Werkzeugleiste passt auf $size', (tester) async {
      _size(tester, size);
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Grundschrift'),
        home: LabGameScreen(
          level: labLevels.last,
          progress: LabProgress.inMemory(),
          sound: SoundService.disabled(),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (final label in ['Zurück', 'Neu', 'Glas']) {
        final button = find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w is FilledButton));
        final rect = tester.getRect(button);
        expect(rect.right, lessThanOrEqualTo(size.width));
        expect(rect.height, greaterThanOrEqualTo(28), reason: label);
      }
    });
  }

  testWidgets('Mengenmagnet: Balken sind gefüllt', (tester) async {
    _size(tester, const Size(1180, 820));
    await tester.pumpWidget(MaterialApp(
      home: MagnetGameScreen(
        level: magnetLevels[2],
        progress: MagnetProgress.inMemory(),
        sound: SoundService.disabled(),
        seed: 1,
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = (tester
            .widget<CustomPaint>(find.byWidgetPredicate(
                (w) => w is CustomPaint && w.painter is MagnetFieldPainter))
            .painter! as MagnetFieldPainter)
        .game;
    game.pairsDone = game.level.pairs ~/ 2;
    await tester.pump(const Duration(milliseconds: 50));
    final tracks = find.byWidgetPredicate((w) => w is FractionallySizedBox);
    expect(tracks, findsNWidgets(2));
    for (final (i, part) in [0.5, game.fill].indexed) {
      final track = tester.getRect(tracks.at(i));
      final bar = tester.getRect(
          find.descendant(of: tracks.at(i), matching: find.byType(ColoredBox)));
      expect(track.width, greaterThan(200));
      expect(bar.height, track.height);
      expect(bar.left, track.left);
      expect(bar.width / track.width, closeTo(part, 0.02));
    }
    await tester.pumpWidget(const SizedBox());
  });
}
