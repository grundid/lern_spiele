import 'slide_pictures.dart';

export 'slide_pictures.dart';

/// Größen im Zahlen-Modus: 3×3 bis 10×10 (Hunderterbrett ohne die 100).
const List<int> numberSizes = [3, 4, 5, 6, 7, 8, 9, 10];

/// Ein Bild-Level: Foto aus Deutschland mit Bildnachweis.
class PictureLevel {
  const PictureLevel({
    required this.title,
    required this.region,
    required this.asset,
    required this.size,
    required this.author,
    required this.license,
    required this.source,
  });

  final String title;
  final String region;

  /// Pfad des Fotos in assets/ (quadratisch zugeschnitten).
  final String asset;
  final int size;
  final String author;
  final String license;

  /// Seite der Bildquelle (z. B. Wikimedia Commons), leer bei eigenen Fotos.
  final String source;

  /// Bildnachweis, z. B. „Foto: Fred Romero (CC BY 2.0), zugeschnitten“.
  String get credit => license.isEmpty
      ? 'Foto: $author'
      : 'Foto: $author ($license), via Wikimedia Commons, zugeschnitten';
}

/// Bild-Level mit fortlaufender Nummer (1, 2, …).
List<(int, PictureLevel)> get numberedPictureLevels => [
      for (var i = 0; i < pictureLevels.length; i++) (i + 1, pictureLevels[i]),
    ];
