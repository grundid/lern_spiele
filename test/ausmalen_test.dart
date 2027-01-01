import 'dart:io';
import 'dart:math';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/ausmalen/coloring_data.dart';
import 'package:ein_mal_eins/ausmalen/coloring_screen.dart';
import 'package:ein_mal_eins/ausmalen/coloring_sheet.dart';
import 'package:ein_mal_eins/buchstaben/letter_level_screen.dart';
import 'package:ein_mal_eins/buchstaben/letter_levels.dart';
import 'package:ein_mal_eins/main.dart' show lernspieleTheme;
import 'package:ein_mal_eins/nachspuren/trace_progress.dart';
import 'package:ein_mal_eins/nachspuren/trace_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ColoringData data;
  setUpAll(() async => data = await ColoringData.load());

  final all = {for (final l in letterLevels) l.upper};

  test('zu jedem Buchstaben gibt es ein Bild mit höchstens sechs Farben', () {
    expect(data.pictures.keys, letterLevels.map((l) => l.upper));
    for (final p in data.pictures.values) {
      expect(p.word, startsWith(p.letter));
      expect(p.colors.length, inInclusiveRange(4, 6), reason: p.word);
      expect(data.palette.keys, containsAll(p.colors));
      expect(p.spots.length, greaterThan(40), reason: p.word);
    }
  });

  test('Buchstaben reichen immer und sind eindeutig', () {
    final random = Random(1);
    for (final practised in [
      <String>{},
      {'A'},
      {'I', 'L'},
      {'O', 'S'},
      all,
    ]) {
      for (final p in data.pictures.values) {
        for (var i = 0; i < 20; i++) {
          final helpers = pickHelpers(p.letter, practised,
              signs: p.colors.length, random: random);
          final signs = assignSigns(p, helpers);
          expect(signs.length, p.colors.length);
          expect(signs.values.toSet().length, signs.length);
          expect(signs[p.colors.first], startsWith(p.letter));
          // Großes I und kleines l sehen gleich aus.
          final used = {p.letter, ...helpers};
          expect(used.containsAll({'I', 'L'}), isFalse);
        }
      }
    }
  });

  test('kaum unterscheidbare Paare teilen sich eine Farbe', () {
    for (final l in ['C', 'I', 'J', 'L', 'S', 'V', 'Y']) {
      expect(signsOf(l), ['$l${l.toLowerCase()}']);
    }
    for (final l in ['A', 'E', 'G', 'M', 'R']) {
      expect(signsOf(l), [l, l.toLowerCase()]);
    }
  });

  test('geübte Buchstaben gehen vor, ähnliche kommen zuletzt', () {
    expect(pickHelpers('F', {'M', 'N'}, signs: 6), ['M', 'N']);
    expect(pickHelpers('M', {'G', 'B'}, signs: 6), ['B', 'G']);
    // Nur M ist geübt: mit den ersten Buchstaben auffüllen.
    expect(pickHelpers('F', {'M'}, signs: 6).first, 'M');
    // b und d nicht zusammen, solange es andere gibt.
    expect(pickHelpers('B', {'D', 'M', 'T'}, signs: 6), ['M', 'T']);
    expect(pickHelpers('Ä', all, signs: 6), isNot(contains('A')));
  });

  test('PDF: alle Blätter lassen sich erzeugen', () async {
    // Mit AUSMAL_PDF=<Ordner> landen die Blätter zum Ansehen auf der Platte.
    final target = Platform.environment['AUSMAL_PDF'];
    for (final p in data.pictures.values) {
      final signs = assignSigns(
          p,
          target == null
              ? pickHelpers(p.letter, all, signs: 6)
              : ['A', 'E', if (p.letter != 'I') 'L', 'M', 'O']
                  .where((l) => l != p.letter)
                  .toList());
      final bytes =
          await buildSheetPdf(data, p, signs, coloredPencils: p.letter != 'B');
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(10000));
      if (target != null) {
        File('$target/${p.word}.pdf').writeAsBytesSync(bytes);
      }
    }
  });

  testWidgets('Bild auswählen, Vorschau und Schwarz-weiß', (tester) async {
    for (final size in const [
      Size(1180, 820),
      Size(820, 1180),
      Size(780, 360),
      Size(360, 780)
    ]) {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final progress = TraceProgress.inMemory();
      for (final n in [1, 5, 12, 13, 15, 18]) {
        progress.completeLevel(n, 2);
      }
      await tester.pumpWidget(MaterialApp(
        theme: lernspieleTheme,
        key: UniqueKey(),
        home: ColoringSelectScreen(
            progress: progress, sound: SoundService.disabled()),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Ausmalblätter'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Affe'));
      final picture = find.byKey(const ValueKey('ausmalbild'));
      for (var i = 0; i < 100 && picture.evaluate().isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      // Zuerst kommt das Bild zum Ausmalen, das Blatt erst über den Drucker.
      expect(picture, findsOneWidget);
      expect(find.text('Drucken'), findsNothing);
      await tester.tap(find.byTooltip('Blatt ausdrucken'));
      await tester.pumpAndSettle();
      expect(find.text('Drucken'), findsOneWidget);
      expect(find.textContaining('Noch nicht nachgespurt'), findsNothing);
      // Dunkle Schrift auf den hellen Knöpfen, auch im dunklen Farbschema.
      for (final label in [
        'Bunte Stifte',
        'Schwarz-weiß',
        'Andere Buchstaben'
      ]) {
        final style = tester
            .widget<RichText>(find.descendant(
                of: find.text(label), matching: find.byType(RichText)))
            .text
            .style!;
        expect(style.color!.computeLuminance(), lessThan(.2), reason: label);
      }
      await tester.ensureVisible(find.text('Schwarz-weiß'));
      await tester.tap(find.text('Schwarz-weiß'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Andere Buchstaben'));
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('Andere Buchstaben'));
        await tester.pumpAndSettle();
      }
      final shown = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<SheetPainter>()
          .single
          .signs;
      await tester.tap(find.byTooltip('Zurück zum Ausmalen'));
      await tester.pumpAndSettle();
      // Die Stifte haben jetzt dieselben Buchstaben wie das Blatt.
      for (final MapEntry(:key, :value) in shown.entries) {
        expect(
            find.bySemanticsLabel(
                'Stift $key, ${value.split('').join(' und ')}'),
            findsOneWidget);
      }
      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();
      expect(find.text('Such dir ein Bild aus!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Übersicht: Karte „Ausmalblätter“ ist ganz zu sehen',
      (tester) async {
    addTearDown(tester.view.reset);
    final progress = TraceProgress.inMemory();
    final sound = SoundService.disabled();
    for (final size in const [
      Size(1180, 820), Size(820, 1180), Size(1366, 1024), Size(1024, 1366), //
      Size(780, 360), Size(360, 780), Size(844, 390), Size(390, 844),
    ]) {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      await tester.pumpWidget(MaterialApp(
        theme: lernspieleTheme,
        key: UniqueKey(),
        home: LetterLevelScreen(
          title: 'Nachspuren',
          subtitle: 'Fahre die Punkte nach!',
          progress: progress,
          starsFor: progress.starsFor,
          sound: sound,
          openLevel: (_) => const SizedBox(),
          extras: [
            (_, size) =>
                TraceNameCard(size: size, progress: progress, sound: sound),
            (_, size) =>
                ColoringCard(size: size, progress: progress, sound: sound),
          ],
        ),
      ));
      await tester.pumpAndSettle();
      for (final card in [TraceNameCard, ColoringCard]) {
        final rect = tester.getRect(find.byType(card));
        expect(rect.bottom, lessThanOrEqualTo(size.height), reason: '$size');
        expect(rect.right, lessThanOrEqualTo(size.width), reason: '$size');
      }
      await tester.tap(find.text('Ausmalblätter'));
      await tester.pumpAndSettle();
      expect(find.byType(ColoringSelectScreen), findsOneWidget);
    }
  });
}
