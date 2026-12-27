import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dictation_code.dart';

/// Ein Wort aus einer Liste und wie gut es schon sitzt.
class DictationWord {
  DictationWord(this.text, {this.right = 0, this.wrong = 0, bool? learned})
      : learned = learned ?? false;

  /// So oft muss jedes Wort mindestens richtig geschrieben werden.
  static const minRight = 3;

  /// Mehr wird es auch bei vielen Fehlern nicht.
  static const maxRight = 6;

  final String text;

  /// Richtige und falsche Versuche in diesem Durchgang.
  int right;
  int wrong;

  /// Einmal gelernt bleibt gelernt, auch wenn man die Liste neu übt.
  bool learned;

  /// So oft muss das Wort richtig sein: Jeder Fehler gibt eins dazu.
  int get needed => min(minRight + wrong, maxRight);
  bool get done => right >= needed;

  Map<String, dynamic> toJson() =>
      {'t': text, 'r': right, 'w': wrong, 'l': learned};

  static DictationWord fromJson(Map<String, dynamic> j) => DictationWord(
        j['t'] as String,
        right: j['r'] as int? ?? 0,
        wrong: j['w'] as int? ?? 0,
        learned: j['l'] as bool?,
      );
}

/// Eine selbst angelegte Wörterliste (ein Level).
class DictationList {
  DictationList({required this.id, required this.created, required this.words});

  /// Zufällige Kennung, auf allen Geräten dieselbe.
  final String id;
  final DateTime created;
  final List<DictationWord> words;

  int get doneCount => words.where((w) => w.done).length;
  bool get finished => doneCount == words.length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'created': created.toIso8601String(),
        'words': [for (final w in words) w.toJson()],
      };

  static String newId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return [
      for (var i = 0; i < 12; i++) chars[random.nextInt(chars.length)],
    ].join();
  }

  static DictationList fromJson(Map<String, dynamic> j) => DictationList(
        // Früher zählte jedes Gerät selbst (1, 2, 3 …). Solche Nummern
        // gäbe es doppelt, deshalb bekommen sie eine neue Kennung.
        id: j['id'] is String ? j['id'] as String : newId(),
        created: DateTime.parse(j['created'] as String),
        words: [
          for (final w in j['words'] as List)
            DictationWord.fromJson(w as Map<String, dynamic>),
        ],
      );
}

/// Zerlegt die Eingabe in Wörter: je Zeile, Komma oder Semikolon eines.
/// Doppelte zählen nur einmal, Groß- und Kleinschreibung bleibt erhalten.
List<String> parseWords(String input) {
  // Umlaute aus kopiertem Text können aus zwei Zeichen bestehen.
  const composed = {
    'a\u0308': 'ä', 'o\u0308': 'ö', 'u\u0308': 'ü', //
    'A\u0308': 'Ä', 'O\u0308': 'Ö', 'U\u0308': 'Ü',
  };
  var text = input;
  composed.forEach((from, to) => text = text.replaceAll(from, to));
  text = text.replaceAll('’', "'").replaceAll('–', '-');
  return {
    for (final part in text.split(RegExp(r'[\n\r,;]')))
      if (part.trim().isNotEmpty) part.trim().replaceAll(RegExp(r'\s+'), ' '),
  }.toList();
}

/// Alle Wörterlisten eines Spielers.
class DictationStore extends ChangeNotifier {
  DictationStore._(this._prefs, this._storageKey);

  /// Für Tests: ohne Speicherung.
  DictationStore.inMemory()
      : _prefs = null,
        _storageKey = _baseKey;

  static const _baseKey = 'diktat_v1';

  /// Speicherschlüssel, mit dem Präfix des Spielerprofils.
  final String _storageKey;
  final SharedPreferences? _prefs;
  final List<DictationList> _lists = [];

  static Future<DictationStore> load({String prefix = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    return DictationStore._(prefs, '$prefix$_baseKey').._read();
  }

  /// Die neuesten zuerst.
  List<DictationList> get lists =>
      [..._lists]..sort((a, b) => b.created.compareTo(a.created));

  DictationList? byId(String id) {
    for (final l in _lists) {
      if (l.id == id) return l;
    }
    return null;
  }

  /// Übernimmt eine gescannte Liste. Ist sie schon da, werden nur die
  /// Wörter aktualisiert; der Lernstand gebliebener Wörter bleibt.
  void receive(SharedList shared) {
    final known = byId(shared.id);
    if (known != null) {
      setWords(known, shared.words);
    } else {
      add(shared.words, now: shared.created, id: shared.id);
    }
  }

  /// Ein Stern pro gelerntem Wort.
  int get learnedWords =>
      _lists.fold(0, (s, l) => s + l.words.where((w) => w.learned).length);
  int get totalWords => _lists.fold(0, (s, l) => s + l.words.length);

  DictationList add(List<String> words, {DateTime? now, String? id}) {
    final list = DictationList(
      id: id ?? DictationList.newId(),
      created: now ?? DateTime.now(),
      words: [for (final w in words) DictationWord(w)],
    );
    _lists.add(list);
    save();
    return list;
  }

  /// Ändert die Wörter; bei gebliebenen Wörtern bleibt der Lernstand.
  void setWords(DictationList list, List<String> words) {
    final old = {for (final w in list.words) w.text: w};
    list.words
      ..clear()
      ..addAll([for (final w in words) old[w] ?? DictationWord(w)]);
    save();
  }

  void remove(DictationList list) {
    _lists.remove(list);
    save();
  }

  /// Von vorn üben; gelernte Wörter behalten ihren Stern.
  void restart(DictationList list) {
    for (final w in list.words) {
      w
        ..right = 0
        ..wrong = 0;
    }
    save();
  }

  void _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _lists.addAll([
        for (final l in json['lists'] as List)
          DictationList.fromJson(l as Map<String, dynamic>),
      ]);
      // Neue Kennungen alter Listen gleich festhalten.
      if ((json['lists'] as List).any((l) => (l as Map)['id'] is int)) save();
    } catch (e) {
      debugPrint('Wörterlisten nicht lesbar: $e');
    }
  }

  void save() {
    _prefs?.setString(
      _storageKey,
      jsonEncode({
        'lists': [for (final l in _lists) l.toJson()],
      }),
    );
    notifyListeners();
  }
}

/// Ein Diktat: wählt das nächste Wort und prüft die Eingabe.
class DictationSession {
  DictationSession(this.list, {Random? random}) : _random = random ?? Random() {
    next();
  }

  final DictationList list;
  final Random _random;

  /// Zuletzt diktierte Wörter, das neueste am Ende.
  final List<DictationWord> _recent = [];

  /// Das gerade diktierte Wort; null, wenn alle sitzen.
  DictationWord? current;

  void next() {
    final open = list.words.where((w) => !w.done).toList();
    if (open.isEmpty) {
      current = null;
      return;
    }
    // Nicht zweimal hintereinander dasselbe Wort, bei genug Auswahl auch
    // nicht das vorletzte.
    final skip = open.length > 3 ? 2 : min(1, open.length - 1);
    final blocked = _recent.reversed.take(skip).toSet();
    final choices = open.where((w) => !blocked.contains(w)).toList();
    // Falsch geschriebene Wörter kommen öfter dran.
    int weight(DictationWord w) => 1 + 3 * min(w.wrong, 3);
    var pick = _random.nextInt(choices.fold(0, (s, w) => s + weight(w)));
    for (final w in choices) {
      pick -= weight(w);
      if (pick < 0) {
        current = w;
        break;
      }
    }
    _recent.add(current!);
  }

  /// Prüft die Eingabe, Groß- und Kleinschreibung zählt.
  bool submit(String input) {
    final word = current!;
    final ok = input.trim() == word.text;
    if (ok) {
      word.right++;
      if (word.done) word.learned = true;
    } else {
      word.wrong++;
    }
    return ok;
  }
}

/// Welche Zeichen von [a] auch in [b] vorkommen, in derselben Reihenfolge.
/// Die übrigen sind falsch (oder fehlen, wenn man es umdreht).
List<bool> matchingLetters(String a, String b) {
  final len = [
    for (var i = 0; i <= a.length; i++) List.filled(b.length + 1, 0),
  ];
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      len[i][j] = a[i] == b[j]
          ? len[i + 1][j + 1] + 1
          : max(len[i + 1][j], len[i][j + 1]);
    }
  }
  final out = List.filled(a.length, false);
  var i = 0, j = 0;
  while (i < a.length && j < b.length) {
    if (a[i] == b[j]) {
      out[i++] = true;
      j++;
    } else if (len[i + 1][j] >= len[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return out;
}

const _months = [
  'Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', //
  'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember',
];

/// Datum einer Liste, z. B. „Heute, 27. Dezember 2026“.
String dictationDate(DateTime d, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(d.year, d.month, d.day))
      .inDays;
  final prefix = switch (days) { 0 => 'Heute, ', 1 => 'Gestern, ', _ => '' };
  return '$prefix${d.day}. ${_months[d.month - 1]} ${d.year}';
}
