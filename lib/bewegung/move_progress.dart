import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Schwierigkeitsstufe eines Bewegungsspiels.
abstract interface class MoveTier implements Enum {
  String get label;

  /// Was in dieser Stufe verlangt wird, in einem Satz.
  String get rule;
}

/// Sterne einer Runde: [good] von [total] haben geklappt.
int moveStars(int good, int total) {
  if (good >= total * 0.9) return 3;
  return good >= total * 0.6 ? 2 : 1;
}

/// Stufe und Sterne in einem Bewegungsspiel, für jedes Profil eigene.
abstract class MoveProgress<T extends MoveTier> extends ChangeNotifier {
  MoveProgress(this._prefs, this._storageKey, this.tiers) {
    _read();
  }

  /// So viele Runden mit drei Sternen hintereinander, dann schlägt das Spiel
  /// die nächste Stufe vor.
  static const _roundsToRise = 3;

  final SharedPreferences? _prefs;
  final String _storageKey;

  /// Alle Stufen, die leichteste zuerst.
  final List<T> tiers;
  final Map<String, int> _stars = {};
  late T _tier = tiers.first;
  int _streak = 0;

  /// So viele Übungen haben die Runden einer Stufe.
  List<int> roundsFor(T tier) => const [5, 10, 20];

  int get maxStars => tiers.fold(0, (sum, t) => sum + roundsFor(t).length * 3);

  T get tier => _tier;

  set tier(T value) {
    if (value == _tier) return;
    _tier = value;
    _streak = 0;
    _save();
  }

  int starsFor(T tier, int round) => _stars['${tier.name}_$round'] ?? 0;
  int get totalStars => [
        for (final t in tiers)
          for (final r in roundsFor(t)) starsFor(t, r),
      ].fold(0, (a, b) => a + b);

  /// Die Runde der Stufe [tier], die [round] am nächsten kommt.
  int nearestRound(T tier, int round) => roundsFor(tier)
      .reduce((a, b) => (b - round).abs() < (a - round).abs() ? b : a);

  /// Womit es nach [round] weitergeht: mit der längeren Runde, danach mit
  /// der nächsten Stufe. Null, wenn alles geschafft ist.
  (T, int)? after(int round) {
    final longer = roundsFor(_tier).where((r) => r > round);
    if (longer.isNotEmpty) return (_tier, longer.first);
    if (_tier == tiers.last) return null;
    final next = tiers[tiers.indexOf(_tier) + 1];
    return (next, roundsFor(next).first);
  }

  /// Die nächste Stufe, wenn das Kind so weit ist, sonst null.
  T? get nextTier => _streak >= _roundsToRise && _tier != tiers.last
      ? tiers[tiers.indexOf(_tier) + 1]
      : null;

  void riseTo(MoveTier next) => tier = next as T;

  /// Das Kind bleibt lieber noch auf seiner Stufe.
  void stay() {
    _streak = 0;
    _save();
  }

  /// Trägt eine Runde in der aktuellen Stufe ein und liefert ihre Sterne.
  int finishRound(int round, int good) {
    final stars = moveStars(good, round);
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
      _tier = tiers.asNameMap()[json['tier']] ?? _tier;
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
