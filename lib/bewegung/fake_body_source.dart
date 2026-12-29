import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'body.dart';
import 'body_source.dart';

/// Künstliche Figur für Tests: [hands] und [feet] laufen von 0 (zu) bis 1
/// (auf). [top] begrenzt die Arme, [width] ist der Abstand der Füße in
/// Beinlängen, wenn sie offen sind, [shut], wenn sie zusammen sind. [lift] ist
/// die Sprunghöhe in Beinlängen. [side] schiebt die Figur um so viele
/// Beinlängen zur Seite, [arm] streckt einen Arm aus (-1 links, 1 rechts).
BodyFrame fakeBody(
  double time, {
  double hands = 0,
  double feet = 0,
  double top = 1,
  double width = 0.95,
  double shut = 0.25,
  double legs = 1.65,
  double scale = 0.2,
  double noise = 0,
  double lift = 0,
  double side = 0,
  int arm = 0,
  double aspect = 0.75,
  Random? random,
}) {
  final cx = aspect / 2 + side * legs * scale;
  final hip = 0.45 + lift * legs * scale;
  final shoulder = hip + scale;
  final leg = legs * scale;
  final half = (shut + (width - shut) * feet) * leg / 2;
  Offset p(double x, double y) {
    double n() =>
        noise == 0 ? 0 : (random!.nextDouble() * 2 - 1) * noise * scale;
    return Offset((x + n()) / aspect, y + n());
  }

  final points = {Joint.nose: p(cx, shoulder + 0.4 * scale)};
  for (final (s, joints) in const [
    (
      -1,
      [
        Joint.leftShoulder,
        Joint.leftElbow,
        Joint.leftWrist,
        Joint.leftHip,
        Joint.leftKnee,
        Joint.leftAnkle,
      ]
    ),
    (
      1,
      [
        Joint.rightShoulder,
        Joint.rightElbow,
        Joint.rightWrist,
        Joint.rightHip,
        Joint.rightKnee,
        Joint.rightAnkle,
      ]
    ),
  ]) {
    final up = arm == s ? 0.5 : hands;
    final angle = (-80 + (80 + 80 * top) * up) * pi / 180;
    final sx = cx + s * 0.36 * scale, hx = s * 0.22 * scale;
    final dx = s * cos(angle) * 1.05 * scale, dy = sin(angle) * 1.05 * scale;
    final down = sqrt(leg * leg - pow(s * half - hx, 2));
    points[joints[0]] = p(sx, shoulder);
    points[joints[1]] = p(sx + dx / 2, shoulder + dy / 2);
    points[joints[2]] = p(sx + dx, shoulder + dy);
    points[joints[3]] = p(cx + hx, hip);
    points[joints[4]] = p(cx + (hx + s * half) / 2, hip - down / 2);
    points[joints[5]] = p(cx + s * half, hip - down);
  }
  return BodyFrame(time: time, aspect: aspect, points: points);
}

/// Für Tests: Bilder kommen von Hand über [add].
class FakeBodySource implements BodySource {
  FakeBodySource({this.problem});

  final BodyProblem? problem;
  final _frames = StreamController<BodyFrame>.broadcast();
  bool running = false;

  void add(BodyFrame frame) => _frames.add(frame);

  @override
  Stream<BodyFrame> get frames => _frames.stream;

  @override
  Future<BodyProblem?> start() async {
    running = problem == null;
    return problem;
  }

  @override
  Future<void> stop() async => running = false;

  @override
  Widget preview() => const ColoredBox(color: Color(0xFF37474F));
}
