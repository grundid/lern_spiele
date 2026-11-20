// Erzeugt die TierDoku-Level einmalig und schreibt sie nach
// lib/tierdoku/tierdoku_puzzles.dart, damit das Spiel sofort startet.
//
// Aufruf aus dem Projektordner:  dart run tool/generate_tierdoku.dart
import 'dart:io';

import 'package:ein_mal_eins/tierdoku/tierdoku_puzzle.dart';

/// (Feldgröße, Seed) pro Level.
const levels = [
  (5, 101), (5, 102), (5, 103), //
  (6, 104), (6, 105), (6, 106), (6, 107),
  (7, 108), (7, 109), (7, 110), (7, 111),
  (8, 112), (8, 113), (8, 114), (8, 115),
];

void main() {
  final out = StringBuffer()
    ..writeln(
        '// Erzeugt von tool/generate_tierdoku.dart – nicht von Hand ändern.')
    ..writeln('//')
    ..writeln(
        '// Jede Zeile eines Felds: ein Buchstabe pro Zelle = Farbbereich.')
    ..writeln('// solution[row] = Spalte des Tiers.')
    ..writeln()
    ..writeln("import 'tierdoku_puzzle.dart';")
    ..writeln()
    ..writeln('final List<TierDokuPuzzle> tierDokuPuzzles = [');
  for (final (size, seed) in levels) {
    final p = TierDokuPuzzle.generate(size, seed);
    final rows = p.regions
        .map((r) => "'${r.map((g) => String.fromCharCode(65 + g)).join()}'")
        .join(', ');
    out.writeln('  TierDokuPuzzle.parse([$rows], ${p.solution}),');
    stdout.writeln('$size×$size (Seed $seed):');
    for (final r in p.regions) {
      stdout
          .writeln('  ${r.map((g) => String.fromCharCode(65 + g)).join(' ')}');
    }
  }
  out.writeln('];');
  File('lib/tierdoku/tierdoku_puzzles.dart').writeAsStringSync(out.toString());
  stdout.writeln('${levels.length} Level geschrieben.');
}
