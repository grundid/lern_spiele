import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'circuit_plan.dart';
import 'circuit_store.dart';
import 'circuit_widgets.dart';

Widget _text(double t, String text, {double size = 3.6}) => Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: t * size, height: 1.3, color: Colors.white),
    );

/// Zeigt den Plan als QR-Code.
class CircuitShareScreen extends StatelessWidget {
  const CircuitShareScreen({super.key, required this.plan});

  final CircuitPlan plan;

  @override
  Widget build(BuildContext context) => CircuitFrame(
        title: 'Plan teilen',
        builder: (t) => Column(
          children: [
            _text(
              t,
              'Auf dem anderen Gerät: Zirkeltraining öffnen und '
              '„Plan scannen“ antippen.',
            ),
            SizedBox(height: t * 2),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    padding: EdgeInsets.all(t * 3),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(t * 3),
                    ),
                    child: QrImageView(
                      data: plan.code,
                      errorCorrectionLevel: QrErrorCorrectLevel.L,
                      padding: EdgeInsets.zero,
                      semanticsLabel: 'QR-Code des Trainingsplans',
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: t * 2),
            _text(t, '${plan.name}\n${plan.summary}'),
          ],
        ),
      );
}

/// Scannt einen Plan und fragt, ob er übernommen wird.
class CircuitScanScreen extends StatefulWidget {
  const CircuitScanScreen({super.key, required this.store, this.camera});

  final CircuitStore store;

  /// Für Tests: Ersatz für das Kamerabild. Bekommt die Funktion, die einen
  /// gescannten Text annimmt.
  final Widget Function(ValueChanged<String> onCode)? camera;

  @override
  State<CircuitScanScreen> createState() => _CircuitScanScreenState();
}

class _CircuitScanScreenState extends State<CircuitScanScreen> {
  CircuitPlan? _found;
  bool _foreign = false;

  void _onCode(String code) {
    if (_found != null || !mounted) return;
    final plan = CircuitPlan.parse(code);
    if (plan == null && _foreign) return;
    setState(() {
      _found = plan;
      _foreign = plan == null;
    });
  }

  @override
  Widget build(BuildContext context) => CircuitFrame(
        title: 'Plan scannen',
        builder: (t) => _found == null ? _scanner(t) : _confirm(t, _found!),
      );

  Widget _scanner(double t) => Column(
        children: [
          _text(
            t,
            _foreign
                ? 'Das ist kein Trainingsplan.'
                : 'Halte die Kamera auf den QR-Code des anderen Geräts.',
          ),
          SizedBox(height: t * 2),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(t * 3),
              child: SizedBox.expand(
                child: widget.camera?.call(_onCode) ??
                    MobileScanner(
                      onDetect: (capture) {
                        for (final b in capture.barcodes) {
                          if (b.rawValue case final text?) _onCode(text);
                        }
                      },
                      errorBuilder: (context, error) => ColoredBox(
                        color: Colors.black38,
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.all(t * 5),
                            child: _text(
                              t,
                              error.errorCode ==
                                      MobileScannerErrorCode.permissionDenied
                                  ? 'Die App darf die Kamera nicht benutzen. '
                                      'Das lässt sich in den Einstellungen '
                                      'unter „Lernspiele“ erlauben.'
                                  : 'Die Kamera lässt sich nicht starten.',
                            ),
                          ),
                        ),
                      ),
                    ),
              ),
            ),
          ),
        ],
      );

  Widget _confirm(double t, CircuitPlan plan) {
    final known = widget.store.byId(plan.id);
    final same = known?.sameAs(plan) ?? false;
    return Column(
      children: [
        _text(
          t,
          same
              ? 'Diesen Plan hast du schon.'
              : known != null
                  ? 'Dein Plan „${known.name}“ wird durch diesen ersetzt.'
                  : 'Diesen Plan übernehmen?',
          size: 4.2,
        ),
        SizedBox(height: t),
        _text(t, '${plan.name}\n${plan.summary}'),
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
                    size: t * 20,
                    badge: '${i + 1}',
                    note: s.exercise.short(s.amount),
                    onTap: () => showExercise(context, s.exercise),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(height: t * 2),
        circuitButton(
          t,
          same
              ? 'Zur Übersicht'
              : known != null
                  ? 'Ersetzen'
                  : 'Übernehmen',
          Icons.check_rounded,
          () {
            if (!same) widget.store.put(plan);
            Navigator.of(context).pop();
          },
          main: true,
        ),
      ],
    );
  }
}
