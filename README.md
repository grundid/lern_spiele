# 1×1 Sternenflug

Lernspiel für das Einmaleins (Flutter, iOS & Android). Der Spieler steuert ein
Raumschiff durch eine Schlucht und fliegt durch den Ring mit der richtigen
Lösung.

## Starten

```bash
cd ein_mal_eins
flutter create . --platforms=ios,android   # nur beim ersten Mal: erzeugt ios/ und android/
flutter pub get
flutter run                                # z. B. im laufenden iPad-Simulator
flutter test                               # Logik- und Widget-Tests
```

## Spielregeln (Version 0.1)

- **Level 1–10:** je eine Reihe des kleinen 1×1 (Level n = n×1 … n×10).
- 3 × 5 und 5 × 3 zählen als *eine* Aufgabe und werden abwechselnd gestellt.
- Ein Level ist geschafft, wenn jede der 10 Aufgaben **3-mal richtig** gelöst
  wurde. Eine falsche Antwort zieht einen Punkt ab, die Aufgabe kommt kurz
  danach noch einmal.
- Level 1–2: 2 Ringe, ab Level 3: 3 Ringe.
- Sterne: 0 Fehler = 3 Sterne, bis 3 Fehler = 2 Sterne, sonst 1 Stern.
  Ein geschafftes Level schaltet das nächste frei.
- **Fehlergedächtnis:** Jede falsch gelöste Aufgabe wird gespeichert, bis sie
  3-mal richtig gelöst wurde. Gemerkte Fehler aus anderen Reihen werden in
  Levels eingestreut (ca. 20 %), außerdem gibt es ein eigenes Fehler-Training.
- **Steuerung:** linke/rechte Bildschirmhälfte tippen bzw. halten
  (im Simulator auch ← →). Die Flughöhe folgt automatisch der Schlucht.

## Aufbau

| Datei | Inhalt |
|---|---|
| `lib/logic/math_task.dart` | Aufgabe, Erzeugung der falschen Antworten |
| `lib/logic/levels.dart` | Level-Definitionen |
| `lib/logic/game_session.dart` | Aufgabenauswahl für Level und Fehler-Training |
| `lib/logic/progress_store.dart` | Fortschritt & Fehler lokal speichern |
| `lib/game/canyon_game.dart` | Spielzustand: Flug, Tore, Auswertung |
| `lib/game/canyon_painter.dart` | Pseudo-3D-Grafik |
| `lib/screens/` | Levelauswahl und Spielbildschirm |

Stellschrauben für Tempo und Schwierigkeit stehen als Konstanten in
`CanyonGame` (`speed`, `spawnDistance`) und `levels.dart`.

## Ideen für später

Bonus-Level mit gemischten Reihen, großes 1×1 (bis 20×20), Sounds/Musik,
mehrere Spielerprofile, eigene Grafiken.
