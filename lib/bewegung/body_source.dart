import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'body.dart';

/// Warum die Kamera nicht läuft.
enum BodyProblem {
  denied('Die Kamera ist nicht erlaubt. Eltern können sie in den '
      'Einstellungen bei „Lernspiele“ einschalten.'),
  missing('Ich finde keine Kamera.');

  const BodyProblem(this.text);
  final String text;
}

/// Liefert die Körperbewegungen für alle Bewegungsspiele.
abstract class BodySource {
  /// Gibt es die Körpererkennung auf diesem Gerät?
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Stream<BodyFrame> get frames;

  /// Startet die Kamera; null, wenn alles geklappt hat.
  Future<BodyProblem?> start();
  Future<void> stop();

  /// Das Kamerabild, gespiegelt und vollständig eingepasst.
  Widget preview();
}

/// Frontkamera und Körpererkennung von iPadOS und iOS
/// (ios/Runner/BodyCamera.swift). Bilder verlassen die Kamera nicht, hier
/// kommen nur Punkte an.
class CameraBodySource implements BodySource {
  static const _method = MethodChannel('lernspiele/koerper');
  static const _events = EventChannel('lernspiele/koerper/punkte');

  @override
  late final Stream<BodyFrame> frames =
      _events.receiveBroadcastStream().map((e) => decode(e as Float64List));

  /// Zeit, Seitenverhältnis, danach x und y je Punkt; NaN: nicht erkannt.
  static BodyFrame decode(Float64List v) => BodyFrame(
        time: v[0],
        aspect: v[1],
        points: {
          for (final j in Joint.values)
            if (v.length > 3 + 2 * j.index && !v[2 + 2 * j.index].isNaN)
              j: Offset(v[2 + 2 * j.index], v[3 + 2 * j.index]),
        },
      );

  @override
  Future<BodyProblem?> start() async {
    try {
      return switch (await _method.invokeMethod<String>('start')) {
        null => null,
        'denied' => BodyProblem.denied,
        _ => BodyProblem.missing,
      };
    } on MissingPluginException {
      return BodyProblem.missing;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _method.invokeMethod<void>('stop');
    } on MissingPluginException {
      // Ohne Kamera gibt es nichts anzuhalten.
    }
  }

  @override
  Widget preview() => const UiKitView(viewType: 'lernspiele/kamerabild');
}
