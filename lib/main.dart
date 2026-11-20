import 'package:flutter/material.dart';

import 'logic/progress_store.dart';
import 'screens/level_select_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await ProgressStore.load();
  runApp(EinMalEinsApp(store: store));
}

class EinMalEinsApp extends StatelessWidget {
  const EinMalEinsApp({super.key, required this.store});

  final ProgressStore store;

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
      home: LevelSelectScreen(store: store),
    );
  }
}
