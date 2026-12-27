import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'dictation_code.dart';
import 'dictation_lists_screen.dart';
import 'dictation_store.dart';

/// Gemeinsamer Rahmen: Zurück, Titel, Inhalt.
class _Frame extends StatelessWidget {
  const _Frame({required this.title, required this.builder});

  final String title;

  /// Bekommt die Texteinheit.
  final Widget Function(double t) builder;

  @override
  Widget build(BuildContext context) {
    final t = max(MediaQuery.sizeOf(context).shortestSide / 100, 5.2);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: dictationBackground),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(t * 2),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Zurück',
                      iconSize: t * 6,
                      color: Colors.white70,
                      onPressed: () => Navigator.of(context).pop(),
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
                    SizedBox(width: t * 8),
                  ],
                ),
                SizedBox(height: t * 2),
                Expanded(child: builder(t)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Zeigt die Liste als QR-Code. Lange Listen brauchen mehrere Codes, die
/// sich von selbst abwechseln.
class DictationShareScreen extends StatefulWidget {
  const DictationShareScreen({super.key, required this.list});

  final DictationList list;

  @override
  State<DictationShareScreen> createState() => _DictationShareScreenState();
}

class _DictationShareScreenState extends State<DictationShareScreen> {
  late final List<String> _codes = encodeList(SharedList.of(widget.list));
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (_codes.length > 1) {
      _timer = Timer.periodic(const Duration(milliseconds: 1200), (_) {
        setState(() => _index = (_index + 1) % _codes.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _Frame(
      title: 'Liste teilen',
      builder: (t) => Column(
        children: [
          Text(
            'Auf dem anderen Gerät: Diktat öffnen und „Liste scannen“ '
            'antippen.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: t * 3.4, color: Colors.white),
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
                    data: _codes[_index],
                    // Wenig Fehlerkorrektur, dafür größere Kästchen: Auf
                    // einem Bildschirm verschmutzt nichts.
                    errorCorrectionLevel: QrErrorCorrectLevel.L,
                    padding: EdgeInsets.zero,
                    semanticsLabel: 'QR-Code der Wörterliste',
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: t * 2),
          Text(
            [
              dictationDate(widget.list.created),
              wordCount(widget.list.words.length),
              if (_codes.length > 1) 'Code ${_index + 1} von ${_codes.length}',
            ].join('  ·  '),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: schoolFont,
              fontSize: t * 4,
              color: const Color(0xFFFFE082),
            ),
          ),
        ],
      ),
    );
  }
}

/// Scannt eine Liste mit der Kamera und fragt, ob sie übernommen wird.
class DictationScanScreen extends StatefulWidget {
  const DictationScanScreen({super.key, required this.store, this.camera});

  final DictationStore store;

  /// Für Tests: Ersatz für das Kamerabild. Bekommt die Funktion, die einen
  /// gescannten Text annimmt.
  final Widget Function(ValueChanged<String> onCode)? camera;

  @override
  State<DictationScanScreen> createState() => _DictationScanScreenState();
}

class _DictationScanScreenState extends State<DictationScanScreen> {
  final _collector = ListCollector();
  SharedList? _found;

  void _onCode(String code) {
    if (_found != null || !mounted) return;
    final before = _collector.received;
    final list = _collector.add(code);
    if (list != null || _collector.received != before) {
      setState(() => _found = list);
    }
  }

  void _accept() {
    widget.store.receive(_found!);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return _Frame(
      title: 'Liste scannen',
      builder: (t) => _found == null ? _scanner(t) : _confirm(t, _found!),
    );
  }

  Widget _scanner(double t) {
    final waiting = _collector.received > 0;
    return Column(
      children: [
        Text(
          waiting
              ? 'Weiter draufhalten: ${_collector.received} von '
                  '${_collector.count} Codes'
              : 'Halte die Kamera auf den QR-Code des anderen Geräts.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: t * 3.6, color: Colors.white),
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
                        final text = b.rawValue;
                        if (text != null) _onCode(text);
                      }
                    },
                    errorBuilder: (context, error) => ColoredBox(
                      color: Colors.black38,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(t * 5),
                          child: Text(
                            error.errorCode ==
                                    MobileScannerErrorCode.permissionDenied
                                ? 'Die App darf die Kamera nicht benutzen. '
                                    'Das lässt sich in den Einstellungen '
                                    'unter „Lernspiele“ erlauben.'
                                : 'Die Kamera lässt sich nicht starten.',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(fontSize: t * 4, color: Colors.white),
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
  }

  Widget _confirm(double t, SharedList found) {
    final known = widget.store.byId(found.id);
    final same = known != null &&
        known.words.map((w) => w.text).join('\n') == found.words.join('\n');
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t * 100),
        child: Column(
          children: [
            Text(
              same
                  ? 'Diese Liste ist schon da.'
                  : known != null
                      ? 'Diese Liste gibt es schon. Die Wörter werden '
                          'aktualisiert, der Lernstand bleibt.'
                      : 'Diese Liste übernehmen?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: t * 4.2,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            SizedBox(height: t * 3),
            Flexible(
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(t * 4),
                decoration: BoxDecoration(
                  color: paperColor,
                  borderRadius: BorderRadius.circular(t * 3),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${dictationDate(found.created)}  ·  '
                        '${wordCount(found.words.length)}',
                        style: TextStyle(
                          fontFamily: schoolFont,
                          fontSize: t * 4.4,
                          color: inkColor,
                        ),
                      ),
                      SizedBox(height: t * 2),
                      Text(
                        found.words.join(', '),
                        style: TextStyle(
                          fontFamily: schoolFont,
                          fontSize: t * 4,
                          height: 1.4,
                          color: Colors.blueGrey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: t * 3),
            FilledButton(
              onPressed: same ? () => Navigator.of(context).pop() : _accept,
              child: Text(
                same
                    ? 'Zur Übersicht'
                    : known != null
                        ? 'Aktualisieren'
                        : 'Übernehmen',
                style: TextStyle(fontSize: t * 4, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
