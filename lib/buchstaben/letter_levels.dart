import 'package:flutter/widgets.dart';

/// Schriftfamilie der Grundschrift („Grundschrift von Christian Urff“,
/// CC BY 3.0, siehe assets/fonts/).
const grundschrift = 'Grundschrift';

/// Namensnennung, die die Lizenz der Schrift verlangt.
const grundschriftCredit =
    'Schrift: Grundschrift von Christian Urff (CC BY 3.0)';

/// Textstil in Grundschrift.
TextStyle grundschriftStyle({required double fontSize, Color? color}) =>
    TextStyle(
      fontFamily: grundschrift,
      fontSize: fontSize,
      height: 1.0,
      color: color,
    );

/// Buchstaben in Grundschrift, auf einer gemeinsamen Grundlinie in einem
/// Kasten der Höhe [box] (wie auf einer Schreiblinie). Großbuchstaben und
/// Unterlängen (g, p, y …) liegen zusammen mittig im Kasten.
class GrundLetter extends StatelessWidget {
  const GrundLetter(
    this.text, {
    super.key,
    required this.box,
    required this.fontSize,
    this.color,
    this.span,
  });

  final String text;
  final double box;
  final double fontSize;
  final Color? color;

  /// Statt [text]: mehrfarbiger Text (Stil wird ergänzt).
  final InlineSpan? span;

  /// Oberkante der Großbuchstaben 0,81 em, Unterlänge etwa 0,25 em:
  /// die Mitte dazwischen liegt 0,28 em über der Grundlinie.
  static const _center = 0.28;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: box,
      child: Align(
        alignment: Alignment.topCenter,
        child: Baseline(
          baseline: box / 2 + fontSize * _center,
          baselineType: TextBaseline.alphabetic,
          child: Text.rich(
            span ?? TextSpan(text: text),
            style: grundschriftStyle(fontSize: fontSize, color: color),
          ),
        ),
      ),
    );
  }
}

/// Ein Level der Buchstabensuche: ein Buchstabe, der groß und klein im Feld
/// gefunden werden muss.
class LetterLevel {
  const LetterLevel({
    required this.number,
    required this.upper,
    required this.lower,
    required this.name,
  });

  final int number;
  final String upper;
  final String lower;

  /// Gesprochener Name des Buchstabens („Be“, „Ell“ …).
  final String name;
}

/// Gesprochene Namen der Buchstaben (für die Sprachausgabe).
const letterNames = {
  'a': 'A', 'b': 'Be', 'c': 'Ze', 'd': 'De', 'e': 'E', 'f': 'Eff', //
  'g': 'Ge', 'h': 'Ha', 'i': 'I', 'j': 'Jott', 'k': 'Ka', 'l': 'Ell',
  'm': 'Emm', 'n': 'Enn', 'o': 'O', 'p': 'Pe', 'q': 'Ku', 'r': 'Err',
  's': 'Ess', 't': 'Te', 'u': 'U', 'v': 'Fau', 'w': 'We', 'x': 'Ix',
  'y': 'Ypsilon', 'z': 'Zett', 'ä': 'Ä', 'ö': 'Ö', 'ü': 'Ü',
};

/// Alle Buchstaben, die im Feld vorkommen können (klein).
const alphabet = 'abcdefghijklmnopqrstuvwxyzäöü';

/// Ein Level pro Buchstabe: A–Z, dann Ä, Ö, Ü.
final letterLevels = [
  for (var i = 0; i < alphabet.length; i++)
    LetterLevel(
      number: i + 1,
      upper: alphabet[i].toUpperCase(),
      lower: alphabet[i],
      name: letterNames[alphabet[i]]!,
    ),
];

/// Buchstaben, die dem gesuchten ähnlich sehen. Sie kommen im Feld gehäuft
/// vor, damit genaues Hinschauen geübt wird.
const lookAlikes = {
  'a': 'odeäq', 'b': 'dpqh', 'c': 'eoa', 'd': 'bqpa', 'e': 'coa', //
  'f': 'tk', 'g': 'qyp', 'h': 'nbk', 'i': 'jtr', 'j': 'igy', 'k': 'hxt',
  'l': 'tkf', 'm': 'nwu', 'n': 'muhr', 'o': 'aceöq', 'p': 'qbdg',
  'q': 'pgda', 'r': 'nvt', 's': 'zc', 't': 'flj', 'u': 'nvüw', 'v': 'wyu',
  'w': 'mvu', 'x': 'kyz', 'y': 'vgx', 'z': 'sxn', 'ä': 'aöü', 'ö': 'oäü',
  'ü': 'uäö',
  'A': 'HVÄR', 'B': 'PRDE', 'C': 'GOQ', 'D': 'OPB', 'E': 'FBL',
  'F': 'EPT', 'G': 'COQ', 'H': 'NAK', 'I': 'TJH', 'J': 'TU', 'K': 'XRH',
  'L': 'TEJ', 'M': 'NWH', 'N': 'MHZ', 'O': 'QDCÖ', 'P': 'RBF',
  'Q': 'OGÖ', 'R': 'PBK', 'S': 'ZG', 'T': 'IFJ', 'U': 'VÜJ', 'V': 'UWY',
  'W': 'MVN', 'X': 'KYZ', 'Y': 'VXT', 'Z': 'SNX', 'Ä': 'AÖÜ', 'Ö': 'OÄÜ',
  'Ü': 'UÄÖ',
};

/// Buchstaben, die dem gesuchten zum Verwechseln ähnlich sehen und deshalb
/// nicht als Ablenkung vorkommen dürfen.
const sameShape = {
  'i': 'l', // großes I ≈ kleines l
  'l': 'I',
};
