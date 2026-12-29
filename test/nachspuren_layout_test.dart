import 'package:ein_mal_eins/audio/sound_service.dart';
import 'package:ein_mal_eins/buchstaben/letter_levels.dart';
import 'package:ein_mal_eins/nachspuren/trace_progress.dart';
import 'package:ein_mal_eins/nachspuren/trace_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in const [
    Size(820, 1180), Size(1180, 820), Size(744, 1133), Size(810, 1080), //
    Size(1024, 1366), Size(1366, 1024), Size(390, 844), Size(844, 390),
    Size(375, 667), Size(412, 915), Size(915, 412),
  ]) {
    testWidgets('Nachspuren passt auf $size', (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      // Statusleiste und Home-Balken.
      tester.view.padding = const FakeViewPadding(top: 48, bottom: 40);
      addTearDown(tester.view.reset);
      final progress = TraceProgress.inMemory();
      final sound = SoundService.disabled();
      for (final screen in [
        TraceScreen(
            key: UniqueKey(),
            level: letterLevels[9],
            progress: progress,
            sound: sound),
        TraceScreen(
            key: UniqueKey(),
            name: 'Maximilian',
            progress: progress,
            sound: sound),
      ]) {
        await tester.pumpWidget(MaterialApp(home: screen));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        for (final label in ['Löschen', 'Anhören']) {
          expect(find.text(label).hitTestable(), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}
