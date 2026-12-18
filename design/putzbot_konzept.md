# Putzbot – Spielkonzept

Lebendes Dokument: Hier halten wir fest, was Putzbot werden soll. Es wird mit
dem Spiel weiterentwickelt.

## Idee

Ein kleiner Roboter auf Rollschuhen räumt einen Park auf. Auf dem Rücken trägt
er einen Staubsauger, in den Händen das Saugrohr. Der Spieler programmiert ihn
mit Befehls-Bausteinen und schaut dann zu, wie er das Programm abspielt. Ist
der Park sauber, dreht sich Putzbot zum Spieler, winkt mit dem Saugrohr, und
auf der Wiese wachsen Blumen.

Das Spielfeld ist eine isometrische Insel aus Rasenblöcken auf
unterschiedlichen Höhen, immer aus derselben Perspektive gezeigt.

## Lernziel

Kinder lernen Schritt für Schritt, wie Programmieren funktioniert: von
„ich steuere selbst“ bis „der Roboter entscheidet selbst“. Jede Welt führt
genau ein neues Konzept ein. Das Konzept löst immer ein Problem, an dem die
vorige Welt nicht mehr weiterkommt. So merken die Kinder, *warum* es
Schleifen, Bedingungen oder Prozeduren gibt.

## Zielgruppe

Verschiedene Kinder, keine feste Altersgrenze. Die ersten Welten müssen ohne
Lesen funktionieren (Bilder, Vorlesen, Grundschrift). Spätere Welten dürfen
anspruchsvoller sein. Wir passen das Spiel an, wenn wir sehen, wie Kinder
damit zurechtkommen.

## Aufbau

- **11 Welten** mit je **etwa 5 Leveln**.
- Eine Welt wird nach und nach freigeschaltet, wenn die vorige geschafft ist.
- Pro Level bis zu **3 Sterne** (Stand jetzt, umgesetzt):
  - Jedes Level hat eine kürzeste Musterlösung.
  - 3 Sterne: so kurz wie die Musterlösung.
  - 2 Sterne: im Programm bis zu 2 Befehle mehr, bei der Fernsteuerung bis
    zu 4 Knöpfe mehr.
  - 1 Stern: Park sauber.
  - Idee für später: Sterne für „ohne Hilfe“ oder „beim ersten Versuch“.
- Fortschritt und Sterne werden pro Spielerprofil gespeichert.

## Die Welten

| # | Welt | Neues Konzept | Was der Spieler erlebt |
|---|---|---|---|
| 1 | Fernsteuerung | Befehle, links/rechts | Jeder Knopf wirkt sofort |
| 2 | Erste Programme | Reihenfolge (Sequenz) | Erst planen, dann abspielen |
| 3 | Fehlersuche | Debuggen | Schritt-für-Schritt-Modus, Fehler finden und reparieren |
| 4 | Schleifen | Wiederholung | Lange Müll-Reihen, das Programm hat zu wenig Plätze |
| 5 | Bedingungen | Wenn/dann, solange | Zufällige Felder, der Roboter muss reagieren |
| 6 | Prozeduren | Eigene Bausteine | Einmal bauen, oft benutzen |
| 7 | Funktionen | Parameter | Ein Baustein, verschiedene Längen |
| 8 | Bibliotheken | Bausteine wiederverwenden | Eigene und fertige Bausteine aus einer Sammlung |
| 9 | Sensoren | Sehen, Messen | Der Roboter schaut, was vor ihm liegt |
| 10 | Bilderkennung | Lernen aus Beispielen | Müll sortieren, Roboter trainieren |
| 11 | KI-Agent | Ziele statt Befehle | Der Roboter plant selbst |

> Offen: Welt 9 (Sensoren) und 10 (Bilderkennung) können auch eine Welt
> sein. Dann sind es wieder 10 Welten.

### Welt 1 – Fernsteuerung

- **Konzept:** Ein Befehl ist eine Anweisung, die der Roboter ausführt.
  Links und rechts aus Sicht des Roboters.
- **Mechanik:** Kein Programm. Jeder Knopf wird sofort ausgeführt.
- **Befehle:** Vor, Links, Rechts, Saugen. Hüpfen kommt im letzten Level dazu.
- **Level-Ideen:** gerade Strecke; um eine Ecke; Roboter schaut in eine
  andere Richtung (links/rechts üben); erstes Hüpfen auf einen Block.
- **Lernmoment:** Wenn der Roboter zum Spieler schaut, ist sein „Links“ für
  den Spieler rechts.

### Welt 2 – Erste Programme

- **Konzept:** Ein Programm ist eine Liste von Befehlen, die *nacheinander*
  ausgeführt werden.
- **Mechanik:** Bausteine ins Programmfeld legen, dann Start. Der gerade
  ausgeführte Baustein leuchtet.
- **Level-Ideen:** kurze Wege; Wege mit Höhen (Hüpfen); mehrere Müllstücke;
  Reihenfolge ist wichtig (erst hüpfen, dann drehen).
- **Lernmoment:** Der Roboter macht genau das, was im Programm steht, nicht
  das, was ich meine.

### Welt 3 – Fehlersuche

- **Konzept:** Programme haben Fehler (Bugs), die man finden und reparieren
  kann.
- **Mechanik:**
  - Level starten mit einem *fertigen, fehlerhaften* Programm.
  - Schritt-Knopf: führt nur einen Befehl aus.
  - Programm-Bausteine verschieben, tauschen und löschen.
- **Level-Ideen:** ein Befehl fehlt; ein Befehl zu viel; links statt rechts;
  zwei Befehle vertauscht.
- **Lernmoment:** Fehler sind normal. Man findet sie, indem man Schritt für
  Schritt zuschaut.

### Welt 4 – Schleifen

- **Konzept:** Wiederholungen schreibt man nicht mehrfach hin, man lässt sie
  wiederholen.
- **Mechanik:**
  - Baustein „Wiederhole n×“ umschließt andere Bausteine.
  - Das Programmfeld hat bewusst zu wenig Plätze, sodass man ohne Schleife
    nicht hinkommt.
- **Level-Ideen:** lange gerade Müll-Reihe; Treppe hoch (Hüpfen + Vor
  wiederholen); Quadrat abfahren; Schleife in Schleife.
- **Lernmoment:** Muster erkennen: Was wiederholt sich?

### Welt 5 – Bedingungen

- **Konzept:** Der Roboter kann prüfen, wie die Welt ist, und dann
  entscheiden.
- **Mechanik:**
  - Ab hier sind die Felder **bei jedem Start etwas anders**: Müll liegt
    zufällig, Wege sind unterschiedlich lang. Ein starr abgezähltes Programm
    funktioniert nicht mehr.
  - Bausteine: „Wenn Müll hier, dann …“, „Wenn Weg frei, dann …, sonst …“,
    „Solange Weg frei: …“, „Wiederhole bis Park sauber“.
  - Start mehrmals hintereinander (z. B. 3 Durchläufe mit verschiedenen
    Feldern), erst dann ist das Level geschafft.
- **Level-Ideen:** Reihe mit zufällig verteiltem Müll; Weg unbekannter Länge;
  Hindernisse an zufälligen Stellen; Treppe mit unbekannter Höhe.
- **Lernmoment:** Ein gutes Programm funktioniert nicht nur für *ein* Feld,
  sondern für viele.

### Welt 6 – Prozeduren

- **Konzept:** Eigene Bausteine bauen, die aus mehreren Befehlen bestehen.
- **Mechanik:**
  - Zweites Programmfeld „Mein Baustein“ mit eigenem Namen und Symbol, z. B.
    „Reihe putzen“.
  - Der neue Baustein erscheint in der Befehlsleiste und kann im
    Hauptprogramm benutzt werden.
- **Level-Ideen:** mehrere gleiche Reihen; Wendemanöver als Baustein;
  Hauptprogramm hat nur 4 Plätze.
- **Lernmoment:** Große Aufgaben in kleine Teile zerlegen.

### Welt 7 – Funktionen

- **Konzept:** Bausteine mit Parametern. Ein Baustein, der sich anpassen
  lässt.
- **Mechanik:** Eigene Bausteine bekommen eine Zahl, z. B. „Reihe putzen(5)“,
  „Fahre(3)“. Im Baustein steht die Zahl als Platzhalter.
- **Level-Ideen:** Reihen unterschiedlicher Länge; Spirale (3, 3, 2, 2,
  1 …); Rechtecke in verschiedenen Größen.
- **Lernmoment:** Ein Baustein kann für viele ähnliche Aufgaben passen.
- **Offen:** Rückgabewerte (z. B. „Zähle Müll“) – vielleicht erst in Welt 9.

### Welt 8 – Bibliotheken

- **Konzept:** Gute Bausteine sammelt man und benutzt sie wieder, auch
  Bausteine, die andere gebaut haben.
- **Mechanik:**
  - „Meine Bibliothek“: Eigene Bausteine aus Welt 6 und 7 werden gespeichert
    und lassen sich in neuen Leveln einsetzen.
  - Fertige Pakete schalten sich frei, z. B. „Treppe“, „Spirale“, „Insel
    umrunden“.
  - Man kann in einen fremden Baustein hineinschauen, muss es aber nicht.
- **Level-Ideen:** großes Feld, das sich nur mit Bibliotheks-Bausteinen in
  der Platzgrenze lösen lässt; einen fehlerhaften Bibliotheks-Baustein
  reparieren.
- **Lernmoment:** Man muss nicht alles selbst bauen. Gute Bausteine haben
  einen klaren Namen und tun genau eine Sache.

### Welt 9 – Sensoren

- **Konzept:** Der Roboter misst und sieht seine Umgebung.
- **Mechanik:**
  - Sensor-Bausteine: „Was liegt vor mir?“ (Müll, Blume, Stein, Wasser,
    nichts) und „Wie hoch ist das nächste Feld?“.
  - Neue Feldarten: Blumenbeete (nicht befahren!), Steine, Pfützen.
- **Level-Ideen:** Blumen schonen; nur bestimmten Müll aufheben; selbst
  erkennen, ob man hüpfen muss.
- **Lernmoment:** Erst schauen, dann handeln.

### Welt 10 – Bilderkennung

- **Konzept:** Ein Computer kann lernen, Dinge zu erkennen, wenn man ihm
  Beispiele zeigt. Er kann sich dabei irren.
- **Mechanik:**
  - Verschiedene Müllsorten (Papier, Plastik, Bio, Glas) gehören in
    verschiedene Tonnen.
  - **Trainieren:** Das Kind zeigt dem Roboter Beispielbilder und sagt, was
    es ist. Mit wenigen Beispielen macht der Roboter Fehler, mit mehr und
    abwechslungsreichen Beispielen wird er besser.
  - Der Roboter zeigt an, wie sicher er sich ist (z. B. „Ich glaube, das ist
    Papier – 70 %“).
- **Level-Ideen:** zwei Sorten trennen; schwierige Fälle (zerknülltes
  Papier, nasser Karton); absichtlich einseitige Beispiele, sodass der
  Roboter etwas falsch lernt.
- **Lernmoment:** KI lernt aus Beispielen. Schlechte Beispiele führen zu
  schlechten Entscheidungen.

### Welt 11 – KI-Agent

- **Konzept:** Statt jeden Schritt vorzugeben, gibt man dem Roboter ein
  **Ziel** und **Regeln**. Der Roboter plant den Weg selbst.
- **Mechanik:**
  - Ziel-Bausteine: „Räum den Park auf“, „Sammle zuerst Glas“.
  - Regel-Bausteine: „Tritt nicht auf Blumen“, „Spare Energie“, „Akku nie
    unter 20 %“.
  - Der Roboter zeigt seinen Plan als Pfeile, bevor er losfährt.
  - Mehrere Roboter im Team, die sich die Arbeit aufteilen.
- **Level-Ideen:** Ziel ohne Regel führt zu einem unerwünschten Ergebnis
  (Roboter fährt durchs Blumenbeet); Akku und Ladestation; zwei Roboter auf
  einem großen Feld.
- **Lernmoment:** Eine KI tut, was man ihr als Ziel gibt, nicht unbedingt,
  was man meint. Gute Ziele und Regeln sind wichtig.

## Tutor

- Putzbot erklärt das Spiel selbst in einer Sprechblase an der Seite und
  liest jeden Text vor.
- Nach dem letzten Satz fährt er nach ein paar Sekunden zur Seite und wird
  zum Knopf. Ein Tipp holt ihn zurück.
- Jedes Level kann eigene Sätze haben. Neue Konzepte führt er am Anfang einer
  Welt ausführlich ein, danach nur noch kurze Hinweise.
- **Idee:** Der Tutor reagiert auf das, was das Kind tut, z. B. „Super, jetzt
  noch Saugen!“ oder nach mehreren Fehlversuchen ein Tipp.

## Bedienung (Stand jetzt)

- Befehlsleiste mit Symbol und Text (Vor, Hüpfen, Links, Rechts, Saugen).
- Programmfeld mit begrenzter Anzahl an Plätzen; Antippen entfernt einen
  Baustein.
- Start/Stopp: Stopp hält an, der Roboter bleibt stehen.
- Zurücksetzen: Der Roboter hüpft im Bogen zum Start, der Müll liegt wieder
  da.
- Leeren: löscht das Programm und setzt zurück.
- Quer- und Hochformat (iPad und iPhone).

## Technik

- Level sind reine Daten (Höhen, Müll, Start, erlaubte Bausteine,
  Programmplätze, Tutor-Texte), damit wir viele Level ohne neuen Code bauen
  können.
- Später ein kleiner Level-Editor, um Level direkt in der App zu bauen.
- Ab Welt 5 erzeugt ein Level seine zufälligen Felder selbst (mit Regeln,
  damit es immer lösbar bleibt).

## Vorgehen

1. Grundgerüst: Welten- und Level-Auswahl, Sterne, Speichern,
   Level-Datenformat.
2. Welt 1–4 komplett mit Leveln und Tutor-Texten.
3. Mit Kindern ausprobieren und anpassen.
4. Welt 5 (Bedingungen) mit zufälligen Feldern.
5. Danach Welt für Welt weiter.

## Offene Fragen

- Name des Spiels: „Putzbot“ ist vorläufig.
- Wofür gibt es den dritten Stern?
- Welt 9 und 10 zusammenlegen?
- Wie stellen wir Schleifen und Bedingungen als Bausteine dar, sodass es
  auch auf dem iPhone gut bedienbar ist?
- Musik und Geräusche für Fahren, Saugen und Feiern.
