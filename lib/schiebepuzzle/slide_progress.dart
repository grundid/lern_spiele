import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bestleistung beim Zahlen-Puzzle einer Größe.
typedef SlideRecord = ({int moves, int seconds});

/// Fortschritt im Schiebepuzzle: Rekorde im Zahlen-Modus, Sterne im
/// Bilder-Modus und ob Zahlen beim Antippen vorgelesen werden.
class SlideProgress extends ChangeNotifier {
  SlideProgress._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  SlideProgress.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'schiebepuzzle_v1';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;

  final SharedPreferences? _prefs;
  final Map<int, SlideRecord> _records = {};
  final Map<int, int> _stars = {};
  bool _readAloud = true;

  static Future<SlideProgress> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = SlideProgress._(prefs, '$prefix$_baseKey');
    progress._read();
    return progress;
  }

  SlideRecord? recordFor(int size) => _records[size];

  /// Speichert ein gelöstes Zahlen-Puzzle; liefert true bei neuem Rekord
  /// (weniger Züge).
  bool addNumberResult(int size, int moves, int seconds) {
    final old = _records[size];
    final better = old == null ||
        moves < old.moves ||
        (moves == old.moves && seconds < old.seconds);
    if (better) {
      _records[size] = (moves: moves, seconds: seconds);
      _save();
    }
    return better;
  }

  bool isPictureUnlocked(int level) =>
      level <= 1 || _stars.containsKey(level - 1);
  int pictureStars(int level) => _stars[level] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, b) => a + b);

  void completePicture(int level, int stars) {
    _stars[level] = max(stars, _stars[level] ?? 0);
    _save();
  }

  /// Zahlen beim Antippen vorlesen (Zahlen-Modus).
  bool get readAloud => _readAloud;
  set readAloud(bool value) {
    if (value == _readAloud) return;
    _readAloud = value;
    _save();
  }

  void _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      (json['records'] as Map<String, dynamic>? ?? const {}).forEach((k, v) {
        final r = v as Map<String, dynamic>;
        _records[int.parse(k)] =
            (moves: r['moves'] as int, seconds: r['seconds'] as int);
      });
      (json['stars'] as Map<String, dynamic>? ?? const {})
          .forEach((k, v) => _stars[int.parse(k)] = v as int);
      _readAloud = json['readAloud'] as bool? ?? true;
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({
        'records': _records.map(
            (k, v) => MapEntry('$k', {'moves': v.moves, 'seconds': v.seconds})),
        'stars': _stars.map((k, v) => MapEntry('$k', v)),
        'readAloud': _readAloud,
      }),
    );
    notifyListeners();
  }
}
