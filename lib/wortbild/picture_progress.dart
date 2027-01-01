import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fortschritt im Wort-Bild-Memory: Sterne pro Level. Ein Level ist offen,
/// wenn das davor geschafft ist.
class PictureProgress extends ChangeNotifier {
  PictureProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  PictureProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'wortbild_v1';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};

  static Future<PictureProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = PictureProgress._(prefs, '$prefix$_baseKey');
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
