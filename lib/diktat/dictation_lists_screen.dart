import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../widgets/audio_toggles.dart';
import 'dictation_game_screen.dart';
import 'dictation_share_screens.dart';
import 'dictation_store.dart';

const dictationBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF14425C), Color(0xFF2F7F86)],
);

/// Heftpapier, Tinte und die Schulschrift.
const paperColor = Color(0xFFFFFBEF);
const inkColor = Color(0xFF1F3A5F);
const schoolFont = 'Grundschrift';

/// Bild für die Karte im Menü: ein Heft mit einem angefangenen Wort.
class DictationArt extends StatelessWidget {
  const DictationArt({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final u = c.maxWidth / 100;
      return ColoredBox(
        color: paperColor,
        child: Padding(
          padding: EdgeInsets.all(u * 8),
          child: FittedBox(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.record_voice_over_rounded,
                    size: u * 36, color: const Color(0xFFEF6C00)),
                Container(
                  width: u * 80,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                          color: const Color(0xFF90CAF9), width: u * 2),
                    ),
                  ),
                  child: Text(
                    'Hund',
                    style: TextStyle(
                      fontFamily: schoolFont,
                      fontSize: u * 36,
                      height: 1.15,
                      color: inkColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// Alle Wörterlisten, die neuesten zuerst.
class DictationListsScreen extends StatelessWidget {
  const DictationListsScreen({
    super.key,
    required this.store,
    required this.sound,
  });

  final DictationStore store;
  final SoundService sound;

  Future<void> _edit(BuildContext context, [DictationList? list]) async {
    final navigator = Navigator.of(context);
    final words = await navigator.push<List<String>>(MaterialPageRoute(
      builder: (_) => DictationEditScreen(
        initial: [for (final w in list?.words ?? const []) w.text],
      ),
    ));
    if (words == null) return;
    if (list == null) {
      store.add(words);
    } else {
      store.setWords(list, words);
    }
  }

  Future<void> _delete(BuildContext context, DictationList list) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Liste löschen?'),
        content: Text(
          'Die Liste vom ${dictationDate(list.created).split(', ').last} mit '
          '${wordCount(list.words.length)} und ihr Lernstand werden gelöscht.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Behalten'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok == true) store.remove(list);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: dictationBackground),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) =>
                  _layout(context, min(c.maxWidth, c.maxHeight) / 100),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, double unit) {
    final lists = store.lists;
    // Auf dem iPhone sind Texte im Verhältnis größer.
    final t = max(unit, 5.2);
    return Padding(
      padding: EdgeInsets.all(unit * 3),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Zurück zu den Spielen',
                iconSize: t * 6,
                color: Colors.white70,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Diktat',
                    style: TextStyle(
                      fontSize: t * 7.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              AudioToggles(sound: sound, size: t * 6),
            ],
          ),
          SizedBox(height: unit * 2),
          Wrap(
            spacing: t * 3,
            runSpacing: t * 1.5,
            alignment: WrapAlignment.center,
            children: [
              _action(t, 'Neue Wörter', Icons.add_rounded,
                  const Color(0xFFFFB74D), () => _edit(context)),
              _action(
                t,
                'Liste scannen',
                Icons.qr_code_scanner_rounded,
                const Color(0xFFB0D4DE),
                () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => DictationScanScreen(store: store),
                )),
              ),
            ],
          ),
          SizedBox(height: unit * 3),
          Expanded(
            child: lists.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      child: Text(
                        'Gib die Wörter ein, die du üben möchtest.\n'
                        'Dann werden sie dir diktiert.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: schoolFont,
                          fontSize: t * 5,
                          height: 1.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    children: [
                      for (final list in lists) _card(context, list, t),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _action(double t, String label, IconData icon, Color color,
          VoidCallback onTap) =>
      FilledButton.icon(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: inkColor,
          padding: EdgeInsets.symmetric(horizontal: t * 4, vertical: t * 2),
        ),
        icon: Icon(icon, size: t * 5.5),
        label: Text(
          label,
          style: TextStyle(fontSize: t * 3.8, fontWeight: FontWeight.w800),
        ),
      );

  Widget _card(BuildContext context, DictationList list, double t) {
    final done = list.doneCount;
    final total = list.words.length;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t * 120),
        child: Card(
          color: paperColor,
          margin: EdgeInsets.only(bottom: t * 2.5),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => DictationGameScreen(
                list: list,
                store: store,
                sound: sound,
              ),
            )),
            child: Padding(
              padding: EdgeInsets.fromLTRB(t * 4, t * 2, t * 1, t * 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          dictationDate(list.created),
                          style: TextStyle(
                            fontFamily: schoolFont,
                            fontSize: t * 4.6,
                            color: inkColor,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Liste teilen',
                        iconSize: t * 4.5,
                        color: Colors.blueGrey,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DictationShareScreen(list: list),
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_2_rounded),
                      ),
                      IconButton(
                        tooltip: 'Wörter ändern',
                        iconSize: t * 4.5,
                        color: Colors.blueGrey,
                        onPressed: () => _edit(context, list),
                        icon: const Icon(Icons.edit_rounded),
                      ),
                      IconButton(
                        tooltip: 'Liste löschen',
                        iconSize: t * 4.5,
                        color: Colors.blueGrey,
                        onPressed: () => _delete(context, list),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(right: t * 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          list.words.map((w) => w.text).join(', '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: schoolFont,
                            fontSize: t * 3.8,
                            height: 1.3,
                            color: Colors.blueGrey.shade700,
                          ),
                        ),
                        SizedBox(height: t * 1.5),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(t),
                                child: LinearProgressIndicator(
                                  value: total == 0 ? 0 : done / total,
                                  minHeight: t * 2,
                                  backgroundColor: const Color(0xFFDDE6EA),
                                  color: const Color(0xFF66BB6A),
                                ),
                              ),
                            ),
                            SizedBox(width: t * 2),
                            if (list.finished)
                              Icon(Icons.star_rounded,
                                  size: t * 5, color: Colors.amber.shade700),
                            Text(
                              list.finished ? 'Geschafft!' : '$done von $total',
                              style: TextStyle(
                                fontSize: t * 3.2,
                                fontWeight: FontWeight.bold,
                                color: inkColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String wordCount(int n) => n == 1 ? '1 Wort' : '$n Wörter';

/// Wörter eingeben oder ändern. Liefert die Wörter oder null.
class DictationEditScreen extends StatefulWidget {
  const DictationEditScreen({super.key, this.initial = const []});

  final List<String> initial;

  @override
  State<DictationEditScreen> createState() => _DictationEditScreenState();
}

class _DictationEditScreenState extends State<DictationEditScreen> {
  late final _text = TextEditingController(text: widget.initial.join('\n'));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final t = max(size.shortestSide / 100, 5.2);
    final words = parseWords(_text.text);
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
                      tooltip: 'Abbrechen',
                      iconSize: t * 6,
                      color: Colors.white70,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                    Expanded(
                      child: Text(
                        words.isEmpty
                            ? 'Ein Wort pro Zeile'
                            : wordCount(words.length),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: t * 4.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: words.isEmpty
                          ? null
                          : () => Navigator.of(context).pop(words),
                      icon: Icon(Icons.check_rounded, size: t * 4.5),
                      label: Text('Speichern',
                          style: TextStyle(
                              fontSize: t * 3.4, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                SizedBox(height: t * 2),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: t * 120),
                      child: TextField(
                        controller: _text,
                        autofocus: true,
                        expands: true,
                        maxLines: null,
                        // Nichts vorschlagen, nichts verbessern: Die Wörter
                        // bleiben genau so, wie sie eingegeben werden.
                        autocorrect: false,
                        enableSuggestions: false,
                        spellCheckConfiguration:
                            const SpellCheckConfiguration.disabled(),
                        smartDashesType: SmartDashesType.disabled,
                        smartQuotesType: SmartQuotesType.disabled,
                        textCapitalization: TextCapitalization.none,
                        textAlignVertical: TextAlignVertical.top,
                        keyboardType: TextInputType.multiline,
                        cursorColor: inkColor,
                        style: TextStyle(
                          fontFamily: schoolFont,
                          fontSize: t * 6,
                          height: 1.4,
                          color: inkColor,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: paperColor,
                          hintText: 'Hund\nFahrrad\nschwimmen',
                          hintStyle: TextStyle(
                            fontFamily: schoolFont,
                            fontSize: t * 6,
                            height: 1.4,
                            color: Colors.blueGrey.shade200,
                          ),
                          contentPadding: EdgeInsets.all(t * 4),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(t * 3),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
