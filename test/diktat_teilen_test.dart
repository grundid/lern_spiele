import 'dart:convert';

import 'package:ein_mal_eins/diktat/dictation_code.dart';
import 'package:ein_mal_eins/diktat/dictation_share_screens.dart';
import 'package:ein_mal_eins/diktat/dictation_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final day = DateTime(2026, 12, 27, 15, 30);
  // Viele verschiedene Wörter, damit sie nicht in einen Code passen.
  final many = [
    for (var i = 0; i < 300; i++)
      'Wört${(i * 7919 % 100003).toRadixString(36)}ß',
  ];

  test('Hin und zurück: Umlaute, Leerzeichen, Datum, Kennung', () {
    final codes = encodeList(SharedList(
        id: 'abc',
        created: day,
        words: const ['Bär', 'Straße', 'der Café-Tisch']));
    expect(codes, hasLength(1));
    // Nur einfache Zeichen, sonst liest mancher Scanner Umlaute falsch.
    expect(codes.single.codeUnits.every((c) => c < 128), isTrue);
    final list = ListCollector().add(codes.single)!;
    expect(list.id, 'abc');
    expect(list.created, day);
    expect(list.words, ['Bär', 'Straße', 'der Café-Tisch']);
  });

  test('100 normale Wörter passen in höchstens zwei Codes', () {
    final codes = encodeList(
        SharedList(id: 'x', created: day, words: many.sublist(0, 100)));
    expect(codes.length, lessThanOrEqualTo(2));
  });

  test('Lange Listen: mehrere Codes in beliebiger Reihenfolge', () {
    final codes = encodeList(SharedList(id: 'x', created: day, words: many));
    expect(codes.length, greaterThan(2));
    final c = ListCollector();
    SharedList? list;
    for (final code in [...codes.reversed.skip(1), codes.first, codes.last]) {
      expect(list, isNull);
      list = c.add(code);
    }
    expect(list!.words, many);
  });

  test('Fremde, beschädigte und gemischte Codes', () {
    final c = ListCollector();
    expect(c.add('https://example.com'), isNull);
    expect(c.add('LERNDIKTAT1:00000000:1:1:quatsch'), isNull);
    expect(c.add('LERNDIKTAT1:x:0:99999:'), isNull);
    final code =
        encodeList(SharedList(id: 'x', created: day, words: const ['Hund']))
            .single;
    expect(
        c.add(code.replaceRange(40, 41, code[40] == 'A' ? 'B' : 'A')), isNull);
    // Mitten in einer langen Liste kommt eine andere: Die zählt.
    c.add(encodeList(SharedList(id: 'y', created: day, words: many)).first);
    expect(c.add(code)!.words, ['Hund']);
  });

  test('Empfangen: neu anlegen, dann nur aktualisieren', () {
    final a = DictationStore.inMemory();
    final b = DictationStore.inMemory();
    final list = a.add(['Hund', 'Maus'], now: day);
    SharedList send() =>
        ListCollector().add(encodeList(SharedList.of(list)).single)!;

    b.receive(send());
    expect(b.lists.single.created, day);
    b.lists.single.words.first
      ..right = 3
      ..learned = true;

    a.setWords(list, ['Hund', 'Igel']);
    b.receive(send());
    expect(b.lists, hasLength(1));
    expect([for (final w in b.lists.single.words) w.text], ['Hund', 'Igel']);
    expect(b.lists.single.words.first.done, isTrue);
    expect(b.lists.single.words.last.right, 0);
  });

  test('Alte Listen mit Nummern bekommen einmalig eine Kennung', () async {
    SharedPreferences.setMockInitialValues({
      'diktat_v1': jsonEncode({
        'lists': [
          {
            'id': 1,
            'created': day.toIso8601String(),
            'words': [
              {'t': 'Hund', 'r': 2, 'w': 1, 'l': false},
            ],
          },
        ],
      }),
    });
    final list = (await DictationStore.load()).lists.single;
    expect(list.id, hasLength(12));
    expect(list.words.single.right, 2);
    expect((await DictationStore.load()).lists.single.id, list.id);
  });

  testWidgets('Teilen zeigt den Code, bei langen Listen im Wechsel',
      (tester) async {
    addTearDown(tester.view.reset);
    for (final (size, ratio) in [
      (const Size(2360, 1640), 2.0),
      (const Size(1206, 2622), 3.0),
      (const Size(2622, 1206), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      final store = DictationStore.inMemory();
      await tester.pumpWidget(MaterialApp(
          home: DictationShareScreen(list: store.add(many, now: day))));
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.textContaining('Code 1 von'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.textContaining('Code 2 von'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Scannen: prüfen, bestätigen, übernehmen', (tester) async {
    final store = DictationStore.inMemory();
    late ValueChanged<String> scan;
    Widget app() => MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => DictationScanScreen(
                  store: store,
                  camera: (onCode) {
                    scan = onCode;
                    return const Placeholder();
                  },
                ),
              )),
              child: const Text('start'),
            ),
          ),
        );
    await tester.pumpWidget(app());
    final shared =
        SharedList(id: 'x', created: day, words: const ['Bär', 'Zoo']);

    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();
    scan('irgendwas');
    await tester.pump();
    expect(find.text('Übernehmen'), findsNothing);
    scan(encodeList(shared).single);
    await tester.pump();
    expect(find.text('Bär, Zoo'), findsOneWidget);
    expect(store.lists, isEmpty); // erst nach dem Bestätigen
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    expect(store.lists.single.words, hasLength(2));

    // Nochmal dieselbe Liste: nichts doppelt.
    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();
    scan(encodeList(shared).single);
    await tester.pump();
    expect(find.text('Diese Liste ist schon da.'), findsOneWidget);
    await tester.tap(find.text('Zur Übersicht'));
    await tester.pumpAndSettle();
    expect(store.lists, hasLength(1));
  });
}
