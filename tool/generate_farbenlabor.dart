// Erzeugt die Farbenlabor-Level einmalig und schreibt sie nach
// lib/farbenlabor/lab_levels_data.dart, damit das Spiel sofort startet.
//
// Aufruf aus dem Projektordner:  dart run tool/generate_farbenlabor.dart
import 'dart:io';
import 'dart:math';

import 'package:ein_mal_eins/farbenlabor/lab_state.dart';

/// Anzahl Farben pro Level (Gläser = Farben + 2).
const colorsPerLevel = [
  3, 3, 4, 4, 5, 5, 6, 6, 7, 7, //
  8, 8, 8, 9, 9, 9, 10, 10, 10, 10,
];

void main() {
  final rng = Random(2026);
  final out = StringBuffer()
    ..writeln(
        '// Erzeugt von tool/generate_farbenlabor.dart – nicht von Hand ändern.')
    ..writeln('//')
    ..writeln(
        '// Ein Eintrag pro Level: Gläser durch | getrennt, eine Ziffer pro')
    ..writeln('// Schicht (Farbnummer) von unten nach oben.')
    ..writeln()
    ..writeln('const List<String> labLevelData = [');
  for (var i = 0; i < colorsPerLevel.length; i++) {
    final sw = Stopwatch()..start();
    final state = generateLab(colorsPerLevel[i], rng);
    final moves = solveLab(state)!.length;
    out.writeln("  '${state.encode()}',");
    stdout.writeln('Level ${i + 1}: ${colorsPerLevel[i]} Farben, '
        'Lösung mit $moves Zügen gefunden (${sw.elapsedMilliseconds} ms)');
  }
  out.writeln('];');
  File('lib/farbenlabor/lab_levels_data.dart')
      .writeAsStringSync(out.toString());
}
