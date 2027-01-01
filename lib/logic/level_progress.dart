import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fortschritt eines Spiels: Sterne pro Level. Ein Level ist offen, wenn das
/// davor geschafft ist.
class LevelProgress extends ChangeNotifier {
  LevelProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  LevelProgress.inMemory()
      : _prefs = null,
        _storageKey = '';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};

  /// [game] ist der feste Name des Spiels im Speicher, z. B. „wortbild_v1“.
  static Future<LevelProgress> load(String game, {String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = LevelProgress._(prefs, '$prefix$game');
    progress._read();
    return progress;
  }

  /// [level] zählt ab 1.
  bool isUnlocked(int level) => level <= 1 || _stars.containsKey(level - 1);

  int starsFor(int level) => _stars[level] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  void completeLevel(int level, int stars) {
    _stars[level] = max(stars, _stars[level] ?? 0);
    _prefs?.setString(
      _storageKey,
      jsonEncode({'stars': _stars.map((k, v) => MapEntry('$k', v))}),
    );
    notifyListeners();
  }

  void _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      (json['stars'] as Map<String, dynamic>? ?? const {})
          .forEach((k, v) => _stars[int.parse(k)] = v as int);
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }
}
