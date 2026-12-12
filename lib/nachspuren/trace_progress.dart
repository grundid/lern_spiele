import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fortschritt beim Nachspuren: Sterne pro Level. Alle Level sind von
/// Anfang an offen – jeder Buchstabe ist ein eigenes Lernziel.
class TraceProgress extends ChangeNotifier {
  TraceProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  TraceProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'nachspuren_v1';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};
  int _penColor = 0;
  String? _name;

  static Future<TraceProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = TraceProgress._(prefs, '$prefix$_baseKey');
    progress._read();
    return progress;
  }

  int starsFor(int level) => _stars[level] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  /// Gewählte Stiftfarbe (Index in der Farbpalette).
  int get penColor => _penColor;
  set penColor(int index) {
    if (index == _penColor) return;
    _penColor = index;
    _save();
  }

  /// Name für das Spezial-Level „Mein Name“ (oder `null`).
  String? get name => _name;
  set name(String? value) {
    final v = (value?.trim().isEmpty ?? true) ? null : value!.trim();
    if (v == _name) return;
    _name = v;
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
      _penColor = json['pen'] as int? ?? 0;
      _name = json['name'] as String?;
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({
        'stars': _stars.map((k, v) => MapEntry('$k', v)),
        'pen': _penColor,
        if (_name != null) 'name': _name,
      }),
    );
    notifyListeners();
  }
}
