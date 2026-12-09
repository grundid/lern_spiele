import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fortschritt bei Blitzrechnen: Sterne pro Level. Alle Level sind von
/// Anfang an offen.
class BlitzProgress extends ChangeNotifier {
  BlitzProgress._(this._prefs);

  /// Für Tests: ohne Speicherung.
  BlitzProgress.inMemory() : _prefs = null;

  static const _storageKey = 'blitzrechnen_v1';

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};

  static Future<BlitzProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final progress = BlitzProgress._(prefs);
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
