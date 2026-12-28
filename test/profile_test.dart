import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/blitzrechnen/blitz_progress.dart';
import 'package:ein_mal_eins/main.dart';
import 'package:ein_mal_eins/profile/pattern_pad.dart';
import 'package:ein_mal_eins/profile/player_data.dart';
import 'package:ein_mal_eins/profile/profile_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Zeichnet ein Muster auf das sichtbare Punktefeld.
Future<void> drawPattern(WidgetTester tester, List<int> dots) async {
  final rect = tester.getRect(find.byType(PatternPad));
  final cell = rect.width / 3;
  Offset at(int d) =>
      rect.topLeft + Offset((d % 3 + 0.5) * cell, (d ~/ 3 + 0.5) * cell);
  final gesture = await tester.startGesture(at(dots.first));
  for (var k = 1; k < dots.length; k++) {
    for (var i = 1; i <= 4; i++) {
      await gesture.moveTo(Offset.lerp(at(dots[k - 1]), at(dots[k]), i / 4)!);
      await tester.pump();
    }
  }
  await gesture.up();
  await tester.pump();
}

void main() {
  const l = [0, 1, 2, 5];
  const z = [0, 1, 2, 4, 6, 7, 8];

  test('Erster Start löscht alte Spielstände, Ton bleibt', () async {
    SharedPreferences.setMockInitialValues({
      'blitzrechnen_v1': '{"stars":{"1":3}}',
      'progress_v1': '{}',
      'sound_muted': true,
      'music_on': false,
    });
    final store = await ProfileStore.load();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'sound_muted', 'music_on'});
    expect(store.hasParentPattern, isFalse);
    expect(store.profiles, isEmpty);

    store.setParentPattern(l);
    final mia = store.addProfile(name: 'Mia', avatar: '🦊', pattern: z);
    expect(mia.prefix, 'p1_');

    // Spielstand im Profil speichern.
    final blitz = await BlitzProgress.load(prefix: mia.prefix);
    blitz.completeLevel(2, 3);
    expect(prefs.getString('p1_blitzrechnen_v1'), isNotNull);

    // Zweiter Start: nichts wird gelöscht.
    final again = await ProfileStore.load();
    expect(again.checkParent(l), isTrue);
    expect(again.checkParent(z), isFalse);
    expect(again.profiles.single.name, 'Mia');
    expect(again.profiles.single.pattern, z);
    final reloaded = await BlitzProgress.load(prefix: mia.prefix);
    expect(reloaded.starsFor(2), 3);

    // Muster neu setzen und Profil löschen.
    again.setPattern(mia.id, l);
    expect(again.profiles.single.pattern, l);
    await again.removeProfile(mia.id);
    expect(again.profiles, isEmpty);
    expect(prefs.getString('p1_blitzrechnen_v1'), isNull);
    expect(prefs.getBool('sound_muted'), isTrue);
  });

  test('Spielstände sind pro Profil getrennt', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await ProfileStore.load();
    final a = store.addProfile(name: 'Ali', avatar: '🐱', pattern: l);
    final b = store.addProfile(name: 'Ben', avatar: '🐶', pattern: z);
    final dataA = await PlayerData.load(a);
    dataA.blitzProgress.completeLevel(1, 3);
    final dataB = await PlayerData.load(b);
    expect(dataB.blitzProgress.starsFor(1), 0);
    expect((await PlayerData.load(a)).blitzProgress.starsFor(1), 3);
    // Der Profilname steht bei „Mein Name“.
    expect(dataA.traceProgress.name, 'Ali');
    expect(dataB.traceProgress.name, 'Ben');
  });

  test('Tier eines Profils ändern', () {
    final store = ProfileStore.inMemory();
    final mia = store.addProfile(name: 'Mia', avatar: '🦊', pattern: z);
    store.setAvatar(mia.id, '🐢');
    expect(store.byId(mia.id)!.avatar, '🐢');
    expect(store.byId(mia.id)!.pattern, z);
    expect(store.byId(99), isNull);
  });

  testWidgets('Eltern-Muster, Profil anlegen und anmelden', (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final profiles = ProfileStore.inMemory();
    await tester.pumpWidget(
      LernspieleApp(profiles: profiles, sound: SoundService.disabled()),
    );
    expect(find.text('Willkommen!'), findsOneWidget);

    // Eltern-Muster festlegen: zu kurz, dann zweimal gleich.
    await tester.tap(find.text('Eltern-Muster festlegen'));
    await tester.pumpAndSettle();
    await drawPattern(tester, [0, 1, 2]);
    expect(find.textContaining('zu wenige Punkte'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await drawPattern(tester, l);
    expect(find.textContaining('noch einmal'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await drawPattern(tester, l);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(profiles.checkParent(l), isTrue);

    // Danach geht es direkt zum ersten Profil.
    expect(find.text('Neues Profil'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Mia1 ');
    await tester.pump();
    expect(find.text('Mia'), findsOneWidget);
    await tester.tap(find.text('🦉'));
    await tester.tap(find.text('Weiter zum Muster'));
    await tester.pumpAndSettle();
    expect(find.text('Muster für Mia'), findsOneWidget);
    await drawPattern(tester, z);
    await tester.pump(const Duration(seconds: 1));
    await drawPattern(tester, z);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(profiles.profiles.single.avatar, '🦉');

    // Anmelden: erst falsch, dann richtig.
    expect(find.text('Wer spielt?'), findsOneWidget);
    await tester.tap(find.text('Mia'));
    await tester.pumpAndSettle();
    expect(find.text('Hallo Mia!'), findsOneWidget);
    await drawPattern(tester, l);
    expect(find.textContaining('nicht das richtige Muster'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await drawPattern(tester, z);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Was möchtest du spielen?'), findsOneWidget);

    // Hochkant (iPad, iPhone) liegt der Titel unter dem Spieler-Knopf.
    for (final (size, ratio) in [
      (const Size(1640, 2360), 2.0),
      (const Size(1206, 2622), 3.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$size');
      expect(
        tester
            .getRect(find.text('Lernspiele'))
            .overlaps(tester.getRect(find.text('Spieler wechseln'))),
        isFalse,
        reason: '$size',
      );
    }
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    await tester.pump();

    // Das Kind wählt selbst ein anderes Tier.
    await tester.tap(find.byTooltip('Tier ändern'));
    await tester.pumpAndSettle();
    expect(find.text('Wähle dein Tier'), findsOneWidget);
    await tester.tap(find.text('🐲'));
    await tester.pump();
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    expect(profiles.profiles.single.avatar, '🐲');
    expect(find.text('Was möchtest du spielen?'), findsOneWidget);
    expect(find.text('🐲'), findsOneWidget);

    // Spieler wechseln führt zurück zur Auswahl.
    await tester.tap(find.byTooltip('Spieler wechseln'));
    await tester.pumpAndSettle();
    expect(find.text('Wer spielt?'), findsOneWidget);
  });

  testWidgets('Neues Profil und Eltern-Bereich nur mit Eltern-Muster',
      (tester) async {
    tester.view.physicalSize = const Size(2360, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final profiles = ProfileStore.inMemory()
      ..setParentPattern(l)
      ..addProfile(name: 'Mia', avatar: '🦊', pattern: z);
    await tester.pumpWidget(
      LernspieleApp(profiles: profiles, sound: SoundService.disabled()),
    );

    await tester.tap(find.text('Neues Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Eltern-Muster'), findsOneWidget);
    await drawPattern(tester, z);
    expect(find.textContaining('nicht das richtige Muster'), findsOneWidget);
    await tester.tap(find.byTooltip('Zurück'));
    await tester.pumpAndSettle();
    expect(find.text('Wer spielt?'), findsOneWidget);

    // Eltern-Bereich: Profil löschen.
    await tester.tap(find.text('Eltern'));
    await tester.pumpAndSettle();
    await drawPattern(tester, l);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Eltern-Bereich'), findsOneWidget);
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();
    expect(find.text('Profil „Mia“ löschen?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Löschen'));
    await tester.pumpAndSettle();
    expect(profiles.profiles, isEmpty);
    expect(find.text('Noch kein Profil angelegt.'), findsOneWidget);
  });

  testWidgets('Eltern setzen Muster neu und löschen Profile, auch hochkant',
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
      final screen = Offset.zero & size / ratio;
      void fits(Finder finder) {
        expect(tester.takeException(), isNull, reason: '$size');
        final r = tester.getRect(finder);
        expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight),
            isTrue,
            reason: '$size $finder $r');
      }

      final profiles = ProfileStore.inMemory()
        ..setParentPattern(l)
        ..addProfile(name: 'Maximilian', avatar: '🦊', pattern: z);
      await tester.pumpWidget(LernspieleApp(
        key: UniqueKey(),
        profiles: profiles,
        sound: SoundService.disabled(),
      ));
      if (screen.height > screen.width) {
        expect(
          tester
              .getRect(find.text('Lernspiele'))
              .overlaps(tester.getRect(find.text('Eltern'))),
          isFalse,
          reason: '$size',
        );
      }

      Future<void> draw(List<int> pattern) async {
        fits(find.byType(PatternPad));
        await drawPattern(tester, pattern);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('Eltern'));
      await tester.pumpAndSettle();
      await draw(l);

      // Namensfeld beim Anlegen.
      await tester.tap(find.text('Neues Profil'));
      await tester.pumpAndSettle();
      fits(find.byType(TextField));
      expect(tester.getSize(find.byType(TextField)).width, greaterThan(100));
      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();

      fits(find.text('Maximilian'));
      fits(find.text('Neues Muster'));
      fits(find.text('Löschen'));
      await tester.tap(find.text('Neues Muster'));
      await tester.pumpAndSettle();
      await draw(l);
      await draw(l);
      expect(profiles.profiles.single.pattern, l, reason: '$size');

      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(profiles.profiles, hasLength(1));
      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Löschen'));
      await tester.pumpAndSettle();
      expect(profiles.profiles, isEmpty, reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });
}
