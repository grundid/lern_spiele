# Lesespiel „Silbenfänger“ – Konzept und Stand der Versuche

Lebendes Dokument, Stand 28.12.2026. Das Spiel selbst ist noch nicht gebaut.
Bisher gibt es nur Versuchs-Apps, mit denen wir die Spracherkennung prüfen.

## Idee

Für Leseanfänger: Auf dem Bildschirm stehen Karten oder Blasen mit Silben und
kurzen Wörtern (1 bis 3 Silben). Das Kind liest eine vor, und sie zerplatzt.
Die Erkennung läuft ganz auf dem Gerät, es wird kein Ton gespeichert oder
verschickt.

- Kategorie „Buchstaben & Wörter“, Schrift: Grundschrift.
- Antippen liest die Karte vor.
- Kein rotes Kreuz. „Nicht verstanden“ darf nie wie ein Fehler des Kindes
  wirken.
- Ähnliche Silben („mo“/„mu“) nie zusammen zeigen, erst spät und dann zu zweit.
- Zuhören möglichst nur auf Knopfdruck, weil Dazwischenreden sonst stört.

## Technik

- **Modell:** ZIPA small (int8, ONNX, 71 MB), erkennt Laute statt Wörter.
  `anyspeech/zipa-small-crctc-ns-no-diacritics-700k` auf Hugging Face.
  **Lizenz CC BY-NC-SA, also nur nicht kommerziell.**
- **Laufzeit:** ONNX Runtime **1.22.0**. Neuere Fassungen (1.32) schicken von
  Haus aus Nutzungsdaten an Microsoft. In 1.22 fanden wir weder auf dem Mac noch
  in der iOS-Fassung einen Netzwerkzugriff. iOS-Fassung aus dem NuGet-Paket
  `Microsoft.ML.OnnxRuntime` 1.22.0.
- **Auswahl statt Urteil:** Die App fragt nicht „richtig oder falsch?“, sondern
  welche der vier sichtbaren Karten am besten zu den gehörten Lauten passt.
- **Grenzen:** Güte über −3 je Laut und Vorsprung mindestens 1,5, sonst
  „unsicher“. 0,35 s Stille beenden ein Wort. b/p, d/t und g/k gelten als gleich.
- **Verleser:** Zu Wörtern mit 1 und 2 Silben sind ähnliche Wörter hinterlegt
  („Schaf“: Schlaf, Schal, Schiff). Passt eines um 2 besser, gilt es als
  verlesen.
- **Wiederholungen:** „tu tu tu“ zählt bis dreimal. „s“, das wie „sch“ klingt,
  zählt mit Abzug 1.
- **Plan für Flutter:** Mikrofon über das Paket `record`, Zerlegen und Bewerten
  in Dart in einem Isolate, ONNX Runtime nativ. Modell nur laden, solange das
  Spiel offen ist, und nicht zuhören, während die App selbst spricht.

Verworfen: Whistle (zu ungenau, „sieden“ statt „sieben“ angenommen) und das
Modell von Meta (355 MB, nicht besser als ZIPA mit milder Bewertung).

## Ergebnisse

Gezählt wurde: richtig / falsche Karte / unsicher / verlesen.

| Datum | Gerät | Wer | Stufe | Ergebnis | Angenommen |
|---|---|---|---|---|---|
| 27.12. | Mac | erwachsen | Silben, sehr verschieden | 24 / 0 / 0 | 100 % |
| 27.12. | Mac | erwachsen | Silben, gleicher Anlaut | 33 / 0 / 17 | 66 % |
| 27.12. | Mac | erwachsen | Wörter mit 1 Silbe | 21 / 0 / 1 | 95 % |
| 28.12. | Mac | Test mit Kindern | Silben, sehr verschieden | 28 / 0 / 3 | 90 % |
| 28.12. | Mac | Test mit Kindern | Wörter mit 1 Silbe | 20 / 2 / 3 | 80 % |
| 28.12. | Mac, mit Verleser-Prüfung | nicht notiert | Wörter mit 1 Silbe | 46 / 0 / 2 / 4 | 88 % |
| 28.12. | iPad Kasse, 1.0 | Kind | Silben, sehr verschieden | 33 / 0 / 10 / 0 | 77 % |
| 28.12. | iPad Kasse, 1.1 | nicht notiert | Silben, sehr verschieden | 23 / 0 / 16 / 0 | 59 % |

Auf dem iPad Kasse (9. Generation): im Mittel 113 bis 118 ms Rechenzeit, längste
333 ms, 285 bis 291 MB Speicher. Reaktion meist nach rund 0,45 s. Das reicht.

## Was wir gelernt haben

- Falsche Karten sind selten: auf dem iPad wurde keine gemeldet.
- „Unsicher“ kommt oft von Dazwischenreden und Wiederholungen. Ohne beides
  lagen die iPad-Runden bei 87 % und 70 % (nach dem Protokoll geschätzt).
- In der schwächeren Runde erkannte das Modell sechsmal keinen einzelnen Laut
  deutlich. Ob es am Abstand, an leiser Stimme oder an der Tonfilterung des iPads
  lag, ist offen.
- Schwach sind „so“, „fa“ und „ne“. Gut gehen „ma“, „li“, „ku“, „bei“ und „schu“.
- „Schlaf“ statt „Schaf“ wird erkannt. „Katze“/„Kratze“ und „Auto“/„Otto“ trennt
  das Modell kaum.
- „See“ als Verleser von „Reh“ gab Fehlalarme und ist gestrichen (nur iPad-App).
- Die Wiederholungs-Regel ist zu locker: „enatedahona“ wurde als „ma“
  angenommen.

## Nächste Schritte

1. Gerede still übergehen, Wiederholungen strenger prüfen.
2. Lautstärke ins Protokoll, Schalter für ungefilterten Ton
   (`AVAudioSession`-Modus `measurement`), dann vergleichen.
3. Auf dem iPad mit Kindern: Wörter mit 1 Silbe, danach 2 Silben. Immer
   notieren, ob ein Kind oder ein Erwachsener liest.
4. Knopf zum Vorlesen ausprobieren.
5. Entscheiden: Reicht die Erkennung? Dann das Spiel bauen.

## Wo alles liegt

- iPad Kasse: App „Laut-Test“ 1.1 (`de.grundid.lauttest`).
- Mac: `~/Laut-Test/Laut-Test-2.app` (mit Verleser-Prüfung, ohne die letzten
  Verbesserungen) und `~/Laut-Test/Laut-Test.app` (alt).
- Quellcode und Messskripte: `build/laut_test/` (geht bei `flutter clean`
  verloren), Sicherung in `~/Laut-Test/Quellcode/`.
