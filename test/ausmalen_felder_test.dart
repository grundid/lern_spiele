import 'dart:io';
import 'dart:ui' as ui;

import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/ausmalen/coloring_data.dart';
import 'package:ein_mal_eins/ausmalen/coloring_fields.dart';
import 'package:ein_mal_eins/ausmalen/coloring_paint_screen.dart';
import 'package:ein_mal_eins/ausmalen/coloring_sheet.dart';
import 'package:ein_mal_eins/main.dart' show lernspieleTheme;
import 'package:ein_mal_eins/nachspuren/trace_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ColoringData data;
  setUpAll(() async => data = await ColoringData.load());

  test('Zeichen werden verständlich vorgelesen', () {
    expect(spokenSign('M'), 'großes Emm');
    expect(spokenSign('m'), 'kleines Emm');
    expect(spokenSign('Oo'), 'O');
    expect(spokenSign('o'), 'O');
  });

  test('angefangene Bilder werden gespeichert', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await TraceProgress.load();
    a.saveColoring('F', const SavedColoring({'rot': 'F'}, {3, 5}));
    a.saveColoring('A', const SavedColoring({'rot': 'A'}, {}, finished: true));
    final b = await TraceProgress.load();
    expect(b.coloringFor('F')!.signs, {'rot': 'F'});
    expect(b.coloringFor('F')!.done, {3, 5});
    expect(b.coloringFor('F')!.finished, isFalse);
    expect(b.coloringFor('A')!.finished, isTrue);
    expect(b.coloringFor('B'), isNull);
  });

  testWidgets(
      'jeder Buchstabe liegt in einem Feld seiner Farbe, und '
      'ausgemalt sieht das Bild aus wie die Vorlage', (tester) async {
    final target = Platform.environment['AUSMAL_BILD'];
    final bad = <String>[];
    await tester.runAsync(() async {
      for (final p in data.pictures.values) {
        final fields = await ColoringFields.build(data, p);
        for (final (i, s) in p.spots.indexed) {
          final f = fields.fieldAt(Offset(s.x, s.y));
          expect(f, isNotNull, reason: '${p.word} $i');
          expect(fields.fields[f!].color, s.color, reason: '${p.word} $i');
          expect(fields.fields[f].spots, contains(i), reason: p.word);
        }

        // Alle Felder ausgemalt = fertiges Bild.
        Future<ui.Image> render(void Function(Canvas) paint) {
          final r = ui.PictureRecorder();
          paint(Canvas(r)..scale(.5));
          return r.endRecording().toImage(930, 715);
        }

        final painted = await render((c) {
          c.drawColor(Colors.white, BlendMode.src);
          for (final f in fields.fields) {
            f.draw(c);
          }
          final r = ui.PictureRecorder();
          drawPicture(CanvasSurface(Canvas(r)), data, p,
              fillOf: (i) => p.parts[i].fill ?? 0xFFFFFFFF);
          drawLinesOver(c, r.endRecording(), Size(data.width, data.height));
        });
        final wanted =
            await render((c) => drawPicture(CanvasSurface(c), data, p));
        final a = (await painted.toByteData())!.buffer.asUint8List();
        final b = (await wanted.toByteData())!.buffer.asUint8List();
        var wrong = 0;
        for (var i = 0; i < a.length; i += 4) {
          final d = (a[i] - b[i]).abs() +
              (a[i + 1] - b[i + 1]).abs() +
              (a[i + 2] - b[i + 2]).abs();
          if (d > 150) wrong++;
        }
        if (target != null) {
          // ignore: avoid_print
          print('${p.word}: ${fields.fields.length} Felder, $wrong Punkte');
          final png = await painted.toByteData(format: ui.ImageByteFormat.png);
          final ref = await wanted.toByteData(format: ui.ImageByteFormat.png);
          File('$target/${p.word}_soll.png')
              .writeAsBytesSync(ref!.buffer.asUint8List());
          File('$target/${p.word}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        }
        if (wrong > 930 * 715 * .001) bad.add('${p.word}: $wrong');
        fields.dispose();
      }
    });
    expect(bad, isEmpty);
  });

  for (final size in const [
    Size(1180, 820), Size(820, 1180), Size(780, 360), Size(360, 740), //
  ]) {
    testWidgets('Bild ausmalen auf $size', (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final picture = data.pictures['F']!;
      final signs = assignSigns(picture, ['M', 'O', 'A']);
      final progress = TraceProgress.inMemory();

      Future<void> open() async {
        await tester.pumpWidget(MaterialApp(
          theme: lernspieleTheme,
          home: ColoringPaintScreen(
            key: UniqueKey(),
            data: data,
            picture: picture,
            signs: signs,
            progress: progress,
            sound: SoundService.disabled(),
          ),
        ));
        for (var i = 0;
            i < 100 &&
                find.byKey(const ValueKey('ausmalbild')).evaluate().isEmpty;
            i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump();
        }
      }

      Rect? place;
      Future<void> tap(int spot) async {
        final rect = tester.getRect(find.byKey(const ValueKey('ausmalbild')));
        // Das Bild bleibt stehen, egal wie lang der Hinweis darüber ist.
        expect(rect, place ??= rect);
        final s = picture.spots[spot];
        await tester
            .tapAt(rect.topLeft + Offset(s.x, s.y) * (rect.width / data.width));
        await tester.pump(const Duration(milliseconds: 50));
      }

      Finder pen(String color) =>
          find.bySemanticsLabel(RegExp('^Stift $color,'));

      await open();
      await tap(0);
      expect(find.text('Nimm zuerst einen Stift!'), findsOneWidget);
      expect(progress.coloringFor('F'), isNull);

      // Falscher Stift malt nicht.
      final first = picture.spots[0].color;
      final other = picture.colors.firstWhere((c) => c != first);
      final far =
          picture.spots.indexWhere((s) => s.color == first && s.size > 60);
      await tester.tap(pen(other));
      await tap(far);
      expect(find.textContaining('Welcher Stift passt?'), findsOneWidget);
      expect(progress.coloringFor('F'), isNull);

      await tester.tap(pen(first));
      await tap(far);
      expect(progress.coloringFor('F')!.done, contains(far));

      // Schließen und weitermalen, bis alles fertig ist.
      await tester.pumpWidget(const SizedBox());
      await open();
      expect(find.text('Hier geht es weiter!'), findsOneWidget);
      for (final color in picture.colors) {
        await tester.tap(pen(color));
        await tester.pump(const Duration(milliseconds: 300));
        for (final (i, s) in picture.spots.indexed) {
          if (s.color == color) await tap(i);
        }
      }
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Geschafft!'), findsOneWidget);
      expect(progress.coloringFor('F')!.finished, isTrue);
      await tester.tap(find.text('Nochmal malen'));
      await tester.pump();
      expect(find.text('Geschafft!'), findsNothing);
      expect(progress.coloringFor('F')!.finished, isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  }
}
