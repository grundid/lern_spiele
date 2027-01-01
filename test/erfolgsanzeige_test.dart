import 'dart:math';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/buchstaben/letter_game.dart';
import 'package:ein_mal_eins/buchstaben/letter_game_screen.dart';
import 'package:ein_mal_eins/buchstaben/letter_levels.dart';
import 'package:ein_mal_eins/buchstaben/letter_progress.dart';
import 'package:ein_mal_eins/farbenlabor/lab_game_screen.dart';
import 'package:ein_mal_eins/farbenlabor/lab_levels.dart';
import 'package:ein_mal_eins/farbenlabor/lab_progress.dart';
import 'package:ein_mal_eins/farbenlabor/lab_state.dart';
import 'package:ein_mal_eins/mengenmagnet/blob_painter.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_game.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_game_screen.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_levels.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_progress.dart';
import 'package:ein_mal_eins/schiebepuzzle/slide_game.dart';
import 'package:ein_mal_eins/schiebepuzzle/slide_game_screen.dart';
import 'package:ein_mal_eins/schiebepuzzle/slide_levels.dart';
import 'package:ein_mal_eins/schiebepuzzle/slide_progress.dart';
import 'package:ein_mal_eins/tierdoku/tierdoku_game_screen.dart';
import 'package:ein_mal_eins/tierdoku/tierdoku_levels.dart';
import 'package:ein_mal_eins/tierdoku/tierdoku_progress.dart';
import 'package:ein_mal_eins/widgets/level_finish.dart';
import 'package:ein_mal_eins/wordsearch/word_game.dart';
import 'package:ein_mal_eins/wordsearch/word_game_screen.dart';
import 'package:ein_mal_eins/wordsearch/word_levels.dart';
import 'package:ein_mal_eins/wordsearch/word_progress.dart';
import 'package:ein_mal_eins/wordsearch/word_puzzle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _grid = find.byWidgetPredicate(
    (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_GridPainter');

WordGame _game(WidgetTester tester) =>
    (tester.widget<CustomPaint>(_grid).painter! as dynamic).game as WordGame;

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Öffnet die Wortsuche über einer „Übersicht“ und gibt die gespielten
/// Töne zurück.
Future<List<Sfx>> _open(WidgetTester tester,
    {WordLevel? level, WordProgress? progress}) async {
  final played = <Sfx>[];
  final sound = SoundService.disabled()..onPlay = played.add;
  await tester.pumpWidget(MaterialApp(
    key: UniqueKey(),
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => WordGameScreen(
            level: level ?? wordLevels.first,
            progress: progress ?? WordProgress.inMemory(),
            sound: sound,
          ),
        )),
        child: const Text('Übersicht'),
      ),
    ),
  ));
  await tester.tap(find.text('Übersicht'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  return played;
}

/// Findet alle Wörter durch Antippen von Anfang und Ende.
Future<void> _solve(WidgetTester tester, List<Sfx> played) async {
  final game = _game(tester);
  final cell = tester.getSize(_grid).width / game.puzzle.size;
  Offset at(Cell c) =>
      tester.getTopLeft(_grid) +
      Offset((c.col + 0.5) * cell, (c.row + 0.5) * cell);
  for (final p in game.puzzle.placements) {
    await tester.tapAt(at(p.start));
    await tester.pump();
    await tester.tapAt(at(p.end));
    await tester.pump();
  }
  expect(game.isFinished, isTrue);
  played.clear();
}

/// Vom Lösen bis zum Erscheinen des Ergebnisses.
Future<void> _untilResult(WidgetTester tester) async {
  await tester.pump(LevelFinish.jingleDelay);
  await tester.pump(LevelFinish.celebration);
  await tester.pump();
}

/// Ein Spiel für die gemeinsamen Prüfungen.
typedef _Case = ({
  String name,
  Widget Function(SoundService sound) screen,

  /// Das Spielfeld, das am Ende frei bleiben muss.
  Finder Function() field,

  /// Löst das Level bis zum letzten Zug.
  Future<void> Function(WidgetTester tester) solve,

  /// Gespeicherte Sterne bzw. Rekord (1 = vorhanden).
  int Function() saved,
  bool stars,
});

Finder _private(String type) =>
    find.byWidgetPredicate((w) => '${w.runtimeType}' == type);

Future<void> _solveSlide(WidgetTester tester) async {
  final game = (tester.widget(_private('_Board')) as dynamic).game as SlideGame;
  // Bis auf einen Zug gelöst: das letzte Plättchen liegt in der Lücke.
  final n = game.size;
  final tiles = game.board.tiles;
  for (var i = 0; i < n * n - 2; i++) {
    tiles[i] = i + 1;
  }
  tiles[n * n - 2] = 0;
  tiles[n * n - 1] = n * n - 1;
  game.markNumbersUsed();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(find.byKey(ValueKey(n * n - 1)));
  await tester.pump();
  expect(game.isSolved, isTrue);
}

List<_Case> _cases() {
  final word = WordProgress.inMemory();
  final animal = TierDokuProgress.inMemory();
  final letter = LetterProgress.inMemory();
  final slide = SlideProgress.inMemory();
  final lab = LabProgress.inMemory();
  final magnet = MagnetProgress.inMemory();
  return [
    (
      name: 'Wortsuche',
      screen: (s) =>
          WordGameScreen(level: wordLevels.first, progress: word, sound: s),
      field: () => _grid,
      solve: (t) => _solve(t, []),
      saved: () => word.starsFor(1),
      stars: true,
    ),
    (
      name: 'Tierdoku',
      screen: (s) => TierDokuGameScreen(
          level: tierDokuLevels.first, progress: animal, sound: s),
      field: () => _private('_Board'),
      solve: (t) async {
        final rect = t.getRect(_private('_Board'));
        final solution = tierDokuLevels.first.puzzle.solution;
        final cell = rect.width / solution.length;
        for (final (row, col) in solution.indexed) {
          for (var k = 0; k < 2; k++) {
            await t.tapAt(
                rect.topLeft + Offset((col + 0.5) * cell, (row + 0.5) * cell));
            await t.pump();
          }
        }
      },
      saved: () => animal.starsFor(1),
      stars: true,
    ),
    (
      name: 'Buchstabensuche',
      screen: (s) => LetterGameScreen(
          level: letterLevels.first, progress: letter, sound: s),
      field: () => _private('_LetterGrid'),
      solve: (t) async {
        final grid = _private('_LetterGrid');
        final game = (t.widget(grid) as dynamic).game as LetterGame;
        final rect = t.getRect(grid);
        final cell = rect.width / game.cols;
        for (var i = 0; i < game.grid.length; i++) {
          if (!game.isTarget(i)) continue;
          await t.tapAt(rect.topLeft +
              Offset(
                  (i % game.cols + 0.5) * cell, (i ~/ game.cols + 0.5) * cell));
          await t.pump();
        }
      },
      saved: () => letter.starsFor(1),
      stars: true,
    ),
    (
      name: 'Schiebepuzzle Bild',
      screen: (s) => SlideGameScreen.picture(
          picture: pictureLevels.first,
          pictureNumber: 1,
          progress: slide,
          sound: s),
      field: () => _private('_Board'),
      solve: _solveSlide,
      saved: () => slide.pictureStars(1),
      stars: true,
    ),
    (
      name: 'Schiebepuzzle Zahlen',
      screen: (s) =>
          SlideGameScreen.numbers(size: 3, progress: slide, sound: s),
      field: () => _private('_Board'),
      solve: _solveSlide,
      saved: () => slide.recordFor(3) == null ? 0 : 1,
      stars: false,
    ),
    (
      name: 'Farbenlabor',
      screen: (s) =>
          LabGameScreen(level: labLevels.last, progress: lab, sound: s),
      field: () => find.byWidgetPredicate((w) {
            final key = w.key;
            return key is ValueKey<String> && key.value.startsWith('tube-');
          }),
      solve: (t) async {
        final moves = solveLab(labLevels.last.start)!;
        for (final (i, (from, to)) in moves.indexed) {
          await t.tap(find.byKey(ValueKey('tube-$from')));
          await t.pump();
          await t.tap(find.byKey(ValueKey('tube-$to')));
          await t.pump();
          // Gespeichert ist schon vor dem letzten Umgießen.
          expect(lab.starsFor(labLevels.length), i == moves.length - 1 ? 3 : 0);
          await t.pump(const Duration(milliseconds: 810));
          await t.pump();
        }
      },
      saved: () => lab.starsFor(labLevels.length),
      stars: true,
    ),
    (
      name: 'Mengenmagnet',
      screen: (s) => MagnetGameScreen(
          level: magnetLevels[2], progress: magnet, sound: s, seed: 1),
      field: () => find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is MagnetFieldPainter),
      solve: (t) async {
        final paint = find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is MagnetFieldPainter);
        final MagnetGame game =
            (t.widget<CustomPaint>(paint).painter! as MagnetFieldPainter).game;
        game.pairsDone = game.level.pairs - 1;
        final a = game.blobs.first;
        game.grab(a.pos);
        final b = game.blobs.firstWhere((b) => b != a && game.matches(a, b));
        for (var i = 0; i < 400 && !game.finished; i++) {
          if (game.fusions.isEmpty) game.dragTo(b.pos);
          await t.pump(const Duration(milliseconds: 30));
        }
        expect(game.finished, isTrue);
      },
      saved: () => magnet.starsFor(3),
      stars: true,
    ),
  ];
}

Future<void> _show(WidgetTester tester, _Case game, List<Sfx> played) async {
  await tester.pumpWidget(MaterialApp(
    key: UniqueKey(),
    // Mit echter Schrift: Die Testschrift ist viel breiter.
    theme: ThemeData(fontFamily: 'Grundschrift'),
    home: game.screen(SoundService.disabled()..onPlay = played.add),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUpAll(() async {
    await (FontLoader('Grundschrift')
          ..addFont(rootBundle.load('assets/fonts/Grundschrift-Regular.otf')))
        .load();
  });

  testWidgets('Erst Feld und Jingle, dann Ergebnis und Sterne', (tester) async {
    _size(tester, const Size(1180, 820));
    final progress = WordProgress.inMemory();
    final played = await _open(tester, progress: progress);
    await _solve(tester, played);

    // Gespeichert ist sofort, zu sehen ist nur das Feld.
    expect(progress.starsFor(1), 3);
    expect(find.byType(FinishPanel), findsNothing);
    expect(played, isEmpty);
    await tester.pump(LevelFinish.jingleDelay);
    expect(played, [Sfx.jingle]);
    await tester.pump(LevelFinish.celebration ~/ 2);
    expect(find.byType(FinishPanel), findsNothing);
    await tester.pump(LevelFinish.celebration ~/ 2);
    await tester.pump();
    expect(find.byType(FinishPanel), findsOneWidget);

    played.clear();
    for (final star in [Sfx.star, Sfx.star2, Sfx.star3]) {
      await tester.pump(const Duration(milliseconds: 590));
      expect(played.last, star);
    }
    await tester.pumpAndSettle();
    expect(played, [Sfx.star, Sfx.star2, Sfx.star3]);
    expect(find.byType(FinishPanel), findsOneWidget);
  });

  testWidgets('Tipp aufs Feld holt das Ergebnis, aber nicht sofort',
      (tester) async {
    _size(tester, const Size(1180, 820));
    final played = await _open(tester);
    await _solve(tester, played);
    await tester.tap(_grid);
    await tester.pump();
    expect(find.byType(FinishPanel), findsNothing);
    await tester.pump(LevelFinish.jingleDelay);
    await tester.tap(_grid);
    await tester.pump();
    expect(find.byType(FinishPanel), findsOneWidget);
    await tester.pumpAndSettle();
    expect(played.where((s) => s == Sfx.jingle), hasLength(1));
  });

  testWidgets('Schneller Tipp trifft keinen Knopf, Doppeltipp nur einen',
      (tester) async {
    _size(tester, const Size(1180, 820));
    final played = await _open(tester);
    await _solve(tester, played);
    await _untilResult(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Zur Übersicht'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(FinishPanel), findsOneWidget);

    await tester.pump(FinishPanel.lockTime);
    final button = tester.getCenter(find.text('Nächstes Level'));
    await tester.tapAt(button);
    await tester.tapAt(button);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(wordLevels[1].theme), findsOneWidget);
    expect(find.byType(FinishPanel), findsNothing);
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
    expect(find.text('Übersicht'), findsOneWidget);
  });

  testWidgets('Nochmal beginnt ein neues Spiel mit eigenem Ende',
      (tester) async {
    _size(tester, const Size(1180, 820));
    final played = await _open(tester);
    for (var round = 0; round < 2; round++) {
      await _solve(tester, played);
      await _untilResult(tester);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Nochmal'));
      await tester.pump();
      expect(find.byType(FinishPanel), findsNothing);
      expect(_game(tester).found, isEmpty);
      played.clear();
      // Die übrigen Sterne landen nicht mehr.
      await tester.pump(const Duration(seconds: 4));
      expect(played, isEmpty);
    }
  });

  testWidgets('Zurück während der Feier: Sterne bleiben, Töne enden',
      (tester) async {
    _size(tester, const Size(1180, 820));
    final progress = WordProgress.inMemory();
    final played = await _open(tester, progress: progress);
    await _solve(tester, played);
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    expect(progress.starsFor(1), 3);
    expect(played.where((s) => s != Sfx.jingle), isEmpty);
  });

  testWidgets('Drehen spielt die Sterne nicht noch einmal', (tester) async {
    _size(tester, const Size(1180, 820));
    final played = await _open(tester);
    await _solve(tester, played);
    await _untilResult(tester);
    await tester.pumpAndSettle();
    played.clear();
    tester.view.physicalSize = const Size(820, 1180);
    await tester.pumpAndSettle();
    expect(find.byType(FinishPanel), findsOneWidget);
    expect(played, isEmpty);
  });

  testWidgets('Auch mit reduzierter Bewegung kommen alle Sterne',
      (tester) async {
    _size(tester, const Size(1180, 820));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(
            disableAnimations: true, reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final played = await _open(tester);
    await _solve(tester, played);
    await _untilResult(tester);
    await tester.pump(FinishStars.impact(0) + const Duration(milliseconds: 20));
    expect(played, [Sfx.jingle, Sfx.star]);
    await tester.pumpAndSettle();
    expect(played, [Sfx.jingle, Sfx.star, Sfx.star2, Sfx.star3]);
    expect(tester.takeException(), isNull);
  });

  for (final (i, name) in [for (final c in _cases()) c.name].indexed) {
    testWidgets('$name: gleicher Ablauf am Ende', (tester) async {
      _size(tester, const Size(1180, 820));
      final game = _cases()[i];
      final played = <Sfx>[];
      await _show(tester, game, played);
      await game.solve(tester);
      expect(game.saved(), greaterThan(0));
      expect(find.byType(FinishPanel), findsNothing);
      played.clear();

      // Weitertippen direkt nach dem Lösen ändert nichts.
      await tester.tapAt(tester.getCenter(game.field().first));
      await tester.pump();
      expect(find.byType(FinishPanel), findsNothing);
      await tester.pump(LevelFinish.jingleDelay);
      expect(played, [Sfx.jingle]);

      // Während der Feier holt ein Tipp aufs Feld das Ergebnis.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tapAt(tester.getCenter(game.field().first));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byType(FinishPanel), findsOneWidget);
      for (var k = 0; k < 40; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(played, [
        Sfx.jingle,
        if (game.stars) ...[Sfx.star, Sfx.star2, Sfx.star3].take(game.saved()),
      ]);
      await tester.tap(find.text('Nochmal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(FinishPanel), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    for (final size in const [
      Size(1180, 820),
      Size(820, 1180),
      Size(1024, 768),
      Size(768, 1024),
      Size(874, 402),
      Size(402, 874),
      Size(667, 375),
      Size(375, 667),
    ]) {
      testWidgets(
          '$name: Ergebnis neben dem Feld bei '
          '${size.width.round()}×${size.height.round()}', (tester) async {
        _size(tester, size);
        final game = _cases()[i];
        await _show(tester, game, []);
        await game.solve(tester);
        await _untilResult(tester);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        final screen = Offset.zero & size;
        final field = [
          for (final e in game.field().evaluate())
            tester.getRect(find.byElementPredicate((x) => x == e))
        ].reduce((a, b) => a.expandToInclude(b));
        expect(screen.expandToInclude(field), screen);
        expect(min(field.width, field.height), greaterThan(120));
        final parts = [
          find.byWidget(
              tester.widget<FinishPanel>(find.byType(FinishPanel)).award),
          for (final e in find
              .descendant(
                  of: find.byType(FinishPanel),
                  matching: find.byType(FilledButton))
              .evaluate())
            find.byWidget(e.widget),
        ];
        expect(parts.length, greaterThanOrEqualTo(3));
        for (final part in parts) {
          final rect = tester.getRect(part);
          expect(rect.overlaps(field), isFalse, reason: '$rect $field');
          expect(screen.expandToInclude(rect), screen);
        }
        final height = tester.getSize(parts.last).height;
        expect(height, greaterThanOrEqualTo(38));
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
