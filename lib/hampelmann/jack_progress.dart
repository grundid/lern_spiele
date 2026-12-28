import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'jack_counter.dart';

/// So viele Hampelmänner hat eine Runde.
const jackRounds = [5, 10, 20];

/// Sterne einer Runde: [clean] von [total] waren sauber.
int jackStars(int clean, int total) {
  if (clean >= total * 0.9) return 3;
  return clean >= total * 0.6 ? 2 : 1;
}

/// Stufe und Sterne beim Hampelmann, für jedes Profil eigene.
class JackProgress extends ChangeNotifier {
  JackProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  JackProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'hampelmann_v1';

  /// So viele Runden mit drei Sternen hintereinander, dann schlägt das Spiel
  /// die nächste Stufe vor.
  static const _roundsToRise = 3;

  final String _storageKey;
  final SharedPreferences? _prefs;
  final Map<String, int> _stars = {};
  JackTier _tier = JackTier.beginner;
  int _streak = 0;

  static Future<JackProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = JackProgress._(prefs, '$prefix$_baseKey');
    progress._read();
    return progress;
  }

  static int get maxStars => JackTier.values.length * jackRounds.length * 3;

  JackTier get tier => _tier;

  set tier(JackTier value) {
    if (value == _tier) return;
    _tier = value;
    _streak = 0;
    _save();
  }

  int starsFor(JackTier tier, int round) => _stars['${tier.name}_$round'] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  /// Die nächste Stufe, wenn das Kind so weit ist, sonst null.
  JackTier? get nextTier =>
      _streak >= _roundsToRise && _tier.index < JackTier.values.length - 1
          ? JackTier.values[_tier.index + 1]
          : null;

  /// Das Kind bleibt lieber noch auf seiner Stufe.
  void stay() {
    _streak = 0;
    _save();
  }

  /// Trägt eine Runde in der aktuellen Stufe ein und liefert ihre Sterne.
  int finishRound(int round, int clean) {
    final stars = jackStars(clean, round);
    final key = '${_tier.name}_$round';
    _stars[key] = max(stars, _stars[key] ?? 0);
    _streak = stars == 3 ? _streak + 1 : 0;
    _save();
    return stars;
  }

  void _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _tier = JackTier.values.asNameMap()[json['tier']] ?? _tier;
      _streak = json['streak'] as int? ?? 0;
      _stars
          .addAll((json['stars'] as Map<String, dynamic>).cast<String, int>());
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({'tier': _tier.name, 'streak': _streak, 'stars': _stars}),
    );
    notifyListeners();
  }
}
