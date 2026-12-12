import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fortschritt in der Buchstabensuche: Sterne pro Level. Alle Level sind von
/// Anfang an offen – jeder Buchstabe ist ein eigenes Lernziel.
class LetterProgress extends ChangeNotifier {
  LetterProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  LetterProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'buchstabensuche_v1';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};

  static Future<LetterProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = LetterProgress._(prefs, '$prefix$_baseKey');
    progress._read();
    return progress;
  }

  int starsFor(int level) => _stars[level] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  void completeLevel(int level, int stars) {
    _stars[level] = max(stars, _stars[level] ?? 0);
    _save();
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

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({'stars': _stars.map((k, v) => MapEntry('$k', v))}),
    );
    notifyListeners();
  }
}
