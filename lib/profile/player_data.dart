import 'package:flutter/foundation.dart';

import '../blitzrechnen/blitz_progress.dart';
import '../buchstaben/letter_progress.dart';
import '../farbenlabor/lab_progress.dart';
import '../diktat/dictation_store.dart';
import '../balken/beam_progress.dart';
import '../hampelmann/jack_progress.dart';
import '../hochhaus/tower_progress.dart';
import '../silben/syllable_progress.dart';
import '../logic/progress_store.dart';
import '../mengenmagnet/magnet_progress.dart';
import '../nachspuren/trace_progress.dart';
import '../puck/puck_progress.dart';
import '../putzbot/putzbot_progress.dart';
import '../rechentresor/safe_progress.dart';
import '../schiebepuzzle/slide_progress.dart';
import '../tierdoku/tierdoku_progress.dart';
import '../wordsearch/word_progress.dart';
import '../logic/level_progress.dart';
import '../zahlenjagd/hunt_progress.dart';
import '../zirkel/circuit_store.dart';
import 'profile_store.dart';

/// Alle Spielstände eines Spielers.
class PlayerData {
  PlayerData({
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
    required this.putzbotProgress,
    required this.towerProgress,
    required this.syllableProgress,
    required this.pictureProgress,
    required this.typeProgress,
    required this.jackProgress,
    required this.beamProgress,
    required this.puckProgress,
    required this.circuit,
    required this.dictation,
  });

  /// Für Tests: ohne Speicherung; einzelne Spielstände lassen sich vorgeben.
  factory PlayerData.inMemory({
    ProgressStore? store,
    WordProgress? wordProgress,
    TierDokuProgress? tierDokuProgress,
    LabProgress? labProgress,
    SlideProgress? slideProgress,
    MagnetProgress? magnetProgress,
    LetterProgress? letterProgress,
    TraceProgress? traceProgress,
    HuntProgress? huntProgress,
    SafeProgress? safeProgress,
    BlitzProgress? blitzProgress,
    PutzbotProgress? putzbotProgress,
    TowerProgress? towerProgress,
    SyllableProgress? syllableProgress,
    LevelProgress? pictureProgress,
    LevelProgress? typeProgress,
    JackProgress? jackProgress,
    BeamProgress? beamProgress,
    PuckProgress? puckProgress,
    CircuitStore? circuit,
    DictationStore? dictation,
  }) =>
      PlayerData(
        store: store ?? ProgressStore.inMemory(),
        wordProgress: wordProgress ?? WordProgress.inMemory(),
        tierDokuProgress: tierDokuProgress ?? TierDokuProgress.inMemory(),
        labProgress: labProgress ?? LabProgress.inMemory(),
        slideProgress: slideProgress ?? SlideProgress.inMemory(),
        magnetProgress: magnetProgress ?? MagnetProgress.inMemory(),
        letterProgress: letterProgress ?? LetterProgress.inMemory(),
        traceProgress: traceProgress ?? TraceProgress.inMemory(),
        huntProgress: huntProgress ?? HuntProgress.inMemory(),
        safeProgress: safeProgress ?? SafeProgress.inMemory(),
        blitzProgress: blitzProgress ?? BlitzProgress.inMemory(),
        putzbotProgress: putzbotProgress ?? PutzbotProgress.inMemory(),
        towerProgress: towerProgress ?? TowerProgress.inMemory(),
        syllableProgress: syllableProgress ?? SyllableProgress.inMemory(),
        pictureProgress: pictureProgress ?? LevelProgress.inMemory(),
        typeProgress: typeProgress ?? LevelProgress.inMemory(),
        jackProgress: jackProgress ?? JackProgress.inMemory(),
        beamProgress: beamProgress ?? BeamProgress.inMemory(),
        puckProgress: puckProgress ?? PuckProgress.inMemory(),
        circuit: circuit ?? CircuitStore.inMemory(),
        dictation: dictation ?? DictationStore.inMemory(),
      );

  /// Lädt die Spielstände des Profils. Für „Mein Name“ beim Nachspuren
  /// wird der Profilname eingetragen, solange dort noch keiner steht.
  static Future<PlayerData> load(Profile profile) async {
    final prefix = profile.prefix;
    final data = PlayerData(
      store: await ProgressStore.load(prefix: prefix),
      wordProgress: await WordProgress.load(prefix: prefix),
      tierDokuProgress: await TierDokuProgress.load(prefix: prefix),
      labProgress: await LabProgress.load(prefix: prefix),
      slideProgress: await SlideProgress.load(prefix: prefix),
      magnetProgress: await MagnetProgress.load(prefix: prefix),
      letterProgress: await LetterProgress.load(prefix: prefix),
      traceProgress: await TraceProgress.load(prefix: prefix),
      huntProgress: await HuntProgress.load(prefix: prefix),
      safeProgress: await SafeProgress.load(prefix: prefix),
      blitzProgress: await BlitzProgress.load(prefix: prefix),
      putzbotProgress: await PutzbotProgress.load(prefix: prefix),
      towerProgress: await TowerProgress.load(prefix: prefix),
      syllableProgress: await SyllableProgress.load(prefix: prefix),
      pictureProgress: await LevelProgress.load('wortbild_v1', prefix: prefix),
      typeProgress:
          await LevelProgress.load('schreibmaschine_v1', prefix: prefix),
      jackProgress: await JackProgress.load(prefix: prefix),
      beamProgress: await BeamProgress.load(prefix: prefix),
      puckProgress: await PuckProgress.load(prefix: prefix),
      circuit: await CircuitStore.load(prefix: prefix),
      dictation: await DictationStore.load(prefix: prefix),
    );
    data.traceProgress.name ??= profile.name;
    return data;
  }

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
  final PutzbotProgress putzbotProgress;
  final TowerProgress towerProgress;
  final SyllableProgress syllableProgress;
  final LevelProgress pictureProgress;
  final LevelProgress typeProgress;
  final JackProgress jackProgress;
  final BeamProgress beamProgress;
  final PuckProgress puckProgress;
  final CircuitStore circuit;
  final DictationStore dictation;

  Listenable get listenable => Listenable.merge([
        store,
        wordProgress,
        tierDokuProgress,
        labProgress,
        slideProgress,
        magnetProgress,
        letterProgress,
        traceProgress,
        huntProgress,
        safeProgress,
        blitzProgress,
        putzbotProgress,
        towerProgress,
        syllableProgress,
        pictureProgress,
        typeProgress,
        jackProgress,
        beamProgress,
        puckProgress,
        circuit,
        dictation,
      ]);
}
