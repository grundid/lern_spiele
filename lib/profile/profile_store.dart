import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kleinste Anzahl Punkte in einem Muster.
const minPatternLength = 4;

/// Die Tiere, aus denen man sein Profilbild wählt.
const profileAvatars = [
  '🐱', '🐶', '🐰', '🦊', '🐼', '🐸', '🐧', '🦉', //
  '🦁', '🐯', '🐻', '🐨', '🐵', '🦄', '🐲', '🐢',
];

/// Ein Spielerprofil. Die Spielstände liegen unter [prefix].
class Profile {
  const Profile({
    required this.id,
    required this.name,
    required this.avatar,
    required this.pattern,
  });

  final int id;
  final String name;
  final String avatar;

  /// Die Punkte des Musters (0–8, zeilenweise) in der gezeichneten Reihenfolge.
  final List<int> pattern;

  String get prefix => 'p${id}_';

  Profile copyWith({List<int>? pattern, String? avatar}) => Profile(
        id: id,
        name: name,
        avatar: avatar ?? this.avatar,
        pattern: pattern ?? this.pattern,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'avatar': avatar,
        'pattern': pattern,
      };

  static Profile fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as int,
        name: json['name'] as String,
        avatar: json['avatar'] as String,
        pattern: (json['pattern'] as List).cast<int>(),
      );
}

bool samePattern(List<int> a, List<int> b) => listEquals(a, b);

/// Speichert die Spielerprofile und das Eltern-Muster.
class ProfileStore extends ChangeNotifier {
  ProfileStore._(this._prefs);

  /// Für Tests: ohne Speicherung.
  ProfileStore.inMemory() : _prefs = null;

  static const _storageKey = 'profiles_v1';

  /// Diese Einstellungen gelten für alle Profile und bleiben erhalten.
  static const _keepKeys = {'sound_muted', 'music_on'};

  final SharedPreferences? _prefs;
  List<int>? _parentPattern;
  final List<Profile> _profiles = [];
  int _nextId = 1;

  static Future<ProfileStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final store = ProfileStore._(prefs);
    if (prefs.getString(_storageKey) == null) {
      // Erster Start mit Profilen: alte Spielstände ohne Profil löschen.
      for (final key in prefs.getKeys().toList()) {
        if (!_keepKeys.contains(key)) await prefs.remove(key);
      }
    }
    store._read();
    return store;
  }

  bool get hasParentPattern => _parentPattern != null;
  List<Profile> get profiles => List.unmodifiable(_profiles);

  bool checkParent(List<int> pattern) =>
      _parentPattern != null && samePattern(_parentPattern!, pattern);

  void setParentPattern(List<int> pattern) {
    _parentPattern = List.of(pattern);
    _save();
  }

  Profile addProfile({
    required String name,
    required String avatar,
    required List<int> pattern,
  }) {
    final profile = Profile(
      id: _nextId++,
      name: name.trim(),
      avatar: avatar,
      pattern: List.of(pattern),
    );
    _profiles.add(profile);
    _save();
    return profile;
  }

  void setPattern(int id, List<int> pattern) {
    final i = _profiles.indexWhere((p) => p.id == id);
    if (i < 0) return;
    _profiles[i] = _profiles[i].copyWith(pattern: List.of(pattern));
    _save();
  }

  void setAvatar(int id, String avatar) {
    final i = _profiles.indexWhere((p) => p.id == id);
    if (i < 0 || _profiles[i].avatar == avatar) return;
    _profiles[i] = _profiles[i].copyWith(avatar: avatar);
    _save();
  }

  /// Das aktuelle Profil mit dieser [id] (null, wenn es gelöscht wurde).
  Profile? byId(int id) {
    for (final p in _profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Löscht das Profil mitsamt seinen Spielständen.
  Future<void> removeProfile(int id) async {
    final i = _profiles.indexWhere((p) => p.id == id);
    if (i < 0) return;
    final prefix = _profiles[i].prefix;
    _profiles.removeAt(i);
    _save();
    final prefs = _prefs;
    if (prefs == null) return;
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith(prefix)) await prefs.remove(key);
    }
  }

  void _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _parentPattern = (json['parent'] as List?)?.cast<int>();
      _nextId = json['nextId'] as int? ?? 1;
      for (final p in json['profiles'] as List? ?? const []) {
        _profiles.add(Profile.fromJson(p as Map<String, dynamic>));
      }
    } catch (_) {
      // Beschädigte Daten ignorieren.
    }
  }

  void _save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({
        if (_parentPattern != null) 'parent': _parentPattern,
        'nextId': _nextId,
        'profiles': [for (final p in _profiles) p.toJson()],
      }),
    );
    notifyListeners();
  }
}
