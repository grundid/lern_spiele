import 'package:flutter/material.dart';

import 'audio/sound_service.dart';
import 'blitzrechnen/blitz_progress.dart';
import 'buchstaben/letter_progress.dart';
import 'logic/progress_store.dart';
import 'nachspuren/trace_progress.dart';
import 'rechentresor/safe_progress.dart';
import 'screens/main_menu_screen.dart';
import 'farbenlabor/lab_progress.dart';
import 'mengenmagnet/magnet_progress.dart';
import 'schiebepuzzle/slide_progress.dart';
import 'tierdoku/tierdoku_progress.dart';
import 'wordsearch/word_progress.dart';
import 'zahlenjagd/hunt_progress.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await ProgressStore.load();
  final wordProgress = await WordProgress.load();
  final tierDokuProgress = await TierDokuProgress.load();
  final labProgress = await LabProgress.load();
  final slideProgress = await SlideProgress.load();
  final magnetProgress = await MagnetProgress.load();
  final letterProgress = await LetterProgress.load();
  final traceProgress = await TraceProgress.load();
  final huntProgress = await HuntProgress.load();
  final safeProgress = await SafeProgress.load();
  final blitzProgress = await BlitzProgress.load();
  final sound = await SoundService.load();
  runApp(LernspieleApp(
    store: store,
    wordProgress: wordProgress,
    tierDokuProgress: tierDokuProgress,
    labProgress: labProgress,
    slideProgress: slideProgress,
    magnetProgress: magnetProgress,
    letterProgress: letterProgress,
    traceProgress: traceProgress,
    huntProgress: huntProgress,
    safeProgress: safeProgress,
    blitzProgress: blitzProgress,
    sound: sound,
  ));
}

class LernspieleApp extends StatelessWidget {
  const LernspieleApp({
    super.key,
    required this.store,
    required this.wordProgress,
    required this.tierDokuProgress,
    required this.labProgress,
    required this.slideProgress,
    required this.magnetProgress,
    required this.letterProgress,
    required this.traceProgress,
    required this.huntProgress,
    required this.safeProgress,
    required this.blitzProgress,
    required this.sound,
  });

  final ProgressStore store;
  final WordProgress wordProgress;
  final TierDokuProgress tierDokuProgress;
  final LabProgress labProgress;
  final SlideProgress slideProgress;
  final MagnetProgress magnetProgress;
  final LetterProgress letterProgress;
  final TraceProgress traceProgress;
  final HuntProgress huntProgress;
  final SafeProgress safeProgress;
  final BlitzProgress blitzProgress;
  final SoundService sound;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lernspiele',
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
        labProgress: labProgress,
        slideProgress: slideProgress,
        magnetProgress: magnetProgress,
        letterProgress: letterProgress,
        traceProgress: traceProgress,
        huntProgress: huntProgress,
        safeProgress: safeProgress,
        blitzProgress: blitzProgress,
        sound: sound,
      ),
    );
  }
}
