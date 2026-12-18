import 'package:ein_mal_eins/putzbot/bot_model.dart';
import 'package:ein_mal_eins/putzbot/bot_painter.dart';
import 'package:ein_mal_eins/putzbot/bot_stage.dart';
import 'package:ein_mal_eins/putzbot/command_widgets.dart';
import 'package:ein_mal_eins/putzbot/putzbot_levels.dart';
import 'package:ein_mal_eins/putzbot/putzbot_progress.dart';
import 'package:ein_mal_eins/putzbot/putzbot_screen.dart';
import 'package:ein_mal_eins/putzbot/putzbot_select.dart';
import 'package:ein_mal_eins/putzbot/tutor.dart';
import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final board = BotBoard.parse(
    heights: ['1123', '1.11'],
    trash: ['c...', '...p'],
  );

  test('Feld wird aus Textzeilen gelesen', () {
    expect(board.heightAt(0, 0), 1);
    expect(board.heightAt(3, 0), 3);
    expect(board.heightAt(1, 1), 0);
    expect(board.heightAt(9, 9), 0);
    expect(board.trash, {(0, 0): TrashKind.can, (3, 1): TrashKind.paper});
  });

  test('Vorfahren nur auf gleich hohe Felder', () {
    final w = BotWorld(board);
    expect(w.apply(BotCommand.forward).kind, StepKind.move);
    expect(w.pose, const BotPose(1, 0, BotDir.se));
    // (2,0) ist höher: anstoßen, stehen bleiben.
    expect(w.apply(BotCommand.forward).kind, StepKind.bump);
    expect(w.pose, const BotPose(1, 0, BotDir.se));
  });

  test('Springen eine Stufe hoch oder beliebig weit runter', () {
    final w = BotWorld(board);
    // Gleiche Höhe: Hüpfen auf der Stelle.
    expect(w.apply(BotCommand.jump).kind, StepKind.hop);
    w.apply(BotCommand.forward);
    expect(w.apply(BotCommand.jump).kind, StepKind.jump);
    expect(w.apply(BotCommand.jump).kind, StepKind.jump);
    expect(w.pose, const BotPose(3, 0, BotDir.se));
    // Rechts drehen (nach sw) und zwei Stufen hinunter.
    w.apply(BotCommand.turnRight);
    expect(w.pose.dir, BotDir.sw);
    expect(w.apply(BotCommand.jump).kind, StepKind.jump);
    expect(w.pose, const BotPose(3, 1, BotDir.sw));
    // Über die Kante ins Leere geht nicht.
    expect(w.apply(BotCommand.jump).kind, StepKind.hop);
  });

  test('Zwei Stufen hoch springen geht nicht', () {
    final w = BotWorld(BotBoard.parse(heights: ['13']));
    expect(w.apply(BotCommand.jump).kind, StepKind.hop);
  });

  test('Drehen und Saugen', () {
    final w = BotWorld(board);
    w.apply(BotCommand.turnLeft);
    expect(w.pose.dir, BotDir.ne);
    w.apply(BotCommand.turnLeft);
    expect(w.pose.dir, BotDir.nw);
    final step = w.apply(BotCommand.suck);
    expect(step.kind, StepKind.suck);
    expect(step.trash, TrashKind.can);
    expect(w.apply(BotCommand.suck).kind, StepKind.suckEmpty);
    expect(w.trash.length, 1);
    expect(w.clean, isFalse);
  });

  testWidgets('Programm: Befehle ins Programm und abspielen', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_game(_level()));
    final palette = find.byType(CommandPalette);
    await tester.tap(
        find.descendant(of: palette, matching: find.byTooltip('Vorwärts')));
    await tester
        .tap(find.descendant(of: palette, matching: find.byTooltip('Saugen')));
    await tester.pump();
    final panel = find.byType(ProgramPanel);
    expect(find.descendant(of: panel, matching: find.byType(CommandTile)),
        findsNWidgets(2));

    await tester.tap(find.byTooltip('Los!'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byTooltip('Los!'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Antippen im Programm entfernt den Befehl.
    await tester
        .tap(find.descendant(of: panel, matching: find.byTooltip('Saugen')));
    await tester.pump();
    expect(find.descendant(of: panel, matching: find.byType(CommandTile)),
        findsOneWidget);
  });

  testWidgets('Hochformat (iPhone): Befehle links, Programm rechts',
      (tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_game(_level()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final palette = tester.getRect(find.byType(CommandPalette));
    final panel = tester.getRect(find.byType(ProgramPanel));
    expect(palette.right, lessThan(panel.left));
    expect(panel.right, lessThanOrEqualTo(402));

    await tester.tap(find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byTooltip('Links drehen')));
    await tester.pump();
    expect(
        find.descendant(
            of: find.byType(ProgramPanel), matching: find.byType(CommandTile)),
        findsOneWidget);
    await tester.tap(find.byTooltip('Leeren'));
    await tester.pump();
    expect(
        find.descendant(
            of: find.byType(ProgramPanel), matching: find.byType(CommandTile)),
        findsNothing);
  });

  testWidgets('Feier nach dem Level: winken und Blumen bis zum Zurücksetzen',
      (tester) async {
    final c = BotStageController(
      vsync: tester,
      board: BotBoard.parse(heights: ['11'], trash: ['.c']),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(c.celebrating, isFalse);
    expect(c.scene.bloom, isNull);

    var done = false;
    c.cheer().then((_) => done = true);
    await tester.pump(const Duration(seconds: 1));
    expect(c.celebrating, isTrue);
    expect(c.scene.bot.wave, greaterThan(0.9));
    expect(c.scene.bot.mood, BotMood.happy);
    await tester.pump(const Duration(seconds: 2));
    expect(done, isTrue);
    // Winken geht weiter, bis zurückgesetzt wird.
    expect(c.scene.bot.wave, greaterThan(0.9));
    expect(c.scene.bloom, greaterThan(2.5));

    c.reset();
    expect(c.celebrating, isFalse);
    expect(c.scene.bloom, isNull);
    expect(c.scene.bot.wave, 0);
    c.dispose();
  });

  testWidgets('Zurück zum Start: Roboter hüpft zurück, Müll liegt wieder da',
      (tester) async {
    final c = BotStageController(
      vsync: tester,
      board: BotBoard.parse(heights: ['111'], trash: ['.c.']),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(c.atStart, isTrue);
    c.perform(BotCommand.forward);
    await tester.pump(const Duration(seconds: 1));
    c.perform(BotCommand.suck);
    await tester.pump(const Duration(seconds: 3));
    expect(c.atStart, isFalse);
    expect(c.world.trash, isEmpty);

    var back = false;
    c.returnToStart().then((_) => back = true);
    await tester.pump(const Duration(milliseconds: 400));
    // Unterwegs ist er in der Luft.
    expect(c.scene.bot.z, greaterThan(1.5));
    expect(back, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(back, isTrue);
    expect(c.atStart, isTrue);
    expect(c.world.pose, const BotPose(0, 0, BotDir.se));
    expect(c.world.trash, {(1, 0): TrashKind.can});
    c.dispose();
  });

  testWidgets('Leeren löscht das Programm und setzt den Roboter zurück',
      (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        _game(_level(heights: const ['111'], trash: const ['..c'])));
    final palette = find.byType(CommandPalette);
    await tester.tap(
        find.descendant(of: palette, matching: find.byTooltip('Vorwärts')));
    await tester.pump();
    await tester.tap(find.byTooltip('Los!'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final state = tester.state(find.byType(PutzbotGameScreen));
    BotStageController stage() =>
        (state as dynamic).stageForTest as BotStageController;
    expect(stage().world.pose.x, 1);

    await tester.tap(find.text('Leeren'));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
        find.descendant(
            of: find.byType(ProgramPanel), matching: find.byType(CommandTile)),
        findsNothing);
    expect(stage().atStart, isTrue);
  });

  testWidgets('Tutor: Sprechblase erklärt Schritt für Schritt', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        _game(_level(tutor: const ['Erster Satz.', 'Zweiter Satz.'])));
    await tester.pump();
    expect(find.text('Erster Satz.'), findsOneWidget);
    await tester.tap(find.byTooltip('Weiter'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Zweiter Satz.'), findsOneWidget);
    // Beim letzten Satz gibt es kein Weiter mehr.
    expect(find.byTooltip('Weiter'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ohne Tutor keine Sprechblase', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_game(_level()));
    await tester.pump();
    expect(find.byType(TutorPanel), findsNothing);
  });

  testWidgets('Tutor fährt nach dem Erklären zur Seite und kommt zurück',
      (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        _game(_level(tutor: const ['Erster Satz.', 'Zweiter Satz.'])));
    await tester.pump();
    expect(find.text('Erster Satz.'), findsOneWidget);
    // Ohne Stimme: Lesezeit je Satz, dann noch ein paar Sekunden.
    await tester.pump(SoundService.readingTime('Erster Satz.'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Zweiter Satz.'), findsOneWidget);
    expect(find.byType(TutorButton), findsNothing);
    await tester.pump(SoundService.readingTime('Zweiter Satz.'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TutorPanel), findsNothing);
    expect(find.byType(TutorButton), findsOneWidget);

    await tester.tap(find.byType(TutorButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Erster Satz.'), findsOneWidget);
    expect(find.byType(TutorButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('Jedes Level ist mit seiner Musterlösung lösbar', () {
    for (final level in putzbotLevels) {
      final world = BotWorld(level.board);
      for (final c in level.solution) {
        expect(level.commands, contains(c), reason: 'Level ${level.id}');
        world.apply(c);
      }
      expect(world.clean, isTrue, reason: 'Level ${level.id}');
      // Bei der Fernsteuerung gibt es keine Platzgrenze.
      if (level.mode == PutzMode.program) {
        expect(level.solution.length, lessThanOrEqualTo(level.capacity),
            reason: 'Level ${level.id}');
      }
      expect(level.tutor, isNotEmpty, reason: 'Level ${level.id}');
    }
  });

  test('Die Musterlösung ist die kürzeste (drei Sterne sind ehrlich)', () {
    for (final level in putzbotLevels) {
      expect(_shortest(level), level.par, reason: 'Level ${level.id}');
    }
  });

  test('Sterne: kurz wie die Musterlösung = 3', () {
    final program = putzbotWorlds[1].levels.first; // 4 Befehle
    expect(program.starsFor(4), 3);
    expect(program.starsFor(6), 2);
    expect(program.starsFor(7), 1);
    final remote = putzbotWorlds[0].levels.first; // 4 Knöpfe
    expect(remote.starsFor(4), 3);
    expect(remote.starsFor(8), 2);
    expect(remote.starsFor(9), 1);
    expect(putzbotWorlds[0].levels, hasLength(15));
    expect(putzbotWorlds[1].levels, hasLength(30));
    // Welt 2 beginnt mit den Feldern aus Welt 1.
    expect(putzbotWorlds[1].levels[11].board,
        same(putzbotWorlds[0].levels[11].board));
  });

  test('Fortschritt: Level und Welten werden der Reihe nach frei', () {
    final p = PutzbotProgress.inMemory();
    final w1 = putzbotWorlds[0];
    final w2 = putzbotWorlds[1];
    expect(p.isUnlocked(w1.levels[0]), isTrue);
    expect(p.isUnlocked(w1.levels[1]), isFalse);
    expect(p.isWorldUnlocked(w2), isFalse);
    expect(p.isWorldUnlocked(putzbotWorlds[2]), isFalse); // noch ohne Level
    for (final l in w1.levels) {
      p.complete(l, 2);
    }
    p.complete(w1.levels[0], 1); // schlechter zählt nicht
    expect(p.starsFor(w1.levels[0]), 2);
    expect(p.isWorldUnlocked(w2), isTrue);
    expect(p.worldStars(w1), 30);
  });

  testWidgets('Fernsteuerung: jeder Knopf wirkt sofort, dann Sterne',
      (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final progress = PutzbotProgress.inMemory();
    final level = putzbotWorlds[0].levels.first;
    await tester.pumpWidget(_game(level, progress));
    expect(find.byTooltip('Los!'), findsNothing);
    final palette = find.byType(CommandPalette);
    Future<void> press(String tooltip) async {
      await tester
          .tap(find.descendant(of: palette, matching: find.byTooltip(tooltip)));
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await press('Vorwärts');
    final state = tester.state(find.byType(PutzbotGameScreen));
    final stage = (state as dynamic).stageForTest as BotStageController;
    expect(stage.world.pose.x, 1);
    await press('Vorwärts');
    await press('Vorwärts');
    await press('Saugen');
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Park sauber!'), findsOneWidget);
    expect(find.text('Nächstes Level'), findsOneWidget);
    expect(progress.starsFor(level), 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Programm: Level geschafft, weiter zum nächsten', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final progress = PutzbotProgress.inMemory();
    final level = putzbotWorlds[1].levels.first;
    await tester.pumpWidget(_game(level, progress));
    final palette = find.byType(CommandPalette);
    for (final c in [...level.solution, BotCommand.suck]) {
      await tester.tap(find.descendant(
          of: palette, matching: find.byTooltip(commandName(c))));
    }
    await tester.pump();
    await tester.tap(find.byTooltip('Los!'));
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Park sauber!'), findsOneWidget);
    // Ein Befehl mehr als nötig: zwei Sterne.
    expect(progress.starsFor(level), 2);
    expect(find.text('Schaffst du es auch mit ${level.par}?'), findsOneWidget);

    await tester.tap(find.text('Nächstes Level'));
    // Die Animationen laufen weiter, deshalb nicht pumpAndSettle.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Level 2.2'), findsOneWidget);
  });

  testWidgets('Welten und Level auswählen', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: PutzbotWorldScreen(
        progress: PutzbotProgress.inMemory(),
        sound: SoundService.disabled(),
      ),
    ));
    expect(find.text('Fernsteuerung'), findsOneWidget);
    expect(find.text('KI-Agent'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Fernsteuerung'));
    await tester.pumpAndSettle();
    expect(find.text('Welt 1: Fernsteuerung'), findsOneWidget);
    expect(find.text('Um die Ecke'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Auswahl im Hochformat (iPhone) ohne Überlauf', (tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final progress = PutzbotProgress.inMemory();
    await tester.pumpWidget(MaterialApp(
      home: PutzbotLevelScreen(
        world: putzbotWorlds[0],
        progress: progress,
        sound: SoundService.disabled(),
      ),
    ));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(MaterialApp(
      home: PutzbotWorldScreen(
        progress: progress,
        sound: SoundService.disabled(),
      ),
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lange Programme (24 Plätze) passen quer und hochkant',
      (tester) async {
    final level = putzbotWorlds[1].levels.last;
    expect(level.capacity, 24);
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1640, 2360), 2.0),
      (const Size(1206, 2622), 3.0),
      (const Size(2622, 1206), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      await tester.pumpWidget(_game(level));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$size');
      expect(
          find.descendant(
              of: find.byType(ProgramPanel), matching: find.byType(Container)),
          findsWidgets);
    }
    tester.view.reset();
  });

  testWidgets('Level-Auswahl mit 30 Leveln (Welt 2) ohne Überlauf',
      (tester) async {
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1206, 2622), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      await tester.pumpWidget(MaterialApp(
        home: PutzbotLevelScreen(
          world: putzbotWorlds[1],
          progress: PutzbotProgress.inMemory(),
          sound: SoundService.disabled(),
        ),
      ));
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.text('2.1'), findsOneWidget);
    }
    tester.view.reset();
  });
}

/// Testlevel: das bunte Vorschaufeld mit allen Befehlen.
PutzLevel _level({
  List<String> heights = const ['11223', '11123', '.1112', '..111'],
  List<String> trash = const ['.c..b', '...p.', '.....', '..f..'],
  List<String> tutor = const [],
}) =>
    PutzLevel(
      world: 1,
      number: 1,
      title: 'Test',
      board: BotBoard.parse(heights: heights, trash: trash),
      solution: const [BotCommand.forward],
      tutor: tutor,
      commands: BotCommand.values,
    );

Widget _game(PutzLevel level, [PutzbotProgress? progress]) => MaterialApp(
      home: PutzbotGameScreen(
        level: level,
        progress: progress ?? PutzbotProgress.inMemory(),
        sound: SoundService.disabled(),
      ),
    );

/// Länge des kürzesten Programms, das das Level schafft (Breitensuche über
/// Position, Richtung und übrigen Müll).
int _shortest(PutzLevel level) {
  final board = level.board;
  String key(BotWorld w) => '${w.pose.x},${w.pose.y},${w.pose.dir.index},'
      '${(w.trash.keys.toList()..sort((a, b) => a.$1 * 100 + a.$2 - b.$1 * 100 - b.$2))}';
  BotWorld copy(BotWorld w) => BotWorld(board)
    ..pose = w.pose
    ..trash.removeWhere((cell, _) => !w.trash.containsKey(cell));
  var frontier = [BotWorld(board)];
  final seen = {key(frontier.first)};
  for (var depth = 0; depth < 40; depth++) {
    final next = <BotWorld>[];
    for (final w in frontier) {
      if (w.clean) return depth;
      for (final c in level.commands) {
        final n = copy(w)..apply(c);
        if (seen.add(key(n))) next.add(n);
      }
    }
    frontier = next;
  }
  return -1;
}
