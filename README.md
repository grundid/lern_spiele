# Lernspiele

Eine Sammlung von Lern- und Knobelspielen für Kinder (Flutter, iOS & Android,
ausgelegt für das iPad im Querformat). Jedes Kind meldet sich mit seinem
Profil an und wählt dann im Hauptmenü ein Spiel; jedes Spiel hat eigene Level
und speichert den Fortschritt lokal pro Profil.
Die Sammlung wird nach und nach um weitere Spiele erweitert.

## Spielerprofile

- Beim Start erscheint „Wer spielt?“: jedes Kind hat ein Profil mit Name,
  Tierbild und einem geheimen Muster (3×3 Punkte, mindestens 4 verbunden).
- Ein Tipp aufs Profil fragt das Muster ab; danach öffnet sich das Hauptmenü
  mit den Spielständen dieses Kindes. Oben links: „Spieler wechseln“.
- Beim ersten Start legt ein Erwachsener ein **Eltern-Muster** fest. Nur damit
  lassen sich Profile anlegen und löschen und vergessene Muster neu setzen
  (Knopf „Eltern“ auf der Profilauswahl).
- Der Profilname steht beim Nachspuren schon unter „Mein Name“.
- Musik und Ton gelten für alle Profile. Spielstände aus der Zeit vor den
  Profilen werden beim ersten Start gelöscht.

## Spiele

| Spiel | Worum es geht | Level |
|---|---|---|
| **Sternenflug** | Einmaleins: mit dem Raumschiff durch den Ring mit der richtigen Lösung fliegen | 10 Reihen + Fehler-Training |
| **Wortsuche** | Wörter in einem Buchstabenfeld finden | 12 Level, 10×10 bis 20×20 |
| **TierDoku** | Logikrätsel: in jeder Zeile, Spalte und Farbregion genau ein Tier, keine zwei Tiere berühren sich | 15 Level, 5×5 bis 8×8 |
| **Farbenlabor** | Farben umgießen, bis jedes Glas nur eine Farbe enthält | 20 Level |
| **Schiebepuzzle** | Zahlen ordnen (3×3 bis zum Hunderterbrett) oder Bilder aus Deutschland zusammensetzen | 8 Zahlen-Größen, 15 Bilder |
| **Mengenmagnet** | Zwei Kugelmengen zur Zielsumme zusammenführen | 10 Level, Summen 3 bis 17 |
| **Buchstabensuche** | Einen Buchstaben groß und klein in einem Buchstabenfeld finden | 29 Level: A–Z, Ä, Ö, Ü |
| **Nachspuren** | Gepunktete Buchstaben mit Finger oder Stift nachzeichnen | 29 Level: A–Z, Ä, Ö, Ü, dazu „Mein Name“ |
| **Zahlenjagd** | Von 0 aus mit Plus-Sprüngen über die Hundertertafel zur Zielzahl | 9 Grundübungen + Masterlevel |
| **Rechentresor** | Schriftlich addieren: Zahlenräder unter jeder Spalte auf die Summe drehen | 8 Level + Masterlevel |
| **Blitzrechnen** | Kleines und großes Einmaleins im Schnelldurchlauf mit vier Antworten, auf Zeit | je 5 Level + Masterlevel |
| **Puck-Duell** | Zu zweit mit zwei Geräten: vor der Kamera auf den Puck springen und ihn zurückspielen (nur iPad und iPhone) | 3 Stufen, bis 3, 5 oder 10 Punkte |
| **Zirkeltraining** | Eigene Trainingspläne aus 10 Übungen ohne Geräte zusammenstellen und mit Sprachführung trainieren | 3 fertige Pläne, eigene Pläne |

Gemeinsam für alle Spiele: Hintergrundmusik und Soundeffekte (abschaltbar),
Vorlesen per Sprachausgabe, Sterne als Belohnung.

### Sternenflug (1×1)

- **Level 1–10:** je eine Reihe des kleinen 1×1 (Level n = n×1 … n×10).
  3 × 5 und 5 × 3 zählen als *eine* Aufgabe und werden abwechselnd gestellt.
- Ein Level ist geschafft, wenn jede der 10 Aufgaben **3-mal richtig** gelöst
  wurde. Eine falsche Antwort zieht einen Punkt ab, die Aufgabe kommt kurz
  danach noch einmal.
- Sterne: 0 Fehler = 3 Sterne, bis 3 Fehler = 2 Sterne, sonst 1 Stern.
- **Fehlergedächtnis:** falsch gelöste Aufgaben werden in spätere Level
  eingestreut, außerdem gibt es ein eigenes Fehler-Training.
- **Steuerung:** linke/rechte Bildschirmhälfte tippen bzw. halten
  (im Simulator auch ← →). Mit dem Boost-Knopf fliegt man schneller zur
  gewählten Lösung. Die Aufgabe wird vorgelesen.

### Wortsuche

Wörter liegen waagerecht und senkrecht, in späteren Leveln auch diagonal. Ein
Tipp-Knopf erscheint erst nach einer Minute erfolgloser Suche.

### TierDoku

Zu Beginn wählt man sein Lieblingstier. Alle Rätsel sind vorberechnet und
ohne Raten logisch lösbar.

### Farbenlabor

Gießen ist nur auf die gleiche Farbe oder in ein leeres Glas möglich. Es gibt
Rückgängig und ein Zusatzglas als Hilfe.

### Schiebepuzzle

- **Zahlen:** alle Größen von 3×3 bis 10×10 sind sofort freigeschaltet.
- **Bilder:** 15 Landschafts- und Stadtbilder aus Deutschland, die nach und
  nach freigeschaltet werden. Bildnachweise stehen in der App und in
  `design/BILDNACHWEISE.md`.

### Mengenmagnet

- Kugelmengen (wie Moleküle, in Fünfergruppen) treiben langsam durchs Feld.
  Gleiche Mengen haben immer die gleiche Farbe.
- Hält man eine Menge fest, wird sie magnetisch: Sie zieht eine Menge an,
  die zusammen die Zielsumme ergibt, und stößt alle anderen ab. Der Magnet
  wird mit jedem Level schwächer.
- Passende Mengen verschmelzen zur Form der Summe (3 + 4 sieht danach aus
  wie die 7); die App liest „3 und 4 sind 7“ vor.
- Neue Mengen kommen langsam von oben. Läuft das Feld voll, endet das Spiel.
- Zielsummen 3, 5, 7, 10, 11, 12, 13, 14, 15, 17 mit 20 bis 100 Paaren pro
  Level; alle Level sind von Anfang an offen.

### Buchstabensuche

- Ein Level pro Buchstabe (A–Z, Ä, Ö, Ü), alle von Anfang an offen.
- Im 8×8-Feld stecken je 6 große und 6 kleine Exemplare des Buchstabens.
  Ablenkung sind vor allem ähnlich aussehende Buchstaben (b/d/p/q, n/m/u …);
  großes I und kleines l kommen nie zusammen vor, weil sie sich leicht
  verwechseln lassen.
- Gefundene Großbuchstaben werden orange, Kleinbuchstaben blau markiert.
  Beim ersten großen und ersten kleinen Fund sagt die App „großes Be“ bzw.
  „kleines Be“, bei einem Fehler z. B. „Das ist ein kleines De“.
- Sterne nach Fehlern: bis 1 Fehler drei, bis 4 Fehler zwei Sterne.
- Schrift: [Grundschrift von Christian Urff](https://urff.app/grundschrift/)
  (CC BY 3.0, `assets/fonts/`). Die Namensnennung steht unten in der
  Buchstabenauswahl.

### Nachspuren

- Pro Buchstabe erst den großen, dann den kleinen Buchstaben je viermal
  nachspuren (Blatt mit 2 × 2 Feldern) – mit dem Finger oder dem Apple
  Pencil. Sobald ein Stift benutzt wird, zählen Finger nicht mehr
  (Handballen auf dem Display).
- Jedes Feld wird für sich geprüft und bekommt ein grünes Häkchen, sobald
  es geschafft ist.
- Sind alle vier Felder geschafft, wird der schönste Buchstabe gekürt:
  goldener Rahmen, Pokal und die Ansage „Am schönsten ist der Buchstabe
  oben links“. Bewertet wird, wie vollständig und genau er nachgespurt ist
  und wie wenig die Linie um die Mittellinie wackelt; ein gleichmäßiger
  kleiner Versatz zählt dabei nicht.
- 16 Stiftfarben zur Auswahl; die gewählte Farbe bleibt gespeichert.
- **Mein Name:** Die breite Karte am Ende der Übersicht fragt einmal nach dem
  Namen (nur Buchstaben inkl. Umlaute und ß, höchstens 12 Zeichen) und
  speichert ihn für spätere Spiele; über den Stift lässt er sich ändern.
  Der Name steht zweimal untereinander auf dem Blatt, jeder Buchstabe wird
  für sich geprüft. Am Ende wird die schönere Zeile gekürt. Dieses Level
  vergibt keine Sterne.
- Auf einem Blatt mit Lineatur liegt der Buchstabe als helle Spur
  (Grundschrift Regular), darüber die Punkte mit dickem Anfangspunkt
  (Grundschrift Punkt).
- Geprüft wird an der Mittellinie der Spur: Seitlich darf die Linie etwas
  danebenliegen, aber kein Stück darf fehlen (z. B. der Querstrich beim A,
  i-Punkt, Umlautpunkte). Ist zu viel neben der Spur gekritzelt, heißt es
  „noch einmal“.
- Zusätzlich muss jedes Strichende erreicht werden. So zählen auch kurze
  Striche wie der Querstrich beim f oder F und der Schwanz beim Q, die
  sonst schon durch die Toleranz des Nachbarstrichs „abgedeckt“ wären.
- Der erste Strich in jedem Feld muss beim dicken Anfangspunkt beginnen.
  Sonst wird nichts gezeichnet, der Punkt leuchtet kurz orange auf und es
  heißt „Fang beim dicken Punkt an!“. Den Anfangspunkt erkennt das Spiel
  selbst: Er ist im Schnitt „Punkt“ immer der größte Fleck. Danach werden
  Reihenfolge und Richtung der Striche nicht geprüft.
- Sterne nach der durchschnittlichen Genauigkeit aller acht Buchstaben
  (Anteil der Linie auf der Spur).

### Zahlenjagd

- Auf der Hundertertafel (1–100, links daneben das Startfeld 0) ist eine
  Zielzahl gelb markiert. Angezeigt wird eine Zahl (höchstens 19), die man
  zur aktuellen Zahl addiert; das Ergebnis tippt man auf der Tafel an.
  Alle bisher erreichten Zahlen bleiben grün markiert, die Zahlen dazwischen
  hellgrün; die aktuelle Zahl ist dunkel umrandet.
- Die Zahlen einer Runde ergeben zusammen genau die Zielzahl. Jedes Level hat
  drei Zielzahlen, der Masterlevel fünf.
- Level 1–7: immer dieselbe Zahl (+2, +3, +4, +5, +10, +9, +11), mit Tipps
  zum Weg auf der Tafel bei +10, +9 und +11. Level 8: gemischt +1 bis +9,
  Level 9: gemischt +10 bis +19. Master: Zielzahl (40–100) und Zahlen
  (1–19) gewürfelt.
- Ein falscher Tipp färbt das Feld kurz rot; nach zwei Fehlern bei derselben
  Aufgabe leuchtet das richtige Feld grün.
- Das Spiel läuft auf Zeit: Unter der Tafel läuft pro Aufgabe ein
  Timer-Strahl ab, in den Übungsleveln 10 Sekunden, im Masterlevel 5
  Sekunden. Ist die Zeit um, ist das Level verloren („Die Zeit ist um!“,
  Nochmal oder Zur Übersicht).
- Keine Sprachausgabe in diesem Spiel, nur Soundeffekte und Musik.
- Sterne nach Fehlern: 0 = 3 Sterne, bis 2 = 2 Sterne, sonst 1 Stern.

### Rechentresor

- Schriftliches Addieren auf kariertem Papier: Die Zahlen stehen
  rechtsbündig untereinander, darüber die Stellenwerte (E, Z, H, T).
- Unter jeder Spalte sitzt ein Zahlenrad wie beim iOS-Date-Picker (0–19 bei
  zwei Zahlen, 0–29 bei drei). Drehbar ist nur das Rad der aktiven Spalte,
  angefangen bei den Einern; die Spalte ist gelb hinterlegt.
- Bleibt das Rad auf der Spaltensumme (samt Übertrag) stehen, klickt es wie
  ein Tresor: Die Einerziffer wandert nach unten ins Ergebnis, die
  Zehnerziffer als kleiner Übertrag in die nächste Spalte. In der letzten
  Spalte kommen beide Ziffern ins Ergebnis.
- Bleibt das Rad auf einer falschen Zahl stehen, passiert nichts: kein
  Fehlerton, kein Rot, keine Hilfe. Das Rad bleibt beim Drehen orange; das
  Kind merkt am Klick, wann die Summe stimmt.
- Die Ziffern im Ergebnis und beim Übertrag erscheinen erst, wenn sie nach
  dem Klick dorthin geflogen sind.
- Level: 1 zweistellig ohne Übertrag, 2 zweistellig mit Übertrag,
  3 dreistellig ohne, 4 dreistellig mit, 5 vierstellig, 6–8 drei Zahlen
  (zwei-, drei-, vierstellig). Master: zwei oder drei Zahlen, drei- bis
  vierstellig, auch verschieden lang. Zehn Aufgaben pro Level, im Master
  zwanzig; links zeigt ein Balken, wie viele Tresore schon geknackt sind.
  Kein Zeitlimit.
- Fehler werden nicht gezählt: Ein geschafftes Level gibt drei Sterne.

### Blitzrechnen

- Zwei Abschnitte mit je 100 Aufgaben: kleines Einmaleins (1–10 × 1–10)
  und großes Einmaleins (11–20 × 1–10, Faktoren in zufälliger Reihenfolge).
- Groß steht die Aufgabe, darunter läuft pro Aufgabe ein Timer-Strahl ab;
  vier Antwortknöpfe, davon drei typische Verwechslungen (Nachbarn aus der
  Reihe, vertauschte Ziffern, um 10 daneben).
- Zeit pro Aufgabe – kleines Einmaleins: 10, 8, 6, 5, 4 s, Master 3 s;
  großes Einmaleins: 15, 12, 10, 8, 6 s, Master 5 s.
- Falsch getippt oder Zeit abgelaufen: Die Lösung wird kurz gezeigt, die
  Aufgabe kommt vier Aufgaben später wieder. Das Level ist geschafft, wenn
  alle 100 Aufgaben einmal richtig beantwortet sind (Zähler „37 / 100“);
  verlieren kann man nicht.
- Sterne nach Fehlern (auch abgelaufene Zeit): 0 = 3 Sterne, bis 5 = 2
  Sterne, sonst 1 Stern.

### Puck-Duell

- Zwei Geräte im selben WLAN: Ein Kind wählt die Punktzahl und zeigt einen
  QR-Code, das andere tippt auf „Mitspielen“ und scannt ihn. Die Geräte
  verbinden sich direkt, ohne Internet (`lib/duell/`, auch für weitere
  Spiele zu zweit gedacht).
- Jedes Kind sieht sich wie im Spiegel und den Puck auf sich zukommen.
  Landet es rechtzeitig auf ihm, prallt er ab: je höher der Sprung, desto
  schneller. Ein ausgestreckter Arm lenkt ihn nach links oder rechts.
- Verpasst: Der Puck prallt an die Bande, Punkt für das andere Kind. Zu früh
  gelandet: Er bleibt vor den Füßen liegen und startet beim nächsten Sprung
  langsam.
- Jedes Kind wählt seine eigene Stufe (Tempo, Genauigkeit, Zielkreis).
- Das Gerät, auf das der Puck zufliegt, entscheidet allein über Treffer oder
  Fehler. Verzögerungen im WLAN stören deshalb nicht.

### Zirkeltraining

- Ein Plan hat bis zu 20 Übungen mit Anzahl oder Sekunden, 1 bis 5 Runden und
  eine feste Pause nach jeder Übung. Jede Übung wird von einer gezeichneten
  Figur vorgemacht (`lib/zirkel/figure.dart`).
- Eigene Pläne lassen sich per QR-Code auf ein anderes Gerät übertragen. Wird
  ein bekannter Plan noch einmal gescannt, ersetzt er den alten.
- Beim Training sagt die Stimme alles an. Auf iPad und iPhone geht es per
  Sprache weiter: „Weiter“, „Fertig“, „Pause“, „Nochmal“, „Leichter“,
  „Erklären“, „Überspringen“, „Beenden“; alles gibt es auch als Knopf.
  Solange die App spricht, hört sie weg. Die Kamera wird nicht gebraucht.
- Das Protokoll zeigt einen Wochenkalender, Rekorde und alle Trainings. Sterne
  gibt es fürs Mitmachen: je Übung nach 1, 5 und 15 Trainings.

## Starten

```bash
flutter pub get
flutter run      # z. B. im laufenden iPad-Simulator
flutter test     # Logik- und Widget-Tests
```

## Aufbau

| Ordner | Inhalt |
|---|---|
| `lib/screens/` | Hauptmenü sowie Level- und Spielbildschirm des Sternenflugs |
| `lib/logic/`, `lib/game/` | Sternenflug: Aufgaben, Level, Fortschritt, Flug und Grafik |
| `lib/wordsearch/` | Wortsuche |
| `lib/tierdoku/` | TierDoku |
| `lib/farbenlabor/` | Farbenlabor |
| `lib/schiebepuzzle/` | Schiebepuzzle |
| `lib/mengenmagnet/` | Mengenmagnet |
| `lib/buchstaben/` | Buchstabensuche (und gemeinsame Buchstabenauswahl) |
| `lib/nachspuren/` | Nachspuren |
| `lib/zahlenjagd/` | Zahlenjagd |
| `lib/rechentresor/` | Rechentresor |
| `lib/blitzrechnen/` | Blitzrechnen |
| `lib/bewegung/` | Grundlage der Bewegungsspiele: Kamera, Körperpunkte, Sprünge, Sprachsteuerung |
| `lib/puck/` | Puck-Duell |
| `lib/zirkel/` | Zirkeltraining |
| `lib/duell/` | Verbindung zweier Geräte im WLAN |
| `lib/profile/` | Spielerprofile, Mustercode, Eltern-Bereich, Spielstände pro Profil |
| `lib/audio/` | Musik, Soundeffekte und Sprachausgabe |
| `lib/widgets/` | gemeinsame Bedienelemente |
| `assets/` | Sounds, Musik, Bilder, Schrift |
| `tool/` | Skripte zum Erzeugen von Sounds, Musik, Rätseln und Puzzlebildern |

Ein neues Spiel bekommt einen eigenen Ordner unter `lib/` und einen Eintrag
in der Spieleliste von `lib/screens/main_menu_screen.dart`.

## Ideen für später

Weitere Spiele, großes 1×1 (bis 20×20), mehrere Spielerprofile.
