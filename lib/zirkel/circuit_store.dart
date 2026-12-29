import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'circuit_plan.dart';
import 'exercises.dart';

/// Ein gemachtes Training im Protokoll.
class CircuitEntry {
  const CircuitEntry({
    required this.start,
    required this.plan,
    required this.seconds,
    required this.sets,
    required this.complete,
  });

  final DateTime start;

  /// Name des Plans.
  final String plan;

  /// Dauer ohne Unterbrechungen.
  final int seconds;

  /// Die gemachten Übungen der Reihe nach. Die Menge kann von der Auswahl im
  /// Plan abweichen, wenn früher aufgehört wurde.
  final List<CircuitStep> sets;

  /// Bis zum Ende des Plans durchgehalten?
  final bool complete;

  /// Zusammengezählt, in der Reihenfolge des Trainings.
  Map<Exercise, int> get totals {
    final out = <Exercise, int>{};
    for (final s in sets) {
      out[s.exercise] = (out[s.exercise] ?? 0) + s.amount;
    }
    return out;
  }

  Map<String, dynamic> toJson() => {
        't': start.toIso8601String(),
        'n': plan,
        'd': seconds,
        's': [for (final s in sets) s.toJson()],
        'c': complete,
      };

  static CircuitEntry fromJson(Map<String, dynamic> j) => CircuitEntry(
        start: DateTime.parse(j['t'] as String),
        plan: j['n'] as String,
        seconds: j['d'] as int,
        complete: j['c'] as bool,
        sets: [
          for (final s in j['s'] as List)
            if (Exercise.byName((s as List)[0]) case final exercise?)
              CircuitStep(exercise, s[1] as int),
        ],
      );
}

/// Pläne und Trainingsprotokoll eines Spielers.
class CircuitStore extends ChangeNotifier {
  CircuitStore._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  CircuitStore.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'zirkel_v1';
  static const _maxEntries = 1000;

  /// Ab so vielen Trainings mit einer Übung gibt es den nächsten Stern.
  /// Mitmachen zählt, nicht möglichst viele Wiederholungen.
  static const starSteps = [1, 5, 15];

  final SharedPreferences? _prefs;
  final String _storageKey;
  final List<CircuitPlan> _plans = [];
  final List<CircuitEntry> _log = [];

  static Future<CircuitStore> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    return CircuitStore._(prefs, '$prefix$_baseKey').._read();
  }

  /// Eigene Pläne, der neueste zuerst.
  List<CircuitPlan> get plans => List.unmodifiable(_plans);

  /// Das neueste Training zuerst.
  List<CircuitEntry> get log => List.unmodifiable(_log.reversed);

  CircuitPlan? byId(String id) => _plans.where((p) => p.id == id).firstOrNull;

  /// Legt den Plan an oder ersetzt den mit derselben Kennung.
  void put(CircuitPlan plan) {
    final i = _plans.indexWhere((p) => p.id == plan.id);
    if (i < 0) {
      _plans.insert(0, plan);
    } else {
      _plans[i] = plan;
    }
    _save();
  }

  void remove(CircuitPlan plan) {
    _plans.removeWhere((p) => p.id == plan.id);
    _save();
  }

  void record(CircuitEntry entry) {
    _log.add(entry);
    if (_log.length > _maxEntries) {
      _log.removeRange(0, _log.length - _maxEntries);
    }
    _save();
  }

  /// In so vielen Trainings kam die Übung vor.
  int timesDone(Exercise e) =>
      _log.where((l) => l.sets.any((s) => s.exercise == e)).length;

  int starsFor(Exercise e) {
    final times = timesDone(e);
    return starSteps.where((n) => times >= n).length;
  }

  int get totalStars => Exercise.values.fold(0, (s, e) => s + starsFor(e));
  int get maxStars => Exercise.values.length * starSteps.length;

  /// Die größte Menge am Stück, 0 ohne Training.
  int best(Exercise e) => _log
      .expand((l) => l.sets)
      .where((s) => s.exercise == e)
      .fold(0, (b, s) => max(b, s.amount));

  void _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _plans.addAll([
        for (final p in json['plans'] as List) CircuitPlan.fromJson(p),
      ].nonNulls);
      _log.addAll([
        for (final l in json['log'] as List)
          CircuitEntry.fromJson(l as Map<String, dynamic>),
      ]);
    } catch (e) {
      debugPrint('Zirkeltraining nicht lesbar: $e');
    }
  }

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({
        'plans': [for (final p in _plans) p.toJson()],
        'log': [for (final l in _log) l.toJson()],
      }),
    );
    notifyListeners();
  }
}
