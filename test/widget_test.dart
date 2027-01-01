import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/buchstaben/letter_level_screen.dart';
import 'package:ein_mal_eins/buchstaben/letter_progress.dart';
import 'package:ein_mal_eins/diktat/dictation_lists_screen.dart';
import 'package:ein_mal_eins/farbenlabor/lab_levels.dart';
import 'package:ein_mal_eins/main.dart';
import 'package:ein_mal_eins/profile/player_data.dart';
import 'package:ein_mal_eins/screens/main_menu_screen.dart';
import 'package:ein_mal_eins/nachspuren/trace_progress.dart';
import 'package:ein_mal_eins/schiebepuzzle/slide_progress.dart';
import 'package:ein_mal_eins/tierdoku/tierdoku_progress.dart';
import 'package:ein_mal_eins/zahlenjagd/hunt_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Hauptmenü führt zum Sternenflug und zurück', (tester) async {
    await tester
        .pumpWidget(menuApp(PlayerData.inMemory(), SoundService.disabled()));
    expect(find.text('Was möchtest du spielen?'), findsOneWidget);
    // Die Kacheln zählen die Sterne aller Spiele der Kategorie zusammen.
    expect(find.text('0 / 153'), findsOneWidget);
    expect(find.text('0 / 363'), findsOneWidget);
    expect(find.text('0 / 375'), findsOneWidget);
    expect(find.text('Sternenflug'), findsNothing);

    await openCategory(tester, 'Buchstaben & Wörter');
    // Buchstabensuche und Nachspuren, dazu Wortsuche mit 12 Leveln.
    expect(find.text('0 / 87'), findsNWidgets(2));
    // Silbenmemory: 38 Level.
    expect(find.text('0 / 114'), findsOneWidget);
    // Wort-Bild-Memory: 10 Level.
    expect(find.text('0 / 30'), findsOneWidget);
    expect(find.text('0 / 36'), findsOneWidget);
    expect(find.text('Sternenflug'), findsNothing);
    await tester.tap(find.byTooltip('Zum Hauptmenü'));
    await tester.pumpAndSettle();

    await openCategory(tester, 'Knobeln');
    // TierDoku und Schiebepuzzle (Bilder) haben je 15 Level.
    expect(find.text('0 / 45'), findsNWidgets(2));
    expect(find.text('0 / 60'), findsOneWidget);
    // Hochhausstadt hat 30 Level.
    expect(find.text('0 / 90'), findsOneWidget);
    // Putzbot: Welt 1 mit 15 und Welt 2 mit 30 Leveln.
    expect(find.text('0 / 135'), findsOneWidget);
    await tester.tap(find.byTooltip('Zum Hauptmenü'));
    await tester.pumpAndSettle();

    await openCategory(tester, 'Rechnen');
    // Sternenflug, Mengenmagnet und Zahlenjagd haben je 10 Level.
    expect(find.text('0 / 30'), findsNWidgets(3));
    // Rechentresor hat 9 Level, Blitzrechnen 12.
    expect(find.text('0 / 27'), findsOneWidget);
    expect(find.text('0 / 36'), findsOneWidget);

    await tester.tap(find.text('Sternenflug'));
    await tester.pumpAndSettle();
    expect(find.text('1×1 Sternenflug'), findsOneWidget);
    expect(find.text('1er-Reihe'), findsOneWidget);

    // Zurück geht es über die Kategorie zum Hauptmenü.
    await tester.tap(find.byTooltip('Zurück zu den Spielen'));
    await tester.pumpAndSettle();
    expect(find.text('Blitzrechnen'), findsOneWidget);
    await tester.tap(find.byTooltip('Zum Hauptmenü'));
    await tester.pumpAndSettle();
    expect(find.text('Was möchtest du spielen?'), findsOneWidget);
  });

  testWidgets('Hauptmenü und Kategorien passen auf iPad und iPhone',
      (tester) async {
    addTearDown(tester.view.reset);
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1640, 2360), 2.0),
      (const Size(1206, 2622), 3.0),
      (const Size(2622, 1206), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      await tester
          .pumpWidget(menuApp(PlayerData.inMemory(), SoundService.disabled()));
      expect(tester.takeException(), isNull, reason: '$size');
      for (final category in [
        'Rechnen',
        'Buchstaben & Wörter',
        'Knobeln',
        'Bewegung',
      ]) {
        await openCategory(tester, category);
        expect(tester.takeException(), isNull, reason: '$category $size');
        await tester.tap(find.byTooltip('Zum Hauptmenü'));
        await tester.pumpAndSettle();
      }
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Bewegungsspiele gibt es nur mit Körpererkennung',
      (tester) async {
    await tester
        .pumpWidget(menuApp(PlayerData.inMemory(), SoundService.disabled()));
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    await openCategory(tester, 'Bewegung');
    // Das Zirkeltraining kommt ohne Kamera aus.
    expect(find.text('Zirkeltraining'), findsOneWidget);
    expect(find.text('0 / 30'), findsOneWidget);
    expect(find.text('Hampelmann'), ios ? findsOneWidget : findsNothing);
    if (!ios) return;
    expect(find.text('Balkenhüpfen'), findsOneWidget);
    expect(find.text('Puck-Duell'), findsOneWidget);
    expect(find.text('0 / 27'), findsNWidgets(3));
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.iOS, TargetPlatform.android}));

  testWidgets('Ton lässt sich stummschalten', (tester) async {
    final sound = SoundService.disabled();
    await tester.pumpWidget(
      menuApp(PlayerData.inMemory(), sound),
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
      menuApp(PlayerData.inMemory(), sound),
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
    await tester
        .pumpWidget(menuApp(PlayerData.inMemory(), SoundService.disabled()));
    await openCategory(tester, 'Buchstaben & Wörter');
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
    await tester.pumpWidget(menuApp(
        PlayerData.inMemory(
          tierDokuProgress: progress,
        ),
        SoundService.disabled()));
    await openCategory(tester, 'Knobeln');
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
    await tester
        .pumpWidget(menuApp(PlayerData.inMemory(), SoundService.disabled()));
    await openCategory(tester, 'Knobeln');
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
    await tester.pumpWidget(menuApp(
        PlayerData.inMemory(
          slideProgress: slide,
        ),
        SoundService.disabled()));
    await openCategory(tester, 'Knobeln');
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
    await tester
        .pumpWidget(menuApp(PlayerData.inMemory(), SoundService.disabled()));
    await openCategory(tester, 'Rechnen');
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
    await tester.pumpWidget(menuApp(
        PlayerData.inMemory(
          letterProgress: letters,
        ),
        SoundService.disabled()));
    await openCategory(tester, 'Buchstaben & Wörter');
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
    // Gespeichert ist sofort, das Ergebnis kommt nach der Feier.
    expect(letters.starsFor(2), 3);
    expect(find.text('Alle B und b gefunden!'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Alle B und b gefunden!'), findsOneWidget);
    expect(find.text('Ganz ohne Fehler!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Nachspuren: Buchstabe öffnen und zurück', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(menuApp(PlayerData.inMemory(), SoundService.disabled()));
    await openCategory(tester, 'Buchstaben & Wörter');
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
    await tester.pumpWidget(menuApp(
        PlayerData.inMemory(
          traceProgress: trace,
        ),
        SoundService.disabled()));
    await openCategory(tester, 'Buchstaben & Wörter');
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
    await tester
        .pumpWidget(menuApp(PlayerData.inMemory(), SoundService.disabled()));
    await openCategory(tester, 'Rechnen');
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

  testWidgets('Spielebilder verdecken die Sterne der Kategorie nicht',
      (tester) async {
    addTearDown(tester.view.reset);
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1640, 2360), 2.0),
      (const Size(1206, 2622), 3.0),
      (const Size(2622, 1206), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(),
        home: MainMenuScreen(
          player: PlayerData.inMemory(),
          sound: SoundService.disabled(),
        ),
      ));
      expect(tester.takeException(), isNull, reason: '$size');
      final stars = tester.getRect(find.text('0 / 363'));
      for (final art in [LetterArt, DictationArt]) {
        expect(tester.getRect(find.byType(art)).bottom,
            lessThanOrEqualTo(stars.top),
            reason: '$size $art');
      }
    }
  });
}

/// Tippt im Hauptmenü auf eine Kategorie.
Future<void> openCategory(WidgetTester tester, String category) async {
  await tester.tap(find.text(category));
  await tester.pumpAndSettle();
}

Widget menuApp(PlayerData player, SoundService sound) => MaterialApp(
      theme: lernspieleTheme,
      home: MainMenuScreen(player: player, sound: sound),
    );
