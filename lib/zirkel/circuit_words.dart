/// Sprachbefehle beim Training.
enum CircuitWord {
  next(['weiter', 'los', 'start', 'nächste', 'nächster', 'nächstes']),
  done(['fertig', 'geschafft']),
  pause(['pause', 'stopp', 'stop', 'warte', 'halt', 'moment']),
  skip(['überspringen', 'überspring', 'auslassen']),
  again(['nochmal', 'noch mal', 'noch einmal', 'nochmals']),
  easier(['leichter', 'einfacher', 'zu schwer']),
  explain(['erklären', 'erkläre', 'erklär', 'wie geht das', 'hilfe']),
  quit(['beenden', 'beende', 'aufhören']);

  const CircuitWord(this.phrases);
  final List<String> phrases;

  /// Wörter, mit denen die Erkennung rechnen soll.
  static final hints = [for (final w in values) ...w.phrases];

  /// Längere Sätze sind Gespräche und keine Befehle, bei Widersprüchen
  /// passiert lieber nichts.
  static CircuitWord? parse(String text) {
    final words = text
        .toLowerCase()
        .split(RegExp(r'[^a-zäöüß]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty || words.length > 4 || words.contains('nicht')) {
      return null;
    }
    final all = ' ${words.join(' ')} ';
    final found = [
      for (final w in values)
        if (w.phrases.any((p) => all.contains(' $p '))) w,
    ];
    return found.length == 1 ? found.single : null;
  }
}
