import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fortschritt im Farbenlabor: Sterne pro Level und ob Symbole auf den
/// Farben angezeigt werden (Hilfe bei Farbschwäche).
class LabProgress extends ChangeNotifier {
  LabProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  LabProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'farbenlabor_v1';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};
  bool _symbols = false;

  static Future<LabProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = LabProgress._(prefs, '$prefix$_baseKey');
    progress._read();
    return progress;
  }

  bool isUnlocked(int level) => level <= 1 || _stars.containsKey(level - 1);
  int starsFor(int level) => _stars[level] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  bool get symbols => _symbols;
  set symbols(bool value) {
    if (value == _symbols) return;
    _symbols = value;
    _save();
  }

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
      _symbols = json['symbols'] as bool? ?? false;
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({
        'stars': _stars.map((k, v) => MapEntry('$k', v)),
        'symbols': _symbols,
      }),
    );
    notifyListeners();
  }
}
