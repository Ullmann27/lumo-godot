# Sternenretter – produzierter Asset-Pilot

Stand: 29. November 2026. Eigener modellierter Feuerwehr-/Rettungs-Kart, keine Lizenzfigur. Der Pilot ist eine zusätzliche Produktionslieferung und noch kein auswählbares Rennfahrzeug.

## Tatsächlich geliefert

- Reproduzierbares Blender-4.3-Skript: `tools/art/build_sternenretter_pilot.py`.
- Drei echte GLB-Dateien mit UV-Koordinaten, konstanten PBR-Materialien, separaten Radobjekten und gleich benannten Ankern.
- LOD0: 22.790 Dreiecke, 5 Meshobjekte, 26 Materialslots, 1.270.032 Byte.
- LOD1: 10.918 Dreiecke, 5 Meshobjekte, 26 Materialslots, 582.780 Byte.
- LOD2: 3.990 Dreiecke, 5 Meshobjekte, 22 Materialslots, 205.920 Byte.
- Rotierbare unabhängige Godot-Studioszene mit drei LOD-Schaltern; nicht im Produktions-Fleet-Register.
- Bearbeitbare Blender-Quelldatei und CPU-Cycles-Vorschau im Auslieferungsarchiv.
- Dateihashes und Maße im Asset-Manifest neben den GLBs.

Die Modelle wurden nach dem dokumentierten Workspace-Ausfall neu aus dem gesicherten Skript erzeugt. Die hier genannten Dateien und Hashes stammen aus dieser erneuten Produktion. Frühere verlorene Renderdateien werden nicht als identisch ausgegeben.

## Geprüfter Vertrag

Die tatsächliche Godot-4.6.3-Importprüfung besteht **202 Prüfungen ohne Fehler**:
5 Meshobjekte pro LOD, 4 Räder, 4 Anker, UVs aller Flächen, undurchsichtige StandardMaterial3D-Materialien, strikt sinkende Dreieckszahlen und die Pilotbudgets 24.000/12.000/4.500. Der Editor importiert alle drei GLBs und kompiliert die Studioszene ohne Script-/Parse-/Compile-Fehler.

| Vertrag | Namen |
|---|---|
| Karosserie | Body |
| Räder | Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR |
| Anker | DriverAnchor, SteeringAnchor, CameraTarget, CollisionCenter |
| Studioszene | res://scenes/prototypes/sternenretter_showroom.tscn |
| Regression | res://scripts/tests/sternenretter_pilot_regression.gd |

Diese Namen gelten für den neuen Pilot. Es wird keine Übereinstimmung mit fremden Imperathen-Sockets oder vorhandenen Produktionschassis behauptet. Der Übergang zum LUMO-Chassis ist ein ausdrücklich offener Integrationsschritt.

## Erneut erzeugen

```sh
blender -b --threads 4 --python tools/art/build_sternenretter_pilot.py -- --output /tmp/sternenretter
godot --headless --path . --script res://scripts/tests/sternenretter_pilot_regression.gd
```

Das Blender-Skript erzeugt eine eigene Szene und speichert nur in den übergebenen Ausgabeordner. Deshalb mit `-b` in einem neuen Blender-Prozess ausführen. Der Build schreibt keine vorhandene Künstlerdatei um.

## Konkrete nächste Produktionsabnahme

1. **Chassis und Fahrer:** Einheiten/Achsen, Radstand, Lenkwinkel, Sitzhöhe, Blickhöhe und Lenkradgriff mit allen freigegebenen Fahrerproportionen abgleichen. Der glTF-Export wandelt Blender -Y nach Godot +Z als Vorwärtsrichtung um. Diese Richtung am tatsächlichen Produktionsadapter bestätigen.
2. **Radverantwortung:** Entweder die vier Piloträder animieren oder Produktionsräder verwenden. Nie beide gleichzeitig anzeigen. Keine doppelten Achsen oder Reifen. Dazu Front-/Seiten-/Draufsicht und Lenkeinschlag ±max aufnehmen.
3. **Materialproduktion:** Die 26/26/22 Materialslots sind gemessen, nicht optimiert freigegeben. Ein gemeinsamer Atlas plus kontrollierte Lack-/Gummi-/Metallbereiche soll die Oberflächenzahl senken. Authored Normal-/AO-/ORM-Informationen, saubere texel density und UV-Randabstände produzieren. Momentan gibt es keine gebackenen Normal-/AO-Texturen und keine eigenständige High-Poly/Retopo-Abnahme.
4. **Kollision:** Einfache, unabhängig vom sichtbaren Leitergestell stabile Chassisform; Verhalten an Bande, Rampe, Tunnel und Sprung prüfen. Sichtbare Anker sind noch keine Kollisionskörper.
5. **LOD:** Alle Distanzen und Rückwechsel im Rennen beobachten; keine Farb-/Silhouettensprünge. Die drei Stufen sind eigene reduzierte Geometrie, keine umbenannten Kopien.
6. **Bedienung und Identität:** Vorschaubild, Fahrzeugkarte, Garage, Kameranähe, Fahrerreaktion, Freischalttext und faire, vorhandene Kauftransaktion anbinden. Sternenretter ist ein Arbeitsname und begründet keinen Preis.
7. **Android:** Warmstart, zehnminütige Rennmessung, Speicher, GPU-/CPU-Zeit und thermische Entwicklung auf Fold7 sowie einem mittleren Gerät prüfen. Software-GL-Renderzeiten sind keine Telefon-FPS.

## Abnahmestatus

Der lokale Import-/Geometrieschritt und der tatsächliche Renderer-Schritt sind bestanden. Lauf 46276789351 prüft exakt c8c1ed222f73496290fbb4e0a3a24e13689586a4; die korrigierten LOD0-/LOD2-Bilder wurden geöffnet. Die separate Workflow-Datei `lumo-sternenretter-pilot.yml` erzeugt drei echte Godot-Rendererbilder aus exakt den eingecheckten Dateien. Originalbilder, Artefakthashes und Renderergrenzen stehen im gemeinsamen Prüfbericht. Eine Registrierung als 25. Kart erfolgt erst nach den oben genannten Integrationsgates.

## Korrektur aus unabhängigem Review

Zwei der drei ursprünglichen Lenkradspeichen lagen außerhalb der geneigten Kranzebene. Der Builder verwendet jetzt dieselbe tatsächliche Kranz-Quaternion für alle radialen Speichen. Alle drei GLBs und die Blender-Quelle wurden neu exportiert; LOD2 besitzt nach dieser Geometrieänderung 3.990 Dreiecke. Der neue Importtest und Renderer-Nachweis gelten für die neuen Hashes. Der separate QA-Bericht hält den früheren Befund und die Nachprüfung fest.
