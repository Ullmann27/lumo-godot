# LUMO Weltraum: adaptive Geometrie und niedrigeres 3D-Renderziel

Dieser Patch setzt die bereits zusammengeführte Freiflug-/Katalog-/Audio-Szene
voraus. SHA-256 der vorherigen `space_expedition.gd`:
`50f10057dfde31b5ea5ca516c165954b75396bd2b44d8a6108742dd19a57a17c`.
Originalbasis des Gesamtprojekts: nativer APK-2134-Pin
`b004b1e10034ceff9371d441ef0797b5e5b010a4`. Kein Fernzugriff, keine geänderte
Host-Datei, kein neuer Renderer, keine getrennte APK.

## Tatsächliche Änderungen

- Zehn runde 3D-Körper (acht Planeten, Sonne und Mond) wählen ihre eigene
  Geometriestufe aus der auf dem Bildschirm erwartbaren Größe und aus dem
  vorhandenen Profil. Die Entfernung wird alle 0,20 Sekunden geprüft.
  Unterschiedliche Hoch-/Herunter-Schwellen verhindern Hin- und Herspringen
  am Stufenrand. Neue Geometrievarianten werden bei Bedarf erzeugt und für die
  laufende Szene wiederverwendet. Texturen, Material und Positionen bleiben
  erhalten. Vesta, seine Kollisionsgrenze und der 3D-Hauptgürtel bleiben
  unverändert.
- Das Profil „Niedrig“ rendert den Weltraum in halbierter Kantenlänge
  (in `SubViewportContainer.stretch_shrink`), aber nicht die darüberliegende
  Steuerung. Bei einem Tap wird die Position auf den 3D-Viewport umgerechnet.
  Mittel/Hoch verwenden die normale Renderauflösung. Das Profil kann während
  der Szene umgeschaltet werden, ohne das Schiff zu versetzen.
- Das sind keine dynamisch gestreamten Planetentexturen, keine automatische
  Kalibrierung anhand gemessener Geräte-FPS und keine Änderung am
  Black-Hole-Laboreffekt. Godot-Dokumentation zur [SubViewport-Skalierung](https://docs.godotengine.org/en/4.6/engine_details/architecture/2d_coordinate_systems.html).

## Messungen, sauber abgegrenzt

In derselben Godot-4.6.3-Headless-Szene bei 960×432:

| Messpunkt | Vorher | Jetzt |
|---|---:|---:|
| Summe der Indexpuffer-Dreiecke aller zehn Kugeln: Hoch, an der Erde | 52.096 | 20.352 |
| Summe: Niedrig, an der Erde | 52.096 | 4.272 |
| Summe: Hoch, weiter draußen | 52.096 | 2.880 |
| 3D-Renderziel: Niedrig | 960×432 | 480×216 |
| UI-Größe: Niedrig | 960×432 | 960×432 |

Das sind Geometrie- und Renderzielbudgets, keine GPU-Draw-Calls oder FPS.
Die Summe schließt auch Kugeln außerhalb des Sichtfelds ein und schließt
Hauptgürtel, Saturnringe und UI aus.

Für CPU separat fünf abwechselnde A/B-Paare auf demselben logischen
Kern, pro Kombination 12.000 gesampelte `_process`-Aufrufe (72.000
insgesamt). Gleiche Modell-Route mit wechselnden Distanzen und Rebase,
ohne GPU-Ausgabe. Zahlen sind Mediane der fünf Durchgänge, in µs:

| Profil | Frame-Median vorher → nachher | Frame-p95 vorher → nachher | Szenenaufbau vorher → nachher |
|---|---:|---:|---:|
| Hoch | 32 → 32 | 47 → 53 | 73.309 → 72.866 |
| Mittel | 32 → 32 | 48 → 48 | 44.697 → 46.949 |
| Niedrig | 32 → 32 | 49 → 49 | 45.320 → 44.274 |

Kein messbarer Vorteil bei der CPU-Frame-Mitte. Der Godot-interne statische
Speicherzählwert stieg je nach Profil um 0,37–0,52 MiB, unter anderem weil
kleinere Varianten bereitgehalten werden; dieser Zähler ist kein
Gesamt-RAM- oder VRAM-Beleg. GPU-Zeit, reale FPS, Energieverbrauch,
Frame-Pacing und visuelles Ergebnis auf Fold7 und Tab A11+ sind offen.

## Regressionen

34 Qualitätsprüfungen, unter anderem echter Touch auf die Erde mit
halbiertem 3D-Bild, alle sechs wirklichen Touch-Flugachsen im Sonnensystem
und in der Galaxie, freier Rundumblick, Qualität zurückschalten,
Peilung/Kurs/Physik, Rückkehr zur vollen Geometrie sowie die Hysterese.
Dieselbe Suite zeigt auf der Ausgangsbasis neun erwartete Fehler.
Plus 612 Bestandsprüfungen von Flug, Katalog, Cockpit, Bildressourcen,
Audio und Host, darunter Kart → Weltraum → Offline-Saturnfilm → Host.
**646 bestandene Assertions, davon 628 verschieden.** Kein Android-Test.

Inkrementellen Patch zuerst mit `git apply --check` prüfen und dann anwenden.
Keine `.godot`-Assets importieren oder APK nur für diesen Schritt bauen.
Zum Wiederholen: Godot 4.6.3 mit
`--headless --path . --script res://scripts/tests/space_quality_regression.gd`
bzw. optional `res://scripts/tests/space_cpu_trace.gd` starten. Ein neuer
vollständiger Build erfordert unverändert alle Quell-, CI- und Gerätegates.
