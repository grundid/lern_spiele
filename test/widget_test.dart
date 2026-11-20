import 'package:ein_mal_eins/logic/progress_store.dart';
import 'package:ein_mal_eins/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Startbildschirm zeigt Titel und Level', (tester) async {
    await tester.pumpWidget(EinMalEinsApp(store: ProgressStore.inMemory()));
    expect(find.text('1×1 Sternenflug'), findsOneWidget);
    expect(find.text('1er-Reihe'), findsOneWidget);
  });
}
