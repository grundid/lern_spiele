import 'dart:math';

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/diktat/dictation_game_screen.dart';
import 'package:ein_mal_eins/diktat/dictation_lists_screen.dart';
import 'package:ein_mal_eins/diktat/dictation_store.dart';
import 'package:ein_mal_eins/diktat/school_keyboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sizes = [
  (Size(2360, 1640), 2.0),
  (Size(1640, 2360), 2.0),
  (Size(1206, 2622), 3.0),
  (Size(2622, 1206), 3.0),
];

void main() {
  Widget lists(DictationStore store) => MaterialApp(
        home:
            DictationListsScreen(store: store, sound: SoundService.disabled()),
      );
  Widget game(DictationStore store, DictationList list) => MaterialApp(
        home: DictationGameScreen(
          list: list,
          store: store,
          sound: SoundService.disabled(),
          random: Random(1),
        ),
      );
  void useSize(WidgetTester tester, (Size, double) s) {
    tester.view.physicalSize = s.$1;
    tester.view.devicePixelRatio = s.$2;
    addTearDown(tester.view.reset);
  }

  /// Tippt [word] auf der eigenen Tastatur, große Buchstaben mit Umschalten.
  Future<void> type(WidgetTester tester, String word) async {
    final keyboard = find.byType(SchoolKeyboard);
    Finder key(String c) =>
        find.descendant(of: keyboard, matching: find.text(c));
    for (final c in word.split('')) {
      if (c != c.toLowerCase()) {
        await tester.tap(find.bySemanticsLabel('Großbuchstabe'));
        await tester.pump();
      }
      await tester.tap(key(c));
      await tester.pump();
    }
  }

  test('Wörter zerlegen: Zeilen, Kommas, Doppelte, Umlaute', () {
    expect(parseWords(' Hund\n\nKatze, Maus;Hund \n der  Bär\nhund'),
        ['Hund', 'Katze', 'Maus', 'der Bär', 'hund']);
    expect(parseWords('Ba\u0308r'), ['Bär']);
  });

  test('Jedes Wort mindestens dreimal, Fehler kosten mehr', () {
    final w = DictationWord('Hund');
    expect(w.needed, 3);
    w.wrong = 1;
    expect(w.needed, 4);
    w.wrong = 20;
    expect(w.needed, 6);
  });

  test('Diktat endet, wenn alle Wörter sitzen; Falsche kommen öfter', () {
    for (var seed = 0; seed < 50; seed++) {
      final store = DictationStore.inMemory();
      final list = store.add(['eins', 'zwei', 'drei', 'vier', 'fünf']);
      final session = DictationSession(list, random: Random(seed));
      final asked = <String, int>{};
      String? last;
      while (session.current != null) {
        final word = session.current!;
        final open = list.words.where((w) => !w.done).length;
        if (open > 1) expect(word.text, isNot(last));
        last = word.text;
        final n = asked.update(word.text, (v) => v + 1, ifAbsent: () => 1);
        // „drei“ ist beim ersten Mal falsch.
        final wrong = word.text == 'drei' && n == 1;
        expect(session.submit(wrong ? 'drai' : word.text), !wrong);
        session.next();
      }
      expect(asked, {'eins': 3, 'zwei': 3, 'drei': 5, 'vier': 3, 'fünf': 3});
      expect(list.finished, isTrue);
      expect(store.learnedWords, 5);
    }
  });

  test('Falsch geschriebene Wörter werden bevorzugt', () {
    var tricky = 0;
    for (var seed = 0; seed < 400; seed++) {
      final list = DictationStore.inMemory().add(['a', 'b', 'c', 'd']);
      list.words.first.wrong = 1;
      if (DictationSession(list, random: Random(seed)).current!.text == 'a') {
        tricky++;
      }
    }
    // Ohne Gewicht wären es rund 100, mit Gewicht 4 von 7.
    expect(tricky, greaterThan(180));
  });

  test('Groß- und Kleinschreibung zählt', () {
    final list = DictationStore.inMemory().add(['Hund']);
    final session = DictationSession(list);
    expect(session.submit('hund'), isFalse);
    expect(session.submit('Hund '), isTrue);
  });

  test('Buchstabenvergleich findet Fehler und fehlende Buchstaben', () {
    expect(matchingLetters('Farad', 'Fahrrad'), everyElement(isTrue));
    expect(matchingLetters('Fahrrad', 'Farad').where((same) => !same),
        hasLength(2));
    expect(matchingLetters('Hunt', 'Hund'), [true, true, true, false]);
  });

  test('Neueste Liste zuerst, Lernstand wird gespeichert', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await DictationStore.load(prefix: 'p1_');
    store.add(['alt'], now: DateTime(2026, 12, 1));
    final list = store.add(['Hund', 'Maus'], now: DateTime(2026, 12, 27));
    store.add(['mittel'], now: DateTime(2026, 12, 5));
    list.words.first
      ..right = 2
      ..wrong = 1;
    store.save();

    final again = await DictationStore.load(prefix: 'p1_');
    expect([for (final l in again.lists) l.words.first.text],
        ['Hund', 'mittel', 'alt']);
    expect(again.lists.first.created, DateTime(2026, 12, 27));
    expect(again.lists.first.words.first.right, 2);
    expect(again.lists.first.words.first.wrong, 1);
    // Ein anderes Profil hat eigene Listen.
    expect((await DictationStore.load(prefix: 'p2_')).lists, isEmpty);

    // Beim Ändern behalten gebliebene Wörter ihren Stand.
    again.setWords(again.lists.first, ['Hund', 'Igel']);
    expect(again.lists.first.words.first.right, 2);
    expect(again.lists.first.words.last.text, 'Igel');
  });

  test('Datum', () {
    final now = DateTime(2026, 12, 27, 9);
    expect(dictationDate(DateTime(2026, 12, 27, 23), now: now),
        'Heute, 27. Dezember 2026');
    expect(dictationDate(DateTime(2026, 12, 26, 23), now: now),
        'Gestern, 26. Dezember 2026');
    expect(dictationDate(DateTime(2026, 3, 4), now: now), '4. März 2026');
  });

  test('Zusatztasten nur für Zeichen, die fehlen', () {
    expect(SchoolKeyboard.extrasFor(['Straße', 'E-Mail', 'zu Hause']), isEmpty);
    expect(SchoolKeyboard.extrasFor(['Café', "geht's"]), ["'", 'é']);
    expect(upperKey('ß'), 'ß');
    expect(upperKey('ä'), 'Ä');
  });

  testWidgets('Liste anlegen: ohne Vorschläge und Autokorrektur',
      (tester) async {
    useSize(tester, _sizes.first);
    final store = DictationStore.inMemory();
    await tester.pumpWidget(lists(store));
    await tester.tap(find.text('Neue Wörter'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
    expect(field.style!.fontFamily, 'Grundschrift');
    await tester.enterText(find.byType(TextField), 'Hund\nMaus\nHund');
    await tester.pump();
    expect(find.text('2 Wörter'), findsOneWidget);
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('Hund, Maus'), findsOneWidget);
    expect(find.textContaining('Heute, '), findsOneWidget);
    expect(find.text('0 von 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Liste löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();
    expect(store.lists, isEmpty);
  });

  testWidgets('Diktat mit Fehler durchspielen', (tester) async {
    useSize(tester, _sizes.first);
    final store = DictationStore.inMemory();
    final list = store.add(['Bär', 'Fuß']);
    await tester.pumpWidget(game(store, list));
    // Kein Eingabefeld, also keine Systemtastatur mit Vorschlägen.
    expect(find.byType(EditableText), findsNothing);
    final state = tester.state(find.byType(DictationGameScreen)) as dynamic;
    DictationWord? current() => state.currentForTest as DictationWord?;

    // Zuerst falsch: klein geschrieben.
    final first = current()!;
    await type(tester, first.text.toLowerCase());
    await tester.tap(find.text('Fertig'));
    await tester.pump();
    expect(find.text('Achte auf groß und klein!'), findsOneWidget);
    expect(first.wrong, 1);
    await tester.tap(find.text('Weiter'));
    await tester.pump();
    expect(current(), isNot(first));

    var turns = 0;
    while (current() != null) {
      expect(++turns, lessThan(20));
      await type(tester, current()!.text);
      await tester.tap(find.text('Fertig'));
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(turns, 7); // 4 + 3
    await tester.pumpAndSettle();
    expect(find.text('Geschafft!'), findsOneWidget);
    expect(find.text(first.text), findsOneWidget); // knifflig
    expect(store.learnedWords, 2);

    // Nochmal üben beginnt von vorn, die Sterne bleiben.
    await tester.tap(find.text('Nochmal üben'));
    await tester.pump();
    expect(current(), isNotNull);
    expect(list.doneCount, 0);
    expect(store.learnedWords, 2);
  });

  testWidgets('Angeschlossene Tastatur', (tester) async {
    final store = DictationStore.inMemory();
    final list = store.add(['ab']);
    await tester.pumpWidget(game(store, list));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(list.words.single.right, 1);
  });

  testWidgets('Alles passt auf iPad und iPhone', (tester) async {
    for (final size in _sizes) {
      useSize(tester, size);
      final store = DictationStore.inMemory();
      await tester.pumpWidget(lists(store));
      expect(tester.takeException(), isNull, reason: 'leer $size');
      // Mit Zusatztaste und langem Wort.
      final list =
          store.add(['Donaudampfschifffahrtsgesellschaft', 'Café', 'Zoo']);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'Liste $size');

      await tester.pumpWidget(game(store, list));
      await type(tester, 'xxxx');
      expect(tester.takeException(), isNull, reason: 'Diktat $size');
      await tester.tap(find.text('Fertig'));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'Fehler $size');
      for (final w in list.words) {
        w.right = 6;
      }
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Geschafft!'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Fertig $size');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
