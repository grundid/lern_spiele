/// Ein Level des Mengenmagnets: Zwei Kugelmengen müssen zusammen [sum]
/// ergeben.
class MagnetLevel {
  const MagnetLevel({
    required this.number,
    required this.sum,
    required this.pairs,
    required this.spawnSeconds,
    required this.magnet,
  });

  final int number;

  /// Zielsumme, z. B. 10: 3 + 7, 4 + 6, …
  final int sum;

  /// So viele Paare muss man bilden, um das Level zu schaffen.
  final int pairs;

  /// Abstand, in dem neue Mengen von oben kommen (zu Beginn des Levels).
  /// Liegen nur noch wenige Mengen im Feld, kommen sofort neue.
  final double spawnSeconds;

  /// Stärke des Magnets (1 = Level 1). Je kleiner, desto näher muss man
  /// die Mengen zusammenbringen, bevor sie sich anziehen bzw. abstoßen.
  final double magnet;
}

/// Zielsummen der Level, in dieser Reihenfolge.
const magnetSums = [3, 5, 7, 10, 11, 12, 13, 14, 15, 17];

final magnetLevels = [
  for (var i = 0; i < magnetSums.length; i++)
    MagnetLevel(
      number: i + 1,
      sum: magnetSums[i],
      // Level 1 und 2: 20 Paare, danach 10 mehr pro Level bis 100.
      pairs: i < 2 ? 20 : 20 + (i - 1) * 10,
      // Am Anfang ganz ohne Zeitdruck, später etwas zügiger.
      spawnSeconds: 30.0 - i * 1.6,
      // Level 1: zieht schon aus großer Entfernung, Level 10: nur noch aus
      // nächster Nähe.
      magnet: 1.0 - i * 0.085,
    ),
];
