import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'move_progress.dart';

/// Warum die Sprachsteuerung nicht läuft.
enum VoiceProblem {
  denied('Für die Sprachsteuerung können Eltern in den Einstellungen bei '
      '„Lernspiele“ Mikrofon und Spracherkennung einschalten.'),
  missing('Für die Sprachsteuerung muss die Diktierfunktion an sein: '
      'Einstellungen, Allgemein, Tastatur, „Diktierfunktion aktivieren“.');

  const VoiceProblem(this.text);
  final String text;
}

/// Hört auf gesprochene Befehle.
abstract class VoiceEar {
  /// Für Tests austauschbar.
  static VoiceEar instance = DeviceEar();

  /// Der laufende Satz, bei jedem weiteren Wort neu. Ein Fehler bedeutet,
  /// dass die Erkennung trotz Mikrofon nicht geht.
  Stream<String> get texts;

  /// Lief das Zuhören schon einmal? Dann darf das Spiel dazu auffordern.
  bool get works;

  /// Gibt es Spracherkennung überhaupt? Ohne sie kein Hinweis.
  bool get exists;

  Future<VoiceProblem?> start(List<String> hints);
  Future<void> stop();

  /// Hört kurz weg, z. B. solange die App selbst spricht; das Mikrofon
  /// bleibt an. Danach beginnt ein neuer Satz. Jeder Start hebt das auf.
  Future<void> mute(bool on);
}

/// Die Spracherkennung von iPadOS und iOS (ios/Runner/VoiceEar.swift), nur
/// auf dem Gerät.
class DeviceEar implements VoiceEar {
  static const _method = MethodChannel('lernspiele/sprache');
  static const _events = EventChannel('lernspiele/sprache/worte');

  @override
  late final Stream<String> texts =
      _events.receiveBroadcastStream().map((e) => '$e').handleError((Object e) {
    works = false;
    throw e;
  });

  @override
  bool works = false;

  @override
  bool exists = true;

  @override
  Future<VoiceProblem?> start(List<String> hints) async {
    try {
      final problem = await _method.invokeMethod<String>('start', hints);
      if (problem == 'stopped') return null;
      works = problem == null;
      return switch (problem) {
        null => null,
        'denied' => VoiceProblem.denied,
        _ => VoiceProblem.missing,
      };
    } on MissingPluginException {
      works = exists = false;
      return VoiceProblem.missing;
    }
  }

  @override
  Future<void> stop() async {
    if (!exists) return;
    try {
      await _method.invokeMethod<void>('stop');
    } on MissingPluginException {
      exists = false;
    }
  }

  @override
  Future<void> mute(bool on) async {
    if (!exists) return;
    try {
      await _method.invokeMethod<void>('mute', on);
    } on MissingPluginException {
      exists = false;
    }
  }
}

enum MotionWord {
  again(['nochmal', 'noch mal', 'noch einmal', 'nochmals']),
  next(['weiter', 'weiterspielen', 'nächste', 'nächstes', 'nächster']),
  done(['fertig', 'zurück', 'aufhören']),
  yes(['ja', 'jawohl', 'ja bitte']),
  no(['nein', 'nö', 'noch nicht']);

  const MotionWord(this.phrases);
  final List<String> phrases;
}

/// Was jemand in einem Bewegungsspiel gesagt hat, z. B. „Nochmal“, „Profi“
/// oder „Geübt zehn“.
class MotionWish<T extends MoveTier> {
  const MotionWish({this.word, this.tier, this.round});

  final MotionWord? word;
  final T? tier;
  final int? round;

  /// Längere Sätze sind Gespräche und keine Befehle.
  static const _maxWords = 4;

  static const _numbers = {
    3: 'drei',
    5: 'fünf',
    10: 'zehn',
    20: 'zwanzig',
    30: 'dreißig',
  };

  /// Wörter, mit denen die Erkennung rechnen soll.
  static List<String> hints(MoveProgress progress) => [
        for (final w in MotionWord.values) ...w.phrases,
        for (final t in progress.tiers) t.label,
        ..._numbers.values,
      ];

  static MotionWish<T>? parse<T extends MoveTier>(String text, List<T> tiers) {
    final words = text
        .toLowerCase()
        .replaceAll('dreissig', 'dreißig')
        .split(RegExp(r'[^a-zäöüß0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty || words.length > _maxWords) return null;
    final all = ' ${words.join(' ')} ';
    bool said(String phrase) => all.contains(' $phrase ');

    final found = [
      for (final w in MotionWord.values)
        if (w.phrases.any(said)) w,
    ];
    final tier = [
      for (final t in tiers)
        if (['', 'e', 'er', 's'].any((x) => said(t.label.toLowerCase() + x))) t,
    ];
    final round = [
      for (final MapEntry(key: n, value: word) in _numbers.entries)
        if (said(word) || said('$n')) n,
    ];
    // Bei Widersprüchen lieber nichts tun als das Falsche.
    if (found.length > 1 || tier.length > 1 || round.length > 1) return null;
    if (found.isEmpty && tier.isEmpty && round.isEmpty) return null;
    if (said('nicht') && !found.contains(MotionWord.no)) return null;
    return MotionWish(
      word: found.firstOrNull,
      tier: tier.firstOrNull,
      round: round.firstOrNull,
    );
  }
}

/// Die Sprachsteuerung der Bewegungsspiele.
class VoiceBar<T extends MoveTier> extends StatelessWidget {
  const VoiceBar({
    super.key,
    required this.progress,
    required this.hint,
    required this.onWish,
    this.active = true,
  });

  final MoveProgress<T> progress;

  /// Was man sagen kann.
  final String hint;

  /// Liefert false, wenn der Wunsch gerade nicht passt.
  final bool Function(MotionWish<T> wish) onWish;
  final bool active;

  @override
  Widget build(BuildContext context) => VoiceListener(
        words: () => MotionWish.hints(progress),
        hint: hint,
        active: active,
        onText: (text) {
          final wish = MotionWish.parse<T>(text, progress.tiers);
          return wish != null && onWish(wish);
        },
      );
}

/// Hört zu, solange die Seite vorn ist und [active] gilt, und zeigt das mit
/// einem Mikrofon an. Ein Tipp darauf schaltet das Zuhören aus und an.
class VoiceListener extends StatefulWidget {
  const VoiceListener({
    super.key,
    required this.words,
    required this.hint,
    required this.onText,
    this.active = true,
    this.muted = false,
    this.patience = const Duration(minutes: 3),
  });

  /// Wörter, mit denen die Erkennung rechnen soll.
  final List<String> Function() words;

  /// Was man sagen kann.
  final String hint;

  /// Bekommt jeden fertigen Satz. Liefert false, wenn er kein passender
  /// Befehl ist.
  final bool Function(String text) onText;
  final bool active;

  /// Hört weg, ohne das Mikrofon auszuschalten.
  final bool muted;

  /// Nach so langer Zeit ohne Befehl geht das Mikrofon von allein aus.
  final Duration patience;

  @override
  State<VoiceListener> createState() => _VoiceListenerState();
}

class _VoiceListenerState extends State<VoiceListener>
    with WidgetsBindingObserver {
  /// So lange muss ein Satz unverändert sein, dann gilt er.
  static const _settle = Duration(milliseconds: 500);

  /// Beim Seitenwechsel startet die neue Leiste, bevor die alte aufhört; nur
  /// die zuletzt gestartete darf das Mikrofon ausschalten.
  static Object? _owner;

  final _ear = VoiceEar.instance;
  StreamSubscription<String>? _texts;
  Timer? _settled;
  Timer? _tired;
  VoiceProblem? _problem;
  bool _on = true;
  bool _awake = true;
  bool _wanted = false;
  bool _listening = false;
  String _heard = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(VoiceListener old) {
    super.didUpdateWidget(old);
    if (old.muted != widget.muted && _listening) {
      _heard = '';
      _settled?.cancel();
      _ear.mute(widget.muted);
    }
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Bei „inactive“ weiterhören: So ist es auch bei der Erlaubnis-Frage.
    if (state == AppLifecycleState.paused) _awake = false;
    if (state == AppLifecycleState.resumed) _awake = true;
    setState(_sync);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wanted = false;
    _stop();
    super.dispose();
  }

  void _sync() {
    final front = ModalRoute.isCurrentOf(context) ?? true;
    final wanted = _on && _awake && widget.active && front && _ear.exists;
    if (wanted == _wanted) return;
    _wanted = wanted;
    wanted ? _start() : _stop();
  }

  Future<void> _start() async {
    _owner = this;
    _heard = '';
    final problem = await _ear.start(widget.words());
    if (!mounted || !_wanted || _owner != this) return;
    setState(() {
      _problem = problem;
      _listening = problem == null;
    });
    if (problem != null) return;
    if (widget.muted) _ear.mute(true);
    _texts?.cancel();
    _texts = _ear.texts.listen(_onText, onError: _onError);
    _tired?.cancel();
    _tired = Timer(widget.patience, _toggle);
  }

  void _stop() {
    _texts?.cancel();
    _texts = null;
    _settled?.cancel();
    _tired?.cancel();
    _listening = false;
    if (_owner != this) return;
    _owner = null;
    _ear.stop();
  }

  void _toggle() => setState(() {
        _on = !_on;
        _sync();
      });

  /// Nach einem Besuch in den Einstellungen geht es von allein wieder los.
  void _onError(Object error) {
    debugPrint('Spracherkennung: $error');
    setState(() {
      _stop();
      _problem = VoiceProblem.missing;
    });
  }

  void _onText(String text) {
    if (widget.muted) return;
    setState(() => _heard = text);
    _settled?.cancel();
    _settled = Timer(_settle, () {
      if (!widget.onText(text) || !mounted) return;
      _tired?.cancel();
      _tired = Timer(widget.patience, _toggle);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ear.exists) return const SizedBox();
    final text = _problem?.text ??
        (!_listening
            ? _on
                ? ''
                : 'Tippe auf das Mikrofon, um zu sprechen.'
            : _heard.isEmpty
                ? widget.hint
                : 'Gehört: „$_heard“');
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: _on ? 'Mikrofon ausschalten' : 'Mikrofon einschalten',
          iconSize: 34,
          color: _listening ? const Color(0xFF69F0AE) : Colors.white54,
          onPressed: _toggle,
          icon: Icon(_listening ? Icons.mic_rounded : Icons.mic_off_rounded),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: _problem == null ? 20 : 15,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
