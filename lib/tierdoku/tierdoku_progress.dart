import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'animals.dart';

/// Fortschritt in TierDoku: Sterne pro Level, gewähltes Tier und ob die
/// Hilfe-Kreuze eingeschaltet sind.
class TierDokuProgress extends ChangeNotifier {
  TierDokuProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  TierDokuProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'tierdoku_v1';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;

  final SharedPreferences? _prefs;
  final Map<int, int> _stars = {};
  Animal _animal = Animal.katze;
  bool _autoCross = true;

  static Future<TierDokuProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = TierDokuProgress._(prefs, '$prefix$_baseKey');
    progress._read();
    return progress;
  }

  bool isUnlocked(int level) => level <= 1 || _stars.containsKey(level - 1);
  int starsFor(int level) => _stars[level] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  Animal get animal => _animal;
  set animal(Animal value) {
    if (value == _animal) return;
    _animal = value;
    _save();
  }

  /// Felder, auf denen wegen eines gesetzten Tiers keins mehr stehen kann,
  /// automatisch ankreuzen.
  bool get autoCross => _autoCross;
  set autoCross(bool value) {
    if (value == _autoCross) return;
    _autoCross = value;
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
      _animal = Animal.values.firstWhere(
        (a) => a.name == json['animal'],
        orElse: () => Animal.katze,
      );
      _autoCross = json['autoCross'] as bool? ?? true;
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({
        'stars': _stars.map((k, v) => MapEntry('$k', v)),
        'animal': _animal.name,
        'autoCross': _autoCross,
      }),
    );
    notifyListeners();
  }
}
