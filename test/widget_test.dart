import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/logic/progress_store.dart';
import 'package:ein_mal_eins/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Startbildschirm zeigt Titel und Level', (tester) async {
    await tester.pumpWidget(EinMalEinsApp(
      store: ProgressStore.inMemory(),
      sound: SoundService.disabled(),
    ));
    expect(find.text('1×1 Sternenflug'), findsOneWidget);
    expect(find.text('1er-Reihe'), findsOneWidget);
  });

  testWidgets('Ton lässt sich stummschalten', (tester) async {
    final sound = SoundService.disabled();
    await tester.pumpWidget(
      EinMalEinsApp(store: ProgressStore.inMemory(), sound: sound),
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
      EinMalEinsApp(store: ProgressStore.inMemory(), sound: sound),
    );
    expect(sound.musicOn, isTrue);
    await tester.tap(find.byTooltip('Musik ausschalten'));
    await tester.pump();
    expect(sound.musicOn, isFalse);
    expect(find.byTooltip('Musik einschalten'), findsOneWidget);
  });
}
