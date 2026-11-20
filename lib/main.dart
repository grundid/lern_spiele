import 'package:flutter/material.dart';

import 'audio/sound_service.dart';
import 'logic/progress_store.dart';
import 'screens/main_menu_screen.dart';
import 'tierdoku/tierdoku_progress.dart';
import 'wordsearch/word_progress.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await ProgressStore.load();
  final wordProgress = await WordProgress.load();
  final tierDokuProgress = await TierDokuProgress.load();
  final sound = await SoundService.load();
  runApp(EinMalEinsApp(
    store: store,
    wordProgress: wordProgress,
    tierDokuProgress: tierDokuProgress,
    sound: sound,
  ));
}

class EinMalEinsApp extends StatelessWidget {
  const EinMalEinsApp({
    super.key,
    required this.store,
    required this.wordProgress,
    required this.tierDokuProgress,
    required this.sound,
  });

  final ProgressStore store;
  final WordProgress wordProgress;
  final TierDokuProgress tierDokuProgress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ein Mal Eins',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: MainMenuScreen(
        store: store,
        wordProgress: wordProgress,
        tierDokuProgress: tierDokuProgress,
        sound: sound,
      ),
    );
  }
}
