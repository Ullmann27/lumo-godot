# Original-Lumo: Sitz, Federung und Schweif

## Tatsächlicher Ausgangsbefund

Der Original-Lumo-Adapter erhält das vorhandene 65-Knochen-Modell, seine
Animationen und die beiden Handkontakte am aktuellen Lenkrad. Die bisherige
Schweifkorrektur richtet `TailBase` um −38° und `Tail1` um −78° aus. Die bisherige
separate Blender-Prüfung verwendet die ursprüngliche Aurora-Coachwork-Geometrie.
Im aktuellen Spiel ersetzt `kart_production_vehicle.gd::_install_shell()` jedoch
die sichtbare Karosserie durch `fleet/<design>.glb` und gegebenenfalls die
Meshy-Nahhülle. Ein historischer Kollisionsnachweis gegen Aurora-Coachwork ist
deshalb kein Nachweis für die derzeit sichtbaren Flottenhüllen.

Die sichtbare Karosserie einschließlich des Sitzes federt über `SprungBody`.
Original-Lumo und seine Pedalziele folgten dieser Transformation zuvor nicht.
Der `DriverSeat`-Marker liegt auf dem mechanischen Root und liefert allein keine
laufende Sitzbewegung.

## Änderungen

`kart_production_lumo_seat.gd` folgt jetzt der tatsächlichen Änderung des
Aufbaukoordinatensystems. Adapter, Pedalziele, Kniepole und Fußorientierung
werden gemeinsam versetzt. Der bestehende Hand-IK-Adapter führt die Hände
anschließend weiterhin zum echten Lenkrad. Die Prüfung des Sohlenabstands
erfolgt entlang der bewegten Pedalnormalen. Es werden weder Skelettproportionen
noch Fahrzeugphysik verändert.

`kart_lumo_tail_motion.gd` berechnet begrenzte sekundäre Winkel aus der aktuellen
Lenkung, Drift, Beschleunigung, Boost, Flugzustand, Landung und Trefferreaktion.
Die analytisch gedämpfte Reaktion vermeidet eine instabile numerische Feder bei
Bildzeitschwankungen. Die bestehenden Korrekturen werden vor der nächsten
Animationsauswertung entfernt; die Sitzanpassung bleibt der einzige Schreiber
dieser Korrekturen. Der anatomische Ansatz bleibt auf dem ursprünglichen Rig.
Die sekundären Winkel beginnen am zweiten Schweifgelenk und sind auf 0,12 rad
seitlich und 0,07 rad in der Neigung begrenzt. Diese Winkelgrenzen allein sind
kein geometrischer Freigabenachweis.

## Neue Geometrieprüfung

`kart_tail_fleet_capture.gd` erfasst das tatsächliche, ausgewertete Skinning
sowie die aktuell sichtbaren Fahrzeugdreiecke. Dazu gehören die ausgewählte
Hülle, LOD, Lenkeinschlag und die aktuelle Federbewegung. Gespeichert werden
Rohgeometrie, verwendete Dateipfade, Engine-Version, Skript-Hashes und
Hand-/Fuß-/Sohlenfehler. Die Erfassung muss eine tatsächlich geladene
Produktionshülle vorfinden; ein prozeduraler Rückfall wird als Fehler gemeldet.

`verify_tail_fleet.py` prüft diese Laufzeitflächen unabhängig mit Blender-BVH.
Es prüft Schweif gegen Fahrzeug sowie den freien Schweif gegen den übrigen
Körper. Zusätzlich erkennt eine Innenprüfung Schweifvertices innerhalb
geschlossener Fahrzeugteile, auch wenn sich deren Oberflächen nicht schneiden.
Die vollständige sichtbare Meshgeometrie wird dafür einmal je Ressource
gespeichert, ihre exakte Transformation zusätzlich je Pose. Gesplittete
Rendervertices werden geometrisch verbunden, offene oder nicht-manifold
Komponenten ausdrücklich gezählt. Für offene Flächen wird kein geschlossener
Innenraum erfunden. Ein vollständig vom offenen Schweifpatch umschlossenes
Fahrzeugteil ohne Oberflächenkreuzung ist damit weiterhin keine zertifizierte
Volumenprüfung. Anatomisch zusammengehörende Ansatzflächen werden nicht
fälschlich als freie Schweifflächen behandelt. Ein positiver Oberflächentest
ersetzt keine Sichtkontrolle und keinen Leistungsvergleich auf dem Fold7.

## Reproduzieren

```bash
godot --headless --editor --path . --quit
godot --headless --path . --script res://scripts/tests/kart_lumo_tail_motion_regression.gd
godot --headless --path . --script res://scripts/tests/kart_tail_fleet_capture.gd -- --output=/tmp/lumo-tail-fleet
blender -b -t 1 --python-exit-code 1 --python tools/lumo_kart_art/review/test_tail_fleet_geometry.py
blender -b -t 1 --python-exit-code 1 --python tools/lumo_kart_art/review/verify_tail_fleet.py -- --samples /tmp/lumo-tail-fleet --output /tmp/lumo-tail-fleet/report.json
```

Zum gezielten Durchlauf lassen sich `--designs=comet,glider,turbo`,
`--phases=seated,left,right,drift,boost,jump,landing,hit,celebrate` und
`--lods=0,1,2` angeben. Ein vollständiger Flottendurchlauf verwendet ohne
`--designs` alle tatsächlich vorhandenen `BODY_OF`-Einträge. Die Erfassung
meldet ihren Status getrennt von der anschließenden Geometrieprüfung.

## Aktueller Laufzeitbefund: Durchdringungen vorhanden

Der vollständige Driver-Lauf des Commits `08e2799` im Workflow
`46280289667`, Job `141400680434`, hat tatsächlich 648 Geometrieaufnahmen
erzeugt: 24 ausgewählte Fahrzeughüllen, neun Zustände und drei Detailstufen.
Die Hand-, Fuß- und Sohlenkontakte bestehen die Erfassungsgrenzen. Der
anschließende unabhängige BVH-Lauf meldet **FAIL mit 1.201 Befunden**. Alle
24 Fahrzeugdesigns sind betroffen. Die fehlerfreie Erfassung der Messdaten
ist deshalb ausdrücklich keine Freigabe des Schweifs.

| Aktuelle Geometrie, neutrale Sitzpose | Schweif/Hülle-Schnittpaare | Schweifvertices im geschlossenen Hüllenvolumen |
|---|---:|---:|
| Comet, Meshy-Nahhülle / LOD0 | 332 | 0 |
| Comet, authored LOD1 | 533 | 545 |
| Comet, authored LOD2 | 460 | 536 |

Die 0 in der ersten Zeile ist kein Beleg für fehlende Einschließung durch die
Meshy-Hülle: Deren Hauptkomponente ist offen und wird deshalb nicht als
geschlossenes Volumen ausgegeben. Die 332 tatsächlichen Oberflächenkreuzungen
reichen bereits für den negativen Befund. In sämtlichen 648 Aufnahmen wurden
keine Kreuzungen des freien Schweifs mit Lumos eigenem Körper gefunden.

Die Analyse der Comet-Dreiecke lokalisiert die Nahhüllen-Kreuzungen im breiten
Schweifabschnitt `Tail1`/`Tail2`. In LOD1 kreuzen zusätzlich Ansatzflächen die
Sitz- und Heckgeometrie. Die geschlossene Sitzlehne reicht dort in
Fahrzeugkoordinaten ungefähr von 0,49 bis 0,95 m Höhe und von 0,33 bis 0,565 m
nach hinten. Der bisherige Schweifverlauf führt durch diesen Bereich.

Eine echte Rennkameraaufnahme des Folgecommits
`40f370c43177765c317f13e2a62093428bdf0520`
(`apex_lagune_start.png` aus dem Zustandslauf) zeigt den im blauen Heckdeck
verschwindenden Schweif ebenfalls. Auch dessen Driver-Job `141403795069`
meldet einen BVH-Fehlschlag. Eine Korrektur von Hüllengeometrie und freiem
Schweifraum ist damit erforderlich; eine kleinere Animationsamplitude allein
behebt bereits die neutrale Durchdringung nicht.

## Vorhandene technische Prüfungen

Am 29. November 2026 lokal tatsächlich geprüft:

- Godot 4.6.3 (`7d41c59c4`): Sitzadapter und Capture-Skript ohne Parsefehler.
- Godot 4.6.3, isolierte Quellen-Harness: sieben Bewegungsprüfungen bestanden,
  darunter Übereinstimmung bei 30/60/120 Hz, begrenzte Reaktion auf
  Bildzeitschwankungen, ungültige Eingaben und sofortiges Reduced-Motion-Reset.
- Blender 4.3.2: 13 Geometrieprüfungen bestanden, darunter eine vollständig
  eingeschlossene Form ohne Oberflächenkreuzung, offene/nicht-manifold
  Geometrie, gesplittete Rendervertices und gedrehte/skaliert versetzte Formen.

Der lokale Produktionsimport wird auch in einer separat erzeugten kleinen
Harness vom Arbeitsprozess mit SIGKILL beendet. Deshalb ist die vollständige
Laufzeitprüfung gegen alle tatsächlichen Hüllen noch nicht lokal freigegeben.
Der GitHub-Prüfablauf enthält den vollständigen Capture- und BVH-Lauf. Seine
inzwischen vorliegenden negativen Ergebnisse sind oben dem konkreten Commit
zugeordnet. Nach einer Geometriekorrektur ist eine neue Erfassung erforderlich.

Die reine Bewegungsprüfung und ein kompilierendes Skript reichen nicht aus, um
sichtbare Durchdringungsfreiheit oder vollständige visuelle Abnahme zu
behaupten. Zielgerätmessungen, zusätzliche montierte Werkstattteile und
Bildkontrolle aus der Rennkamera bleiben gesonderte Prüfschritte.
