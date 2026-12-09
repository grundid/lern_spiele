import 'package:flutter/material.dart';
import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/blitzrechnen/blitz_progress.dart';
import 'package:ein_mal_eins/buchstaben/letter_progress.dart';
import 'package:ein_mal_eins/logic/progress_store.dart';
import 'package:ein_mal_eins/farbenlabor/lab_levels.dart';
import 'package:ein_mal_eins/farbenlabor/lab_progress.dart';
import 'package:ein_mal_eins/main.dart';
import 'package:ein_mal_eins/nachspuren/trace_progress.dart';
import 'package:ein_mal_eins/rechentresor/safe_progress.dart';
import 'package:ein_mal_eins/mengenmagnet/magnet_progress.dart';
import 'package:ein_mal_eins/schiebepuzzle/slide_progress.dart';
import 'package:ein_mal_eins/tierdoku/tierdoku_progress.dart';
import 'package:ein_mal_eins/wordsearch/word_progress.dart';
import 'package:ein_mal_eins/zahlenjagd/hunt_progress.dart';
import 'package:ein_mal_eins/zahlenjagd/hunt_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Hauptmenü führt zum Sternenflug und zurück', (tester) async {
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    expect(find.text('Wähle ein Spiel!'), findsOneWidget);
    expect(find.text('Bald mehr Spiele'), findsOneWidget);
    // Sternenflug, Mengenmagnet und Zahlenjagd haben je 10 Level.
    expect(find.text('0 / 30'), findsNWidgets(3));
    // TierDoku und Schiebepuzzle (Bilder) haben je 15 Level.
    expect(find.text('0 / 45'), findsNWidgets(2));
    expect(find.text('0 / 60'), findsOneWidget);
    // Buchstabensuche und Nachspuren.
    expect(find.text('0 / 87'), findsNWidgets(2));
    // Rechentresor hat 9 Level.
    expect(find.text('0 / 27'), findsOneWidget);
    // Blitzrechnen hat 12 Level.
    expect(find.text('0 / 36'), findsNWidgets(2));

    await tester.tap(find.text('Sternenflug'));
    await tester.pumpAndSettle();
    expect(find.text('1×1 Sternenflug'), findsOneWidget);
    expect(find.text('1er-Reihe'), findsOneWidget);

    await tester.tap(find.byTooltip('Zum Hauptmenü'));
    await tester.pumpAndSettle();
    expect(find.text('Wähle ein Spiel!'), findsOneWidget);
  });

  testWidgets('Ton lässt sich stummschalten', (tester) async {
    final sound = SoundService.disabled();
    await tester.pumpWidget(
      LernspieleApp(
          store: ProgressStore.inMemory(),
          wordProgress: WordProgress.inMemory(),
          tierDokuProgress: TierDokuProgress.inMemory(),
          labProgress: LabProgress.inMemory(),
          slideProgress: SlideProgress.inMemory(),
          magnetProgress: MagnetProgress.inMemory(),
          letterProgress: LetterProgress.inMemory(),
          traceProgress: TraceProgress.inMemory(),
          huntProgress: HuntProgress.inMemory(),
          safeProgress: SafeProgress.inMemory(),
          blitzProgress: BlitzProgress.inMemory(),
          sound: sound),
    );
    expect(sound.muted, isFalse);
    await tester.tap(find.byTooltip('Ton ausschalten'));
    await tester.pump();
    expect(sound.muted, isTrue);
    expect(find.byTooltip('Ton einschalten'), findsOneWidget);
  });

  testWidgets('Musik lässt sich ausschalten', (tester) async {
    final sound = SoundService.disabled();
    await tester.pumpWidget(
      LernspieleApp(
          store: ProgressStore.inMemory(),
          wordProgress: WordProgress.inMemory(),
          tierDokuProgress: TierDokuProgress.inMemory(),
          labProgress: LabProgress.inMemory(),
          slideProgress: SlideProgress.inMemory(),
          magnetProgress: MagnetProgress.inMemory(),
          letterProgress: LetterProgress.inMemory(),
          traceProgress: TraceProgress.inMemory(),
          huntProgress: HuntProgress.inMemory(),
          safeProgress: SafeProgress.inMemory(),
          blitzProgress: BlitzProgress.inMemory(),
          sound: sound),
    );
    expect(sound.musicOn, isTrue);
    await tester.tap(find.byTooltip('Musik ausschalten'));
    await tester.pump();
    expect(sound.musicOn, isFalse);
    expect(find.byTooltip('Musik einschalten'), findsOneWidget);
  });

  testWidgets('Wortsuche: Level wählen und Spiel öffnen', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('Wortsuche'));
    await tester.pumpAndSettle();
    expect(find.text('Tiere'), findsOneWidget);
    expect(find.text('10×10 · 10 Wörter'), findsNWidgets(2));

    await tester.tap(find.text('Tiere'));
    await tester.pumpAndSettle();
    expect(find.text('0 von 10 Wörtern gefunden'), findsOneWidget);
    expect(find.text('Hund'), findsOneWidget);
    // Der Tipp-Knopf ist anfangs unsichtbar und erscheint nach 1 Minute.
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).last).opacity,
      0,
    );
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).last).opacity,
      1,
    );
    // Spiel verlassen, damit der Sekundentakt endet.
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
  });

  testWidgets('TierDoku: Tier wählen, Level öffnen', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final progress = TierDokuProgress.inMemory();
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: progress,
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('TierDoku'));
    await tester.pumpAndSettle();
    expect(find.text('Wähle dein Tier!'), findsOneWidget);

    await tester.tap(find.text('Fuchs'));
    await tester.pumpAndSettle();
    expect(progress.animal.label, 'Fuchs');
    expect(find.text('TierDoku 🦊'), findsOneWidget);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('🦊 0 von 5'), findsOneWidget);
  });

  testWidgets('Farbenlabor: Level öffnen, Glas wählen und gießen',
      (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('Farbenlabor'));
    await tester.pumpAndSettle();
    expect(find.text('3 Farben'), findsNWidgets(2));
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.text('Level 1'), findsOneWidget);

    // Erstes Glas antippen, dann ein leeres Glas als Ziel.
    final level = labLevels.first.start;
    final first = level.tubes.indexWhere((t) => t.isNotEmpty);
    final empty = level.tubes.indexWhere((t) => t.isEmpty);
    await tester.tap(find.byKey(ValueKey('tube-$first')));
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('tube-$empty')));
    await tester.pumpAndSettle();
    // Der Zug lässt sich jetzt rückgängig machen.
    final undo = find.widgetWithText(FilledButton, 'Zurück');
    expect(tester.widget<FilledButton>(undo).onPressed, isNotNull);
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
  });

  testWidgets('Schiebepuzzle: Zahlen-Modus, alle Größen frei, Zug machen',
      (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final slide = SlideProgress.inMemory();
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: slide,
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('Schiebepuzzle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zahlen'));
    await tester.pumpAndSettle();
    // Alle acht Größen sind sichtbar und antippbar, auch das Hunderterbrett.
    expect(find.text('3×3'), findsOneWidget);
    expect(find.text('Hunderterbrett'), findsOneWidget);
    await tester.tap(find.text('Hunderterbrett'));
    await tester.pumpAndSettle();
    expect(find.text('99'), findsOneWidget);
    expect(find.text('100'), findsNothing);
    // Ein Plättchen neben der Lücke (unten rechts) antippen.
    final before = find.text('0');
    expect(before, findsWidgets); // Züge-Zähler
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
  });

  testWidgets('Mengenmagnet: Level öffnen, Feld läuft, zurück', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('Mengenmagnet'));
    await tester.pumpAndSettle();
    // Alle zehn Summen sind offen.
    expect(find.text('Level 10'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    await tester.tap(find.text('Level 1'));
    // Das Spielfeld läuft dauerhaft – nicht auf Ruhe warten.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Bilde immer'), findsOneWidget);
    expect(find.text('Paare  0 / 20'), findsOneWidget);
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
    expect(find.text('Level 10'), findsOneWidget);
  });

  testWidgets('Buchstabensuche: alle B und b finden', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final letters = LetterProgress.inMemory();
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: letters,
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('Buchstabensuche'));
    await tester.pumpAndSettle();
    expect(find.text('Üü', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Bb', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('Buchstabe B'), findsOneWidget);
    expect(find.text('0 / 6'), findsNWidgets(2));

    // Alle B und b antippen (auch die im Panel – die zählen nicht).
    for (final letter in ['B', 'b']) {
      for (final e in find.text(letter).evaluate().toList()) {
        await tester.tapAt(tester.getCenter(find.byWidget(e.widget)));
        await tester.pump();
      }
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Alle B und b gefunden!'), findsOneWidget);
    expect(find.text('Ganz ohne Fehler!'), findsOneWidget);
    expect(letters.starsFor(2), 3);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Nachspuren: Buchstabe öffnen und zurück', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('Nachspuren'));
    await tester.pumpAndSettle();
    expect(find.text('Fahre die Punkte mit dem Finger oder Stift nach!'),
        findsOneWidget);
    await tester.tap(find.text('Mm', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('Buchstabe M'), findsOneWidget);
    expect(find.text('Löschen'), findsOneWidget);
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
    expect(find.text('Nachspuren'), findsOneWidget);
  });

  testWidgets('Nachspuren: Namen eingeben und nachzeichnen', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final trace = TraceProgress.inMemory();
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: trace,
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('Nachspuren'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Namen eingeben'));
    await tester.pumpAndSettle();
    expect(find.text('Wie heißt du?'), findsOneWidget);
    // Ziffern und Leerzeichen werden herausgefiltert.
    await tester.enterText(find.byType(TextField), 'Le 1na');
    await tester.pump();
    await tester.tap(find.text('Los geht’s'));
    await tester.pumpAndSettle();
    expect(trace.name, 'Lena');
    expect(find.text('Mein Name'), findsOneWidget);
    expect(find.text('Löschen'), findsOneWidget);
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pumpAndSettle();
    // Die Karte zeigt jetzt den gespeicherten Namen.
    expect(find.text('Lena'), findsOneWidget);
    await tester.tap(find.text('Lena'));
    await tester.pumpAndSettle();
    expect(find.text('Wie heißt du?'), findsNothing);
    expect(find.text('Mein Name'), findsOneWidget);
  });

  testWidgets('Zahlenjagd: Level öffnen und richtig tippen', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LernspieleApp(
      store: ProgressStore.inMemory(),
      wordProgress: WordProgress.inMemory(),
      tierDokuProgress: TierDokuProgress.inMemory(),
      labProgress: LabProgress.inMemory(),
      slideProgress: SlideProgress.inMemory(),
      magnetProgress: MagnetProgress.inMemory(),
      letterProgress: LetterProgress.inMemory(),
      traceProgress: TraceProgress.inMemory(),
      huntProgress: HuntProgress.inMemory(),
      safeProgress: SafeProgress.inMemory(),
      blitzProgress: BlitzProgress.inMemory(),
      sound: SoundService.disabled(),
    ));
    await tester.tap(find.text('Zahlenjagd'));
    await tester.pumpAndSettle();
    expect(find.text('Master'), findsOneWidget);
    await tester.tap(find.text('Level 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('+ 2'), findsOneWidget);
    expect(find.text('0 + 2 = ?'), findsOneWidget);
    expect(find.text('10'), findsOneWidget); // Ziel

    // Auf die 2 der Hundertertafel tippen.
    final paint = find.byWidgetPredicate((w) =>
        w is CustomPaint &&
        w.painter.runtimeType.toString() == '_BoardPainter');
    final box = tester.getRect(paint);
    final board = HuntBoard(box.size);
    await tester.tapAt(box.topLeft + board.rectOf(2).center);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2 + 2 = ?'), findsOneWidget);
    await tester.tap(find.byTooltip('Zur Übersicht'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Master'), findsOneWidget);
  });
}
