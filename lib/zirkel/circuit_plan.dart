import 'dart:convert';
import 'dart:math';

import 'exercises.dart';

/// Eine Übung im Plan mit Anzahl oder Sekunden.
class CircuitStep {
  const CircuitStep(this.exercise, this.amount);

  final Exercise exercise;
  final int amount;

  List<Object> toJson() => [exercise.name, amount];

  /// Null bei Übungen, die diese Version nicht kennt.
  static CircuitStep? fromJson(Object? json) {
    if (json case [final String name, final int amount]) {
      // Den Unterarmstütz gibt es nicht mehr; statt seiner Sekunden gilt der
      // Vorschlag der neuen Übung.
      if (name == 'plank') {
        return CircuitStep(Exercise.windmill, Exercise.windmill.start);
      }
      final exercise = Exercise.byName(name);
      if (exercise != null && exercise.allows(amount)) {
        return CircuitStep(exercise, amount);
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is CircuitStep &&
      other.exercise == exercise &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(exercise, amount);
}

/// Ein Zirkeltraining: Übungen, Runden und Pausen.
class CircuitPlan {
  const CircuitPlan({
    required this.id,
    required this.name,
    required this.steps,
    this.rounds = 1,
    this.rest = 20,
  });

  static const maxSteps = 20;
  static const maxRounds = 5;
  static const maxNameLength = 30;
  static const rests = [10, 15, 20, 30, 45, 60];

  /// Zufällige Kennung, auf allen Geräten dieselbe.
  final String id;
  final String name;
  final List<CircuitStep> steps;
  final int rounds;

  /// Pause nach jeder Übung in Sekunden.
  final int rest;

  static String newId() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 12; i++) random.nextInt(36).toRadixString(36),
    ].join();
  }

  bool sameAs(CircuitPlan other) =>
      jsonEncode(toJson()) == jsonEncode(other.toJson());

  /// Geschätzte Dauer in Minuten, mindestens 1.
  int get minutes {
    final work = steps.fold(0.0, (s, e) => s + e.exercise.secondsFor(e.amount));
    final pauses = max(0, steps.length * rounds - 1) * rest;
    return max(1, ((work * rounds + pauses) / 60).round());
  }

  /// Z. B. „5 Übungen · 2 Runden · ca. 8 Min.“
  String get summary => [
        steps.length == 1 ? '1 Übung' : '${steps.length} Übungen',
        rounds == 1 ? '1 Runde' : '$rounds Runden',
        'ca. $minutes Min.',
      ].join(' · ');

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': name,
        'r': rounds,
        'p': rest,
        's': [for (final s in steps) s.toJson()],
      };

  /// Liest nur gültige Pläne, denn sie kommen auch aus fremden QR-Codes.
  static CircuitPlan? fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'n': final String name,
          'r': final int rounds,
          'p': final int rest,
          's': final List<dynamic> raw,
        }) {
      final steps = [for (final s in raw) CircuitStep.fromJson(s)];
      final clean = cleanName(name);
      if (RegExp(r'^[a-z0-9]{1,20}$').hasMatch(id) &&
          clean.isNotEmpty &&
          rounds >= 1 &&
          rounds <= maxRounds &&
          rests.contains(rest) &&
          steps.isNotEmpty &&
          steps.length <= maxSteps &&
          !steps.contains(null)) {
        return CircuitPlan(
          id: id,
          name: clean,
          steps: steps.nonNulls.toList(),
          rounds: rounds,
          rest: rest,
        );
      }
    }
    return null;
  }

  static String cleanName(String name) {
    final s = name.replaceAll(RegExp(r'\s+'), ' ').trim();
    return String.fromCharCodes(s.runes.take(maxNameLength)).trim();
  }

  static const _prefix = 'LERNTRAINING1:';

  /// Der Text im QR-Code. Base64, damit Umlaute bei jedem Scanner richtig
  /// ankommen.
  String get code => _prefix + base64Url.encode(utf8.encode(jsonEncode(this)));

  static CircuitPlan? parse(String code) {
    if (!code.startsWith(_prefix) || code.length > 3000) return null;
    try {
      return fromJson(jsonDecode(
          utf8.decode(base64Url.decode(code.substring(_prefix.length)))));
    } on FormatException {
      return null;
    }
  }
}

/// Fertige Pläne zum Starten oder Anpassen.
const circuitTemplates = [
  CircuitPlan(
    id: 'aufwaermen',
    name: 'Aufwärmen',
    rest: 10,
    steps: [
      CircuitStep(Exercise.knees, 20),
      CircuitStep(Exercise.jack, 10),
      CircuitStep(Exercise.lunge, 6),
      CircuitStep(Exercise.flamingo, 10),
    ],
  ),
  CircuitPlan(
    id: 'tiere',
    name: 'Tiertraining',
    rounds: 2,
    steps: [
      CircuitStep(Exercise.frog, 6),
      CircuitStep(Exercise.bug, 10),
      CircuitStep(Exercise.flamingo, 15),
    ],
  ),
  CircuitPlan(
    id: 'kurz',
    name: 'Kurz und knackig',
    rounds: 2,
    steps: [
      CircuitStep(Exercise.jack, 15),
      CircuitStep(Exercise.squat, 10),
      CircuitStep(Exercise.pushup, 5),
      CircuitStep(Exercise.windmill, 10),
      CircuitStep(Exercise.bridge, 10),
    ],
  ),
];
