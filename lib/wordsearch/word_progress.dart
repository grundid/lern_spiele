import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sterne pro Level der Wortsuche (ein geschafftes Level schaltet das
/// nächste frei) und die eingeschalteten Hilfen, beides je Spielerprofil.
class WordProgress extends ChangeNotifier {
  WordProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  WordProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'wordsearch_v1';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};

  static Future<WordProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = WordProgress._(prefs, '$prefix$_baseKey');
    progress._read();
    return progress;
  }

  bool isUnlocked(int level) => level <= 1 || _stars.containsKey(level - 1);
  int starsFor(int level) => _stars[level] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  void completeLevel(int level, int stars) {
    _stars[level] = max(stars, _stars[level] ?? 0);
    _prefs?.setString(
      _storageKey,
      jsonEncode(_stars.map((k, v) => MapEntry('$k', v))),
    );
    notifyListeners();
  }

  /// Hilfe: Jedes Wort der Liste hat von Anfang an seine eigene Farbe.
  bool get colorWords => _colorWords;
  bool _colorWords = false;
  set colorWords(bool value) {
    _colorWords = value;
    _prefs?.setBool('${_storageKey}_farben', value);
    notifyListeners();
  }

  /// Hilfe: Die Anfangsbuchstaben sind im Feld schon markiert.
  bool get markStarts => _markStarts;
  bool _markStarts = false;
  set markStarts(bool value) {
    _markStarts = value;
    _prefs?.setBool('${_storageKey}_anfang', value);
    notifyListeners();
  }

  void _read() {
    _colorWords = _prefs?.getBool('${_storageKey}_farben') ?? false;
    _markStarts = _prefs?.getBool('${_storageKey}_anfang') ?? false;
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      (jsonDecode(raw) as Map<String, dynamic>)
          .forEach((k, v) => _stars[int.parse(k)] = v as int);
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }
}
