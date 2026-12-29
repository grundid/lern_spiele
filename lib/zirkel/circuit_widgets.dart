import 'dart:math';

import 'package:flutter/material.dart';

import 'circuit_store.dart';
import 'exercises.dart';
import 'figure.dart';

const circuitBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF1F6B53), Color(0xFF12323F)],
);
const circuitDark = Color(0xFF123A33);
const circuitPaper = Color(0xFFF1F8E9);
const circuitTile = Color(0xFFDCEDC8);

/// Texteinheit; auf dem iPhone sind Texte im Verhältnis größer.
double circuitUnit(BuildContext context) =>
    max(MediaQuery.sizeOf(context).shortestSide / 100, 5.2);

/// Gemeinsamer Rahmen: Zurück, Titel, Inhalt.
class CircuitFrame extends StatelessWidget {
  const CircuitFrame({
    super.key,
    required this.title,
    required this.builder,
    this.back = 'Zurück',
    this.action,
  });

  final String title;
  final String back;

  /// Oben rechts.
  final Widget? action;

  /// Bekommt die Texteinheit.
  final Widget Function(double t) builder;

  @override
  Widget build(BuildContext context) {
    final t = circuitUnit(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: circuitBackground),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(t * 2),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: back,
                      iconSize: t * 6,
                      color: Colors.white70,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: t * 6,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    action ?? SizedBox(width: t * 8),
                  ],
                ),
                SizedBox(height: t * 1.5),
                Expanded(child: builder(t)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget circuitButton(
  double t,
  String label,
  IconData icon,
  VoidCallback? onPressed, {
  bool main = false,
}) =>
    FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: main ? Colors.amber : const Color(0xFFB2DFDB),
        foregroundColor: circuitDark,
        disabledBackgroundColor: Colors.white24,
        padding: EdgeInsets.symmetric(horizontal: t * 3.5, vertical: t * 1.8),
      ),
      icon: Icon(icon, size: t * 5),
      label: Text(
        label,
        style: TextStyle(fontSize: t * 3.6, fontWeight: FontWeight.w800),
      ),
    );

/// Kachel mit der animierten Übung.
class ExerciseTile extends StatelessWidget {
  const ExerciseTile(
    this.exercise, {
    super.key,
    required this.size,
    required this.onTap,
    this.note,
    this.badge,
    this.stars,
    this.onInfo,
  });

  final Exercise exercise;

  /// Breite der Kachel.
  final double size;
  final VoidCallback onTap;

  /// Unter dem Namen, z. B. „10 ×“.
  final String? note;

  /// Oben links, z. B. die Nummer.
  final String? badge;
  final int? stars;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final text = TextStyle(
      fontSize: size * .115,
      height: 1.2,
      fontWeight: FontWeight.w800,
      color: circuitDark,
    );
    return SizedBox(
      width: size,
      child: Material(
        color: circuitTile,
        borderRadius: BorderRadius.circular(size * .12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.all(size * .05),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AspectRatio(
                      aspectRatio: 1.15,
                      child: ExerciseFigure(exercise),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(exercise.label, style: text),
                    ),
                    if (note case final note?)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          note,
                          style: text.copyWith(
                            fontSize: size * .14,
                            color: const Color(0xFFD84315),
                          ),
                        ),
                      ),
                    if (stars case final stars?)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0;
                              i < CircuitStore.starSteps.length;
                              i++)
                            Icon(
                              i < stars
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: size * .15,
                              color: const Color(0xFFF9A825),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              if (badge case final badge?)
                Positioned(
                  left: size * .06,
                  top: size * .04,
                  child: Text(
                    badge,
                    style: text.copyWith(color: circuitDark.withAlpha(140)),
                  ),
                ),
              if (onInfo case final onInfo?)
                Positioned(
                  right: 0,
                  top: 0,
                  child: IconButton(
                    tooltip: '${exercise.label} erklären',
                    iconSize: size * .17,
                    alignment: Alignment.topRight,
                    padding: EdgeInsets.all(size * .05),
                    color: const Color(0xFF558B2F),
                    onPressed: onInfo,
                    icon: const Icon(Icons.info_outline_rounded),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zeigt groß, wie die Übung geht.
Future<void> showExercise(BuildContext context, Exercise e) => showDialog<void>(
      context: context,
      builder: (context) {
        final t = circuitUnit(context);
        final style =
            TextStyle(fontSize: t * 3.4, height: 1.35, color: circuitDark);
        return Dialog(
          backgroundColor: circuitTile,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: t * 80),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(t * 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e.label,
                    style: style.copyWith(
                        fontSize: t * 5.5, fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: t * 36, child: ExerciseFigure(e)),
                  SizedBox(height: t * 2),
                  Text(e.hint, textAlign: TextAlign.center, style: style),
                  SizedBox(height: t * 2),
                  Text(
                    'Leichter: ${e.easier}',
                    textAlign: TextAlign.center,
                    style: style.copyWith(color: const Color(0xFF33691E)),
                  ),
                  SizedBox(height: t * 3),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child:
                        Text('Alles klar', style: TextStyle(fontSize: t * 3.6)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

Future<bool> circuitConfirm(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  required String no,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(no),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;
