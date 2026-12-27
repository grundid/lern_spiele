import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'dictation_store.dart';

/// Eine Wörterliste, wie sie per QR-Code übertragen wird (ohne Lernstand).
class SharedList {
  const SharedList({
    required this.id,
    required this.created,
    required this.words,
  });

  SharedList.of(DictationList list)
      : id = list.id,
        created = list.created,
        words = [for (final w in list.words) w.text];

  final String id;
  final DateTime created;
  final List<String> words;
}

/// Kennzeichen und Version am Anfang jedes Codes.
const _prefix = 'LERNDIKTAT1';

/// So viele Zeichen pro QR-Code lassen sich noch gut scannen.
const _partLength = 600;

/// Mehr nimmt der Scanner nicht an.
const _maxParts = 40;
const _maxWords = 1000;
const _maxWordLength = 200;

/// Prüfsumme (FNV-1a) über den ganzen Inhalt.
String _checksum(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

/// Packt die Liste in einen oder mehrere Code-Texte.
///
/// Der Inhalt ist komprimiertes JSON in Base64, also nur einfache Zeichen:
/// So kommen Umlaute bei jedem Scanner richtig an.
List<String> encodeList(SharedList list) {
  final json = jsonEncode({
    'id': list.id,
    'd': list.created.toIso8601String(),
    'w': list.words,
  });
  final data = base64Url.encode(gzip.encode(utf8.encode(json)));
  final sum = _checksum(data);
  final count = (data.length / _partLength).ceil();
  return [
    for (var i = 0; i < count; i++)
      '$_prefix:$sum:${i + 1}:$count:'
          '${data.substring(i * _partLength, min((i + 1) * _partLength, data.length))}',
  ];
}

/// Sammelt gescannte Codes, bis eine Liste vollständig ist.
class ListCollector {
  String? _sum;
  int _count = 0;
  final Map<int, String> _parts = {};

  int get count => _count;
  int get received => _parts.length;

  /// Nimmt einen gescannten Text an. Liefert die Liste, sobald alles da
  /// ist, sonst null. Fremde Codes werden ignoriert.
  SharedList? add(String code) {
    final f = code.split(':');
    if (f.length != 5 || f[0] != _prefix) return null;
    final index = int.tryParse(f[2]);
    final count = int.tryParse(f[3]);
    if (index == null || count == null) return null;
    if (count < 1 || count > _maxParts || index < 1 || index > count) {
      return null;
    }
    if (f[1] != _sum || count != _count) {
      // Ein Code einer anderen Liste: von vorn sammeln.
      _sum = f[1];
      _count = count;
      _parts.clear();
    }
    _parts[index] = f[4];
    if (_parts.length < count) return null;
    final data = [for (var i = 1; i <= count; i++) _parts[i]!].join();
    final list = _checksum(data) == _sum ? _decode(data) : null;
    if (list == null) _parts.clear();
    return list;
  }

  static SharedList? _decode(String data) {
    try {
      final json = jsonDecode(utf8.decode(gzip.decode(base64Url.decode(data))))
          as Map<String, dynamic>;
      final id = json['id'] as String;
      final raw = (json['w'] as List).cast<String>();
      // Wie bei der Eingabe von Hand säubern.
      final words = parseWords(raw.join('\n'));
      if (id.isEmpty ||
          id.length > 40 ||
          words.isEmpty ||
          words.length > _maxWords ||
          words.any((w) => w.length > _maxWordLength)) {
        return null;
      }
      return SharedList(
        id: id,
        created: DateTime.parse(json['d'] as String),
        words: words,
      );
    } catch (_) {
      return null;
    }
  }
}
