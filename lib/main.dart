import 'package:flutter/material.dart';

import 'audio/sound_service.dart';
import 'logic/progress_store.dart';
import 'screens/level_select_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await ProgressStore.load();
  final sound = await SoundService.load();
  runApp(EinMalEinsApp(store: store, sound: sound));
}

class EinMalEinsApp extends StatelessWidget {
  const EinMalEinsApp({super.key, required this.store, required this.sound});

  final ProgressStore store;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '1×1 Sternenflug',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: LevelSelectScreen(store: store, sound: sound),
    );
  }
}
