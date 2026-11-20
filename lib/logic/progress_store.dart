import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'levels.dart';
import 'math_task.dart';

/// Speichert den Spielfortschritt lokal auf dem Gerät:
/// - Sterne pro geschafftem Level (schaltet das nächste Level frei)
/// - falsch beantwortete Aufgaben, die noch trainiert werden müssen
class ProgressStore extends ChangeNotifier {
  ProgressStore._(this._prefs);

  /// Für Tests: ohne Speicherung.
  ProgressStore.inMemory() : _prefs = null;

  static const _storageKey = 'progress_v1';

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};

  /// Paar-Schlüssel → wie oft die Aufgabe noch richtig gelöst werden muss.
  final Map<String, int> _mistakes = {};

  static Future<ProgressStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final store = ProgressStore._(prefs);
    store._read();
    return store;
  }

  bool isUnlocked(int level) => level <= 1 || _stars.containsKey(level - 1);
  bool isCompleted(int level) => _stars.containsKey(level);
  int starsFor(int level) => _stars[level] ?? 0;

  Map<String, int> get mistakes => Map.unmodifiable(_mistakes);
  List<String> get mistakeKeys => _mistakes.keys.toList();
  int get mistakeCount => _mistakes.length;

  /// Merkt sich falsche Antworten. Eine gemerkte Aufgabe gilt erst als
  /// gelernt, wenn sie [requiredCorrectPerTask]-mal richtig gelöst wurde.
  void recordAnswer(MathTask task, {required bool correct}) {
    final key = task.pairKey;
    if (!correct) {
      _mistakes[key] = requiredCorrectPerTask;
    } else if (_mistakes.containsKey(key)) {
      final left = _mistakes[key]! - 1;
      if (left <= 0) {
        _mistakes.remove(key);
      } else {
        _mistakes[key] = left;
      }
    } else {
      return;
    }
    _save();
  }

  void completeLevel(int level, int stars) {
    _stars[level] = max(stars, _stars[level] ?? 0);
    _save();
  }

  void reset() {
    _stars.clear();
    _mistakes.clear();
    _save();
  }

  void _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final stars = json['stars'] as Map<String, dynamic>? ?? const {};
      stars.forEach((k, v) => _stars[int.parse(k)] = v as int);
      final mistakes = json['mistakes'] as Map<String, dynamic>? ?? const {};
      mistakes.forEach((k, v) => _mistakes[k] = v as int);
    } catch (_) {
      // Beschädigte Daten ignorieren und neu beginnen.
    }
  }

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({
        'stars': _stars.map((k, v) => MapEntry('$k', v)),
        'mistakes': _mistakes,
      }),
    );
    notifyListeners();
  }
}
