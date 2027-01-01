import 'dart:async';
import 'dart:math';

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
  star2('star2.wav', 0.8),
  star3('star3.wav', 0.8),
  jingle('jingle.wav', 0.75),
  boost('boost.wav', 0.8),
  pour('pour.wav', 0.7),
  tick('tick.wav', 0.6),
  unlock('unlock.wav', 0.9),
  levelDone('level_done.wav', 0.9),
  suck('suck.wav', 0.8),
  suckEmpty('suck_empty.wav', 0.7),
  puckWall('puck_wall.wav', 0.8),
  puckBack('puck_back.wav', 0.9),
  hop('hop.wav', 0.5),
  puckStart('puck_start.wav', 0.8),
  puckLow('puck_low.wav', 0.8),
  puckMid('puck_mid.wav', 0.9),
  puckHigh('puck_high.wav', 1),
  cheer('cheer.wav', 0.7),
  boo('boo.wav', 0.7),
  typeKey('type_key.wav', 0.7),
  typeBell('type_bell.wav', 0.8);

  const Sfx(this.file, this.volume);
  final String file;
  final double volume;
}

/// Spielt Sound-Effekte und Hintergrundmusik ab, liest Aufgaben vor und
/// merkt sich, ob Ton und Musik eingeschaltet sind.
///
/// Die Sounds richten sich nach dem Stummschalter des Geräts und laufen
/// neben anderer Musik (z. B. aus einer anderen App) mit.
class SoundService extends ChangeNotifier {
  SoundService._(this._prefs, this._muted, this._musicOn,
      {required this.enabled});

  /// Ohne Audio (für Tests): merkt sich nur die Schalter.
  SoundService.disabled() : this._(null, false, true, enabled: false);

  static const _mutedKey = 'sound_muted';
  static const _musicKey = 'music_on';

  /// Lautstärke der Musik – leise, damit Sounds und Stimme vorne bleiben.
  static const _musicVolume = 0.35;

  /// Während die Stimme spricht, wird die Musik so weit abgesenkt.
  static const _duckFactor = 0.3;

  final SharedPreferences? _prefs;
  final bool enabled;
  bool _muted;
  bool _musicOn;

  final Map<Sfx, AudioPool> _pools = {};
  FlutterTts? _tts;

  static const _normalRate = 0.45;
  double _rate = _normalRate;

  AudioPlayer? _music;
  bool _musicWanted = false;
  bool _musicPlaying = false;
  bool _speaking = false;

  /// Wartet auf das Ende des laufenden [sayAndWait].
  Completer<void>? _sayDone;

  /// Gesprochen wurde noch nicht begonnen (ein Abbruch-Signal vom
  /// vorigen Text darf das Warten nicht beenden).
  bool _awaitingStart = false;
  double _musicLevel = 0;
  Timer? _fadeTimer;

  static Future<SoundService> load() async {
    final prefs = await SharedPreferences.getInstance();
    final service = SoundService._(
      prefs,
      prefs.getBool(_mutedKey) ?? false,
      prefs.getBool(_musicKey) ?? true,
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
    } catch (e) {
      debugPrint('Sounds konnten nicht geladen werden: $e');
    }
    try {
      final music = AudioPlayer(playerId: 'music');
      await music.setReleaseMode(ReleaseMode.loop);
      await music.setSource(AssetSource('music/space_loop.m4a'));
      await music.setVolume(0);
      _music = music;
      _syncMusic();
    } catch (e) {
      debugPrint('Musik konnte nicht geladen werden: $e');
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
      await tts.setSpeechRate(_normalRate);
      await tts.awaitSpeakCompletion(false);
      // Musik absenken, solange die Stimme spricht.
      void speaking(bool value) {
        if (value) {
          _awaitingStart = false;
        } else if (!_awaitingStart) {
          final done = _sayDone;
          _sayDone = null;
          if (done != null && !done.isCompleted) done.complete();
        }
        if (_speaking == value) return;
        _speaking = value;
        _syncMusic(fade: Duration(milliseconds: value ? 250 : 700));
      }

      tts.setStartHandler(() => speaking(true));
      tts.setCompletionHandler(() => speaking(false));
      tts.setCancelHandler(() => speaking(false));
      tts.setErrorHandler((_) => speaking(false));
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
    _syncMusic();
    notifyListeners();
  }

  void toggleMuted() => muted = !muted;

  bool get musicOn => _musicOn;

  set musicOn(bool value) {
    if (value == _musicOn) return;
    _musicOn = value;
    _prefs?.setBool(_musicKey, value);
    _syncMusic();
    notifyListeners();
  }

  void toggleMusic() => musicOn = !musicOn;

  /// Musik an/aus (z. B. nur während des Fluges); wird weich ein- und
  /// ausgeblendet. Darf jedes Bild aufgerufen werden.
  void music({required bool on}) {
    if (on == _musicWanted) return;
    _musicWanted = on;
    _syncMusic();
  }

  double get _musicTarget {
    if (!enabled || _muted || !_musicOn || !_musicWanted) return 0;
    return _speaking ? _musicVolume * _duckFactor : _musicVolume;
  }

  void _syncMusic({Duration fade = const Duration(milliseconds: 900)}) {
    final player = _music;
    if (player == null) return;
    final target = _musicTarget;
    if (target > 0 && !_musicPlaying) {
      _musicPlaying = true;
      player.setVolume(_musicLevel);
      player.resume();
    }
    _fadeTimer?.cancel();
    const tick = Duration(milliseconds: 40);
    final start = _musicLevel;
    final steps = max(1, fade.inMilliseconds ~/ tick.inMilliseconds);
    var step = 0;
    _fadeTimer = Timer.periodic(tick, (timer) {
      step++;
      _musicLevel = start + (target - start) * step / steps;
      player.setVolume(_musicLevel);
      if (step >= steps) {
        timer.cancel();
        if (target == 0 && _musicPlaying) {
          _musicPlaying = false;
          player.pause();
        }
      }
    });
  }

  /// Für Tests: erfährt von jedem Effekt, auch ohne Audio.
  @visibleForTesting
  void Function(Sfx sfx)? onPlay;

  void play(Sfx sfx) {
    onPlay?.call(sfx);
    if (!enabled || _muted) return;
    _pools[sfx]?.start(volume: sfx.volume);
  }

  /// Liest [text] vor. Mit [interrupt] wird laufendes Vorlesen abgebrochen,
  /// sonst kommt der Text danach an die Reihe.
  /// [slow]: deutlich langsamer, z. B. zum Mitschreiben.
  void say(String text, {bool interrupt = false, bool slow = false}) {
    final tts = _tts;
    if (!enabled || _muted || tts == null) return;
    if (interrupt) tts.stop();
    _setRate(tts, slow ? 0.25 : _normalRate);
    tts.speak(text);
  }

  /// Bricht das Vorlesen ab (z. B. beim Verlassen des Spiels).
  void _setRate(FlutterTts tts, double rate) {
    if (rate == _rate) return;
    _rate = rate;
    tts.setSpeechRate(rate);
  }

  void stopSpeaking() => _tts?.stop();

  /// Liest [text] vor und wartet, bis die Stimme fertig ist.
  ///
  /// Gibt false sofort zurück, wenn nicht vorgelesen wird (Ton aus oder
  /// keine Stimme) – dann sollte der Aufrufer selbst Lesezeit lassen.
  Future<bool> sayAndWait(String text) async {
    final tts = _tts;
    if (!enabled || _muted || tts == null) return false;
    final previous = _sayDone;
    if (previous != null && !previous.isCompleted) previous.complete();
    final done = Completer<void>();
    _sayDone = done;
    _awaitingStart = true;
    await tts.stop();
    _setRate(tts, _normalRate);
    await tts.speak(text);
    // Falls kein Ende gemeldet wird: nach großzügig geschätzter Zeit
    // weitermachen.
    await done.future.timeout(
      readingTime(text) * 2 + const Duration(seconds: 3),
      onTimeout: () {},
    );
    return true;
  }

  /// Ungefähr so lange dauert es, [text] (vor) zu lesen.
  static Duration readingTime(String text) =>
      Duration(milliseconds: 1200 + text.length * 75);
}
