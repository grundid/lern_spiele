import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kurze Sound-Effekte des Spiels (Dateien in assets/sounds/, erzeugt mit
/// tool/generate_sounds.py).
enum Sfx {
  correct('correct.wav', 0.9),
  wrong('wrong.wav', 0.8),
  aim('aim.wav', 0.5),
  star('star.wav', 0.8),
  boost('boost.wav', 0.8),
  levelDone('level_done.wav', 0.9);

  const Sfx(this.file, this.volume);
  final String file;
  final double volume;
}

/// Spielt Sound-Effekte und das Triebwerksbrummen ab, liest Aufgaben vor
/// und merkt sich, ob der Ton stummgeschaltet ist.
///
/// Die Sounds richten sich nach dem Stummschalter des Geräts und laufen
/// neben anderer Musik (z. B. aus einer anderen App) mit.
class SoundService extends ChangeNotifier {
  SoundService._(this._prefs, this._muted, {required this.enabled});

  /// Ohne Audio (für Tests): merkt sich nur den Stumm-Zustand.
  SoundService.disabled() : this._(null, false, enabled: false);

  static const _mutedKey = 'sound_muted';
  static const _engineBase = 0.18;
  static const _engineBoost = 0.14;

  final SharedPreferences? _prefs;
  final bool enabled;
  bool _muted;

  final Map<Sfx, AudioPool> _pools = {};
  AudioPlayer? _engine;
  FlutterTts? _tts;
  bool _engineWanted = false;
  bool _engineRunning = false;
  double _engineVolume = _engineBase;

  static Future<SoundService> load() async {
    final prefs = await SharedPreferences.getInstance();
    final service = SoundService._(
      prefs,
      prefs.getBool(_mutedKey) ?? false,
      enabled: true,
    );
    unawaited(service._init());
    return service;
  }

  Future<void> _init() async {
    try {
      // „Ambient“: respektiert den Stummschalter, mischt sich mit anderer
      // Wiedergabe statt sie zu unterbrechen.
      await AudioPlayer.global
          .setAudioContext(AudioContextConfig(respectSilence: true).build());
      for (final sfx in Sfx.values) {
        _pools[sfx] = await AudioPool.createFromAsset(
          path: 'sounds/${sfx.file}',
          maxPlayers: 3,
        );
      }
      final engine = AudioPlayer();
      await engine.setReleaseMode(ReleaseMode.loop);
      await engine.setSource(AssetSource('sounds/engine.wav'));
      _engine = engine;
      _syncEngine();
    } catch (e) {
      debugPrint('Sounds konnten nicht geladen werden: $e');
    }
    await _initSpeech();
  }

  Future<void> _initSpeech() async {
    try {
      final tts = FlutterTts();
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await tts.setSharedInstance(true);
        await tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.ambient,
          [IosTextToSpeechAudioCategoryOptions.mixWithOthers],
        );
      }
      await tts.setLanguage('de-DE');
      await tts.setSpeechRate(0.45);
      await tts.awaitSpeakCompletion(false);
      final voice = await _bestGermanVoice(tts);
      if (voice != null) await tts.setVoice(voice);
      _tts = tts;
    } catch (e) {
      debugPrint('Sprachausgabe nicht verfügbar: $e');
    }
  }

  /// Die beste installierte deutsche Stimme (Premium > Erweitert > Standard).
  static Future<Map<String, String>?> _bestGermanVoice(FlutterTts tts) async {
    const rank = {'premium': 2.0, 'enhanced': 1.0};
    final voices = (await tts.getVoices as List?) ?? const [];
    Map<String, String>? best;
    var bestScore = -1.0;
    for (final v in voices) {
      if (v is! Map) continue;
      final locale = '${v['locale']}';
      if (!locale.toLowerCase().startsWith('de')) continue;
      // Qualität zählt zuerst, bei Gleichstand lieber Deutschland als
      // Österreich/Schweiz.
      final score = (rank[v['quality']] ?? 0) + (locale == 'de-DE' ? 0.5 : 0);
      if (score > bestScore) {
        bestScore = score;
        best = {'name': '${v['name']}', 'locale': locale};
      }
    }
    return best;
  }

  bool get muted => _muted;

  set muted(bool value) {
    if (value == _muted) return;
    _muted = value;
    if (value) _tts?.stop();
    _prefs?.setBool(_mutedKey, value);
    _syncEngine();
    notifyListeners();
  }

  void toggleMuted() => muted = !muted;

  void play(Sfx sfx) {
    if (!enabled || _muted) return;
    _pools[sfx]?.start(volume: sfx.volume);
  }

  /// Liest [text] vor. Mit [interrupt] wird laufendes Vorlesen abgebrochen,
  /// sonst kommt der Text danach an die Reihe.
  void say(String text, {bool interrupt = false}) {
    final tts = _tts;
    if (!enabled || _muted || tts == null) return;
    if (interrupt) tts.stop();
    tts.speak(text);
  }

  /// Bricht das Vorlesen ab (z. B. beim Verlassen des Spiels).
  void stopSpeaking() => _tts?.stop();

  /// Triebwerk an/aus; [intensity] (0–1) macht es beim Lenken lauter.
  void engine({required bool on, double intensity = 0}) {
    _engineWanted = on;
    final volume = _engineBase + _engineBoost * intensity.clamp(0.0, 1.0);
    if ((volume - _engineVolume).abs() > 0.02) {
      _engineVolume = volume;
      if (_engineRunning) _engine?.setVolume(volume);
    }
    _syncEngine();
  }

  void _syncEngine() {
    final engine = _engine;
    if (!enabled || engine == null) return;
    final shouldRun = _engineWanted && !_muted;
    if (shouldRun == _engineRunning) return;
    _engineRunning = shouldRun;
    if (shouldRun) {
      engine.setVolume(_engineVolume);
      engine.resume();
    } else {
      engine.pause();
    }
  }
}
