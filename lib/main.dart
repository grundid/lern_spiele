import 'package:flutter/material.dart';

import 'audio/sound_service.dart';
import 'profile/profile_screens.dart';
import 'profile/profile_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final profiles = await ProfileStore.load();
  final sound = await SoundService.load();
  runApp(LernspieleApp(profiles: profiles, sound: sound));
}

final lernspieleTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Colors.deepPurple,
    brightness: Brightness.dark,
  ),
);

class LernspieleApp extends StatelessWidget {
  const LernspieleApp({
    super.key,
    required this.profiles,
    required this.sound,
  });

  final ProfileStore profiles;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lernspiele',
      debugShowCheckedModeBanner: false,
      theme: lernspieleTheme,
      home: ProfileSelectScreen(profiles: profiles, sound: sound),
    );
  }
}
