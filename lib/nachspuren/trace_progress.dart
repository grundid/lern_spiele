import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ein angefangenes oder fertiges Ausmalbild.
class SavedColoring {
  const SavedColoring(this.signs, this.done, {this.finished = false});

  /// Zeichen je Farbe, z. B. „rot“ → „M“.
  final Map<String, String> signs;

  /// Nummern der Buchstaben, deren Feld schon ausgemalt ist; leer, wenn
  /// das Bild nicht angefangen oder ganz fertig ist.
  final Set<int> done;

  /// Wurde das Bild schon einmal fertig ausgemalt?
  final bool finished;
}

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
  final Map<String, SavedColoring> _colorings = {};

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

  /// Stand des Ausmalbildes zu einem Großbuchstaben (oder `null`).
  SavedColoring? coloringFor(String letter) => _colorings[letter];

  void saveColoring(String letter, SavedColoring coloring) {
    _colorings[letter] = coloring;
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
      (json['coloring'] as Map<String, dynamic>? ?? const {}).forEach((k, v) {
        final c = v as Map<String, dynamic>;
        _colorings[k] = SavedColoring(
          (c['signs'] as Map<String, dynamic>).cast<String, String>(),
          (c['done'] as List<dynamic>).cast<int>().toSet(),
          finished: c['finished'] as bool? ?? false,
        );
      });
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
        if (_colorings.isNotEmpty)
          'coloring': {
            for (final MapEntry(:key, value: c) in _colorings.entries)
              key: {
                'signs': c.signs,
                'done': c.done.toList(),
                if (c.finished) 'finished': true,
              },
          },
      }),
    );
    notifyListeners();
  }
}
