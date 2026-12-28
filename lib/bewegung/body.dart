import 'dart:math';
import 'dart:ui';

/// Die Körperpunkte, die die Kamera erkennt. Die Reihenfolge ist dieselbe
/// wie in ios/Runner/BodyCamera.swift.
enum Joint {
  nose,
  leftShoulder,
  rightShoulder,
  leftElbow,
  rightElbow,
  leftWrist,
  rightWrist,
  leftHip,
  rightHip,
  leftKnee,
  rightKnee,
  leftAnkle,
  rightAnkle,
}

/// Verbindungen für das Strichmännchen.
const bodyBones = [
  (Joint.leftShoulder, Joint.rightShoulder),
  (Joint.leftShoulder, Joint.leftElbow),
  (Joint.leftElbow, Joint.leftWrist),
  (Joint.rightShoulder, Joint.rightElbow),
  (Joint.rightElbow, Joint.rightWrist),
  (Joint.leftShoulder, Joint.leftHip),
  (Joint.rightShoulder, Joint.rightHip),
  (Joint.leftHip, Joint.rightHip),
  (Joint.leftHip, Joint.leftKnee),
  (Joint.leftKnee, Joint.leftAnkle),
  (Joint.rightHip, Joint.rightKnee),
  (Joint.rightKnee, Joint.rightAnkle),
];

/// Ein ausgewertetes Kamerabild.
class BodyFrame {
  const BodyFrame({
    required this.time,
    required this.aspect,
    this.points = const {},
  });

  /// Aufnahmezeit in Sekunden.
  final double time;

  /// Breite durch Höhe des Kamerabilds.
  final double aspect;

  /// Lage im Bild, 0 bis 1, y zeigt nach oben. Leer, wenn niemand da ist.
  final Map<Joint, Offset> points;

  /// Derselbe Punkt mit der Bildhöhe als Einheit, damit Abstände stimmen.
  Offset? at(Joint j) {
    final p = points[j];
    return p == null ? null : Offset(p.dx * aspect, p.dy);
  }

  Offset? _mid(Joint a, Joint b) {
    final p = at(a) ?? at(b), q = at(b) ?? at(a);
    return p == null || q == null ? null : (p + q) / 2;
  }

  Offset? get shoulder => _mid(Joint.leftShoulder, Joint.rightShoulder);
  Offset? get hip => _mid(Joint.leftHip, Joint.rightHip);

  /// Rumpflänge, der Maßstab für die Arme.
  double? get torso {
    final s = shoulder, h = hip;
    if (s == null || h == null) return null;
    final d = (s - h).distance;
    return d > 0.04 ? d : null;
  }

  /// Beinlänge, der Maßstab für die Beine: Kinder haben im Verhältnis zum
  /// Rumpf kürzere Beine als Erwachsene.
  double? get leg {
    final lengths = [
      for (final (h, a) in const [
        (Joint.leftHip, Joint.leftAnkle),
        (Joint.rightHip, Joint.rightAnkle),
      ])
        if (at(h) case final p?)
          if (at(a) case final q?) (p - q).distance,
    ];
    if (lengths.isEmpty) return null;
    final d = lengths.reduce(max);
    return d > 0.04 ? d : null;
  }

  bool sees(Iterable<Joint> joints) => joints.every(points.containsKey);
}
