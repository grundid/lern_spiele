import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'duel_link.dart';

/// Baut das Spiel, sobald beide verbunden sind.
typedef DuelGameBuilder = Widget Function(DuelLink link);

const _dark = Color(0xFF14233A);

/// Gemeinsamer Rahmen: Zurück, Titel, Inhalt.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.title,
    required this.background,
    required this.builder,
  });

  final String title;
  final Gradient background;

  /// Bekommt die Texteinheit.
  final Widget Function(double t) builder;

  @override
  Widget build(BuildContext context) {
    final t = max(MediaQuery.sizeOf(context).shortestSide / 100, 4.0);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: background),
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

Widget _text(double t, String text, {double size = 3.8}) => Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: t * size, color: Colors.white, height: 1.3),
    );

Widget _retry(double t, String text, VoidCallback onPressed) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off_rounded, size: t * 16, color: Colors.amber),
          SizedBox(height: t * 2),
          _text(t, text),
          SizedBox(height: t * 4),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: _dark,
              padding:
                  EdgeInsets.symmetric(horizontal: t * 6, vertical: t * 2.5),
            ),
            onPressed: onPressed,
            child: Text(
              'Nochmal versuchen',
              style: TextStyle(fontSize: t * 4, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

/// Zeigt den QR-Code und wartet auf das andere Kind.
class DuelHostScreen extends StatefulWidget {
  const DuelHostScreen({
    super.key,
    required this.title,
    required this.game,
    required this.me,
    required this.setup,
    required this.background,
    required this.openGame,
    this.openHost = DuelHost.open,
  });

  final String title;

  /// Kennzeichen des Spiels im Code.
  final String game;
  final DuelPlayer me;
  final DuelMessage setup;
  final Gradient background;
  final DuelGameBuilder openGame;

  /// Für Tests austauschbar.
  final Future<DuelHost?> Function(String game, DuelPlayer me,
      {DuelMessage setup}) openHost;

  @override
  State<DuelHostScreen> createState() => _DuelHostScreenState();
}

class _DuelHostScreenState extends State<DuelHostScreen> {
  DuelHost? _host;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _host?.close();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() => _failed = false);
    final host =
        await widget.openHost(widget.game, widget.me, setup: widget.setup);
    if (!mounted) {
      await host?.close();
      return;
    }
    setState(() {
      _host = host;
      _failed = host == null;
    });
    if (host == null) return;
    final link = await host.guest;
    if (!mounted) return link.close();
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => widget.openGame(link)),
    );
  }

  @override
  Widget build(BuildContext context) => _Frame(
        title: widget.title,
        background: widget.background,
        builder: (t) {
          final host = _host;
          if (_failed) {
            return _retry(t, 'Dieses Gerät ist in keinem WLAN.', () => _open());
          }
          return Column(
            children: [
              _text(
                t,
                'Auf dem anderen Gerät: „${widget.title}“ öffnen, '
                '„Mitspielen“ antippen und diesen Code scannen.',
              ),
              SizedBox(height: t * 2),
              Expanded(
                child: Center(
                  child: host == null
                      ? const CircularProgressIndicator(color: Colors.amber)
                      : AspectRatio(
                          aspectRatio: 1,
                          child: Container(
                            padding: EdgeInsets.all(t * 3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(t * 3),
                            ),
                            child: QrImageView(
                              data: host.invite.code,
                              errorCorrectionLevel: QrErrorCorrectLevel.L,
                              padding: EdgeInsets.zero,
                              semanticsLabel: 'QR-Code zum Mitspielen',
                            ),
                          ),
                        ),
                ),
              ),
              SizedBox(height: t * 2),
              _text(t, 'Beide Geräte müssen im selben WLAN sein.', size: 3.2),
            ],
          );
        },
      );
}

/// Scannt den Code des anderen Geräts und verbindet sich.
class DuelJoinScreen extends StatefulWidget {
  const DuelJoinScreen({
    super.key,
    required this.title,
    required this.game,
    required this.me,
    required this.background,
    required this.openGame,
    this.camera,
    this.join = joinDuel,
  });

  final String title;
  final String game;
  final DuelPlayer me;
  final Gradient background;
  final DuelGameBuilder openGame;

  /// Für Tests: Ersatz für das Kamerabild. Bekommt die Funktion, die einen
  /// gescannten Text annimmt.
  final Widget Function(ValueChanged<String> onCode)? camera;
  final Future<DuelLink?> Function(DuelInvite invite, DuelPlayer me,
      {bool Function()? cancelled}) join;

  @override
  State<DuelJoinScreen> createState() => _DuelJoinScreenState();
}

class _DuelJoinScreenState extends State<DuelJoinScreen> {
  bool _connecting = false;
  bool _failed = false;
  bool _foreign = false;

  Future<void> _onCode(String code) async {
    if (_connecting || _failed || !mounted) return;
    final invite = DuelInvite.parse(code);
    if (invite == null || invite.game != widget.game) {
      if (!_foreign) setState(() => _foreign = true);
      return;
    }
    setState(() => _connecting = true);
    final link =
        await widget.join(invite, widget.me, cancelled: () => !mounted);
    if (!mounted) {
      await link?.close();
      return;
    }
    if (link == null) {
      setState(() {
        _connecting = false;
        _failed = true;
      });
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => widget.openGame(link)),
    );
  }

  @override
  Widget build(BuildContext context) => _Frame(
        title: 'Mitspielen',
        background: widget.background,
        builder: (t) => _failed
            ? _retry(
                t,
                'Das andere Gerät ist nicht zu erreichen.\n'
                'Sind beide im selben WLAN? Eltern: In den Einstellungen bei '
                '„Lernspiele“ muss „Lokales Netzwerk“ an sein.',
                () => setState(() => _failed = _foreign = false),
              )
            : _connecting
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(color: Colors.amber),
                        SizedBox(height: t * 4),
                        _text(t, 'Ich verbinde euch …', size: 5),
                      ],
                    ),
                  )
                : _scanner(t),
      );

  Widget _scanner(double t) => Column(
        children: [
          _text(
            t,
            _foreign
                ? 'Das ist kein Code für „${widget.title}“.'
                : 'Halte die Kamera auf den Code des anderen Geräts.',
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
}
