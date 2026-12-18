import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'putzbot_levels.dart';

/// Fortschritt bei Putzbot: Sterne pro Level (Schlüssel „Welt-Level“).
class PutzbotProgress extends ChangeNotifier {
  PutzbotProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  PutzbotProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'putzbot_v1';

  final String _storageKey;
  final SharedPreferences? _prefs;
  final Map<String, int> _stars = {};

  static Future<PutzbotProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = PutzbotProgress._(prefs, '$prefix$_baseKey');
    progress._read();
    return progress;
  }

  int starsFor(PutzLevel level) => _stars[level.id] ?? 0;
  bool isDone(PutzLevel level) => _stars.containsKey(level.id);
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  /// Ein Level ist offen, wenn das Level davor geschafft ist – auch über
  /// Weltgrenzen hinweg. Das allererste ist immer offen.
  bool isUnlocked(PutzLevel level) {
    final all = putzbotLevels;
    final i = all.indexWhere((l) => l.id == level.id);
    return i <= 0 || isDone(all[i - 1]);
  }

  /// Eine Welt ist offen, wenn sie Level hat und ihr erstes offen ist.
  bool isWorldUnlocked(PutzWorld world) =>
      world.available && isUnlocked(world.levels.first);

  int worldStars(PutzWorld world) =>
      world.levels.fold(0, (sum, l) => sum + starsFor(l));

  void complete(PutzLevel level, int stars) {
    _stars[level.id] = max(stars, _stars[level.id] ?? 0);
    _save();
  }

  void _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      (json['stars'] as Map<String, dynamic>? ?? const {})
          .forEach((k, v) => _stars[k] = v as int);
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }

  void _save() {
    _prefs?.setString(_storageKey, jsonEncode({'stars': _stars}));
    notifyListeners();
  }
}
