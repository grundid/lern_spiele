import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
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

/// Spielt Sound-Effekte und das Triebwerksbrummen ab und merkt sich, ob der
/// Ton stummgeschaltet ist.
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
  }

  bool get muted => _muted;

  set muted(bool value) {
    if (value == _muted) return;
    _muted = value;
    _prefs?.setBool(_mutedKey, value);
    _syncEngine();
    notifyListeners();
  }

  void toggleMuted() => muted = !muted;

  void play(Sfx sfx) {
    if (!enabled || _muted) return;
    _pools[sfx]?.start(volume: sfx.volume);
  }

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
