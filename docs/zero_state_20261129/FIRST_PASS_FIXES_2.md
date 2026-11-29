# Erste Abnahme: zweite Gruppe tatsächlich geprüfter Reparaturen

Dieser Zwischenstand ist keine Nullerstand-Freigabe. Die Quellenabdeckung steht
in `CHAT_SOURCE_COVERAGE.md`; drei vorherige LUMO-Chats sind sicher zugeordnet,
der vierte bleibt nicht eindeutig zugänglich. Die drei zusätzlichen vollständigen
Abnahmedurchgänge beginnen erst nach der ersten gemeinsamen erfolgreichen Abnahme.

## Reparaturen und nachgewiesenes Verhalten

| Bereich | Reparatur | Tatsächlicher Nachweis |
| --- | --- | --- |
| Tiefenrausch x5-Messung | Normale Vergleichsgeschwindigkeit nur ohne tatsächliche Gameplay-Geschwindigkeitsmodifikatoren erfassen; Produktphysik unverändert. | 47 gezielte Messfälle rot/grün. Wolkenkurier/gemütlich/Seed 1: 221,550 s, 16 Checkpoints, zwei Loops, keine Rücksetzung, Quotient 4,9987853. Der vollständige Bewegungsverlauf entspricht dem zuvor roten CI-Lauf. |
| Apex-Teststeuerung | Testfahrer wartet vor der echten Haipassage auf die sichtbar sichere frühe Erholungsphase; keine Änderung von Haikollision oder Sprungphysik. | Koloss/pro/Seed 20261130: 155,950 s, 16 Checkpoints, keine Rücksetzung/Wandberührung; alle fünf Rivalen je zwei gültige Landungen ohne Flugrettung. |
| Gemeinsamer Referenz-Testfahrer | Capture und Katalogtest benutzen dieselbe geprüfte Eingabelogik; bestehende Altstrecken behalten ihren Fahrer. | Apex im Katalog: 156,75 s, 16 Checkpoints, keine Rücksetzung/Wandberührung. Mine separat: 204,67 s, 16 Checkpoints, zwei Loops, keine Rücksetzung/Wandberührung, x5-Quotient 4,9987136. Der erste kombinierte Prozess wurde durch Signal 9 unterbrochen; dieser Lauf ist ausdrücklich kein Gesamt-PASS. |
| Meshy-Neonprüfung | Echte Werkstatttransaktionen und Besitzprüfung statt direkt eingetragener, nicht gekaufter Ausstattungen; gesperrte Optionen bleiben negativ geprüft. | Vollständige native Suite: 2.958 Kontrollen, null Fehler; Produktivquellen währenddessen unverändert. |
| Cinema-Materialprüfung | Originales PBR und den tatsächlich vorgesehenen Meshy-Lackadapter getrennt und konkret prüfen; Materialidentität, Textur und UV-Abbildung über Qualitätswechsel erhalten. | Vollständiger Test mit allen Flottenidentitäten und dem bestehenden Fallback bestanden. |
| Sammelobjekt-/Rennkontinuität | Echte positive Zeitschritte; Lifecycle-Proben werden mit konsistenter Straßenposition, Richtung und tatsächlich berechtigter Sammelgeschwindigkeit vorbereitet. | Vollständiger Lauf unter Godot 4.6.3 bestanden: Qualitätswechsel, Speichern/Wiederaufnahme, nächste Runde, Rivalen, alte Speicherstände, Sprungabbruch; zusätzlich 104 Runden-/Ergebnisprüfungen und zehn Handoff-Fälle, jeweils null Fehler. |
| Importfristen | Fünf tatsächlich mit Exit 124 abgebrochene Kandidatenimporte auf begrenzte 600 Sekunden und einen Szenen-Thread umgestellt; NextGen-Gesamtfrist entsprechend erweitert. | YAML und 29 Bashblöcke geprüft. Neue CI-Ausführung erforderlich; keine Fehlerfilter entfernt und keine historischen Vergleichsimporte ersetzt. |
| Quellenintegrität | Die von derselben Engine lokal und in CI erzeugte fehlende Resource-UID einer bestehenden Lumo-Importdatei übernehmen. | Exakt dieselbe einzelne UID-Zeile ist direkt nach Import und nach allen Stage-2-Prüfungen der einzige getrackte Diff. Original-GLB und sämtliche Importparameter bleiben unverändert; der strikte Git-Diff-Wächter bleibt erhalten. |
| Unabhängiger Geometrieverifier | Bestehende 8.000-/3.000-Grenzen auf die Meshy-Fernmodelle beschränken; bei authored-Hüllen Original-/Ergebniszahlen mit Differenz ausweisen. | 13 unabhängige Format-/Negativverträge bestanden. Keine tatsächliche vollständige Flotten-BVH-Freigabe daraus abgeleitet. |

## Gerenderter Referenzstand

Der exakt gebundene native Stand `30084654b195343b04e13c83da9e2666c7663c96`
hat die gerenderten vollständigen Apex- und Tiefenrausch-Rennen sowie die
18 bestehenden Streckenprüfungen bestanden. Bei Apex wurden 2.277 echte Frames
zu einem nachgewiesenen Video kodiert. Die neue kleine Hai-Tafel wurde auch in
zwei früheren Annäherungsframes aus diesem Video angesehen: lesbare Warnung
rechts neben der Strecke, freie Fahrbahn und Minikarte. Die Kodierungs- und
Frameprovenienz unterscheidet dekodierte Videoframes von Original-PNGs.

Dies schließt die Grafikabnahme aller 18 Bestandswelten nicht automatisch ab.
Start-/Zielbilder allein zeigen viele der verlangten Mechanik-/Landschaftsorte
nicht. Der zusätzliche gezielte Bildabgleich läuft weiter.

## Verbleibende konkrete Gates

- Die neue Comet-Freiraumgeometrie ist nach echten Nahaufnahmen verworfen:
  außen sichtbare Innenwandflächen und zu breite Haubenöffnungen müssen
  korrigiert werden, bevor eine neue Flottenfamilie registriert wird.
- Vollständige aktuelle Fahrerhaut, tatsächliche Cockpit-/Pedalpassung,
  sämtliche 24 authored-Hüllen und 14 Meshy-Familien mit allen LODs bleiben
  gemeinsam geometrisch und sichtbar abzunehmen.
- Neuere parallele QA-/Recovery-Dateien werden einzeln geprüft. Ein Paket
  mit fehlenden Abhängigkeiten oder Rückschritten der drei Meshy-LODs wird
  nicht als vermeintlich fertige Lösung übernommen.
- Die aktualisierte gemeinsame CI, abschließender Host-Pin/PCK/APK sowie
  die um beide Referenzkurse ergänzte echte Androidtour sind noch offen.
- Ein physischer Fold7-Lauf, echte Gerätetemperatur und subjektive Hörprüfung
  sind durch Linux-Renderer, Headless-Tests oder Emulator nicht belegt.
- Kein zusätzlicher kompletter Abnahmedurchgang wird vorzeitig gezählt.

Produktions-Main bleibt unverändert. Alle genannten Testläufe behalten ihre
exakten Quellenhashes und ihren tatsächlichen Umfang in den Evidenzdateien.
