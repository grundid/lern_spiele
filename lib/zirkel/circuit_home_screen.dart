import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'circuit_edit_screen.dart';
import 'circuit_log_screen.dart';
import 'circuit_plan.dart';
import 'circuit_run_screen.dart';
import 'circuit_share_screens.dart';
import 'circuit_store.dart';
import 'circuit_widgets.dart';
import 'figure.dart';

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Eigene und fertige Trainingspläne.
class CircuitHomeScreen extends StatelessWidget {
  const CircuitHomeScreen({
    super.key,
    required this.store,
    required this.sound,
  });

  final CircuitStore store;
  final SoundService sound;

  @override
  Widget build(BuildContext context) => CircuitFrame(
        title: 'Zirkeltraining',
        back: 'Zurück zu den Spielen',
        action: AudioToggles(sound: sound, size: circuitUnit(context) * 5),
        builder: (t) => ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: t * 2,
                runSpacing: t * 1.5,
                children: [
                  circuitButton(t, 'Neuer Plan', Icons.add_rounded,
                      () => _open(context, CircuitEditScreen(store: store)),
                      main: true),
                  circuitButton(
                      t,
                      'Plan scannen',
                      Icons.qr_code_scanner_rounded,
                      () => _open(context, CircuitScanScreen(store: store))),
                  circuitButton(t, 'Protokoll', Icons.calendar_month_rounded,
                      () => _open(context, CircuitLogScreen(store: store))),
                ],
              ),
              _heading(t, 'Meine Pläne'),
              if (store.plans.isEmpty)
                Text(
                  'Stell dir dein eigenes Training zusammen!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: t * 3.6, color: Colors.white70),
                ),
              for (final p in store.plans) _card(context, t, p),
              _heading(t, 'Fertige Pläne'),
              for (final p in circuitTemplates) _card(context, t, p),
            ],
          ),
        ),
      );

  Widget _heading(double t, String text) => Padding(
        padding: EdgeInsets.only(top: t * 3.5, bottom: t * 1.5),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: t * 4.4,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      );

  Widget _card(BuildContext context, double t, CircuitPlan plan) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: t * 120),
          child: Card(
            color: circuitPaper,
            margin: EdgeInsets.only(bottom: t * 2),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _open(
                context,
                CircuitPlanScreen(plan: plan, store: store, sound: sound),
              ),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(t * 2.5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      style: TextStyle(
                        fontSize: t * 4.4,
                        fontWeight: FontWeight.w900,
                        color: circuitDark,
                      ),
                    ),
                    Text(
                      plan.summary,
                      style: TextStyle(
                          fontSize: t * 3.2, color: Colors.blueGrey.shade700),
                    ),
                    SizedBox(height: t),
                    Wrap(
                      spacing: t,
                      runSpacing: t,
                      children: [
                        for (final s in plan.steps)
                          Container(
                            width: t * 10,
                            height: t * 9,
                            padding: EdgeInsets.all(t * .5),
                            decoration: BoxDecoration(
                              color: circuitTile,
                              borderRadius: BorderRadius.circular(t * 1.5),
                            ),
                            child: ExerciseFigure(s.exercise, animate: false),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Ein Plan mit allen Übungen; von hier geht das Training los.
class CircuitPlanScreen extends StatelessWidget {
  const CircuitPlanScreen({
    super.key,
    required this.plan,
    required this.store,
    required this.sound,
  });

  final CircuitPlan plan;
  final CircuitStore store;
  final SoundService sound;

  Future<void> _delete(BuildContext context) async {
    final navigator = Navigator.of(context);
    final ok = await circuitConfirm(
      context,
      title: 'Plan löschen?',
      text: 'Der Plan „${plan.name}“ wird gelöscht. Das Protokoll bleibt.',
      yes: 'Löschen',
      no: 'Behalten',
    );
    if (!ok) return;
    navigator.pop();
    store.remove(plan);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final own = store.byId(plan.id);
          return _page(context, own ?? plan, own != null);
        },
      );

  Widget _page(BuildContext context, CircuitPlan plan, bool own) =>
      CircuitFrame(
        title: plan.name,
        action: AudioToggles(sound: sound, size: circuitUnit(context) * 5),
        builder: (t) => Column(
          children: [
            Text(
              '${plan.summary} · ${plan.rest} s Pause',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: t * 3.4, color: Colors.white),
            ),
            SizedBox(height: t * 2),
            Expanded(
              child: SingleChildScrollView(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: t * 2,
                  runSpacing: t * 2,
                  children: [
                    for (final (i, s) in plan.steps.indexed)
                      ExerciseTile(
                        s.exercise,
                        size: t * 22,
                        badge: '${i + 1}',
                        note: s.exercise.short(s.amount),
                        onTap: () => showExercise(context, s.exercise),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(height: t * 1.5),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: t * 1.5,
              runSpacing: t,
              children: [
                circuitButton(
                  t,
                  'Training starten',
                  Icons.play_arrow_rounded,
                  () => _open(
                    context,
                    CircuitRunScreen(plan: plan, store: store, sound: sound),
                  ),
                  main: true,
                ),
                if (own) ...[
                  _tool(
                    t,
                    'Plan ändern',
                    Icons.edit_rounded,
                    () => _open(
                        context, CircuitEditScreen(store: store, plan: plan)),
                  ),
                  _tool(t, 'Plan teilen', Icons.qr_code_2_rounded,
                      () => _open(context, CircuitShareScreen(plan: plan))),
                  _tool(t, 'Plan löschen', Icons.delete_outline_rounded,
                      () => _delete(context)),
                ] else
                  circuitButton(t, 'Anpassen', Icons.edit_rounded, () {
                    // Wird beim Speichern ein eigener Plan.
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => CircuitEditScreen(
                          store: store,
                          plan: plan,
                          copy: true,
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ],
        ),
      );

  Widget _tool(double t, String tip, IconData icon, VoidCallback onPressed) =>
      IconButton.filled(
        tooltip: tip,
        iconSize: t * 5,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFFB2DFDB),
          foregroundColor: circuitDark,
        ),
        onPressed: onPressed,
        icon: Icon(icon),
      );
}
