# Unabhängige QA – Sternenretter-Pilot und Kart-Schriftgrößen

Stand: 29. November 2026. Nachprüfung des Korrekturstands `c8c1ed222f73496290fbb4e0a3a24e13689586a4` laut Integrationsleitung; die unten genannten GLB-Hashes wurden unabhängig direkt aus den lokalen Dateien berechnet. Der Review verändert ausschließlich diesen Bericht. Keine Quellcodeänderung, kein eigener Git-Eingriff und keine zusätzliche breit angelegte Testserie.

## Ergebnis

**Die beiden konkret gefundenen Fehler sind im nachgeprüften Stand behoben:** Zwei Lenkradspeichen lagen zuvor außerhalb der geneigten Kranzebene; außerdem fehlte bei Fahrzeugkarten die Weitergabe des UI-Skalierungsfaktors an ihre Wertebalken. Beide Korrekturen sind in den tatsächlichen Quellen vorhanden. Die drei neu erzeugten GLBs stimmen mit dem aktuellen Manifest überein.

Der Stand ist damit als **isolierter Asset-Pilot mit überprüftem Importvertrag** nachvollziehbar. Eine Freigabe als auswählbares Rennfahrzeug, eine vollständige Produktionsoptimierung oder eine Android-Abnahme folgt daraus noch nicht. Die dafür nötigen Integrationsschritte sind in [STERNENRETTER_PILOT.md](STERNENRETTER_PILOT.md) ausdrücklich offen.

## 1. Prüfgegenstand und Nachweisarten

| Gegenstand | Tatsächlich geprüfter Nachweis |
|---|---|
| Blender-Builder | Quellenprüfung von `tools/art/build_sternenretter_pilot.py`, einschließlich Transformationen, Exportauswahl, Radobjekten und Materialparametern |
| Drei GLBs und Manifest | Unabhängiges Lesen der GLB-JSON-/Binärdaten: SHA-256, Bytezahlen, Indizes, Meshes, Primitive, UV-Attribute, Materialien, Szenenbaum und Knoten-Transformationen |
| Studioszene | Quellenprüfung von `scripts/prototypes/sternenretter_showroom.gd` und zugehöriger Szene |
| Import-/Capture-Harness | Quellenprüfung von `scripts/tests/sternenretter_pilot_regression.gd`, `sternenretter_pilot_capture.gd` und `.github/workflows/lumo-sternenretter-pilot.yml` |
| Bereits ausgeführte Laufzeitprüfung | Gelesene lokale Protokolle `evidence/sternenretter-import.log` und `evidence/sternenretter-regression.log`: Godot 4.6.3, 202 Prüfungen, 0 Fehler, neue LOD2-Zahl 3.990 |
| Schriftgrößen | Quellenprüfung von `kart_stat_bars.gd`, `kart_vehicle_card.gd` sowie Aufrufern in Garage, Teilebereich und Werkstatt; Dichte-/Skalierungspfad aus `mobile_runtime.gd` |
| Finale neue Rendererbilder | Bei Abschluss dieses Reviews noch durch die Integrationsleitung in Auswertung; kein selbst behaupteter neuer Renderlauf |

Die 202 Laufzeitprüfungen wurden in dieser Nachprüfung nicht erneut gestartet. Das vorhandene aktuelle Ergebnis wurde gelesen und mit den unabhängig aus den GLBs ermittelten Zahlen abgeglichen.

## 2. Fehler A – Lenkradspeichen: behoben

### Ursprünglicher Befund

Der Lenkradkranz hatte einen Haupt-Radius von 0,16 m und einen Querschnittsradius von 0,022 m. Seine Ebene war um 26° um die Blender-X-Achse geneigt. Die drei Speichen wurden anschließend mit horizontalen Endpunkten erzeugt; zusätzlich verwendete deren Y-Komponente nur 0,13 m statt des X-Radius 0,145 m.

Für die beiden Speichen bei 120° und 240° ergibt sich aus diesen ursprünglichen Parametern jeweils:

| Größe | Rechnerisches Ergebnis |
|---|---:|
| Abstand des Endpunktmittelpunkts zur geneigten Kranzebene | 49,353 mm |
| Kürzester Abstand dieses Punkts zur idealen Kranz-Mittellinie | 60,806 mm |
| Restabstand nach Abzug von 22 mm Kranzradius und 12 mm Speichenradius | 26,806 mm |

Dies sind **Berechnungen am ursprünglichen idealisierten Geometriemodell**, keine aus einem Screenshot abgelesenen Maße und keine behauptete Millimetervermessung der tessellierten alten GLBs. Sie erklären den echten Anschlussfehler. Die Speiche entlang der X-Achse war davon nicht betroffen.

### Nachprüfung der Korrektur

Der Builder berechnet jetzt `steering.rotation_euler.to_quaternion()` und transformiert damit jeden radialen Vektor mit einheitlichem Radius 0,145 m. Alle drei Speichen liegen dadurch in derselben Ebene wie der tatsächliche Kranz. Ihr Endpunktmittelpunkt liegt 15 mm von der idealen Kranz-Mittellinie entfernt und damit 7 mm innerhalb des 22-mm-Kranzquerschnitts.

Die neuen erwarteten Endpunkte sind auch in der exportierten Geometrie plausibel wiederzufinden: Direkt aus den Positionsdaten der Materialgruppe `Brushed alloy` liegen die jeweils nächsten Vertexpositionen für alle drei LODs zwischen 2,68 und 5,57 mm von den berechneten Endpunktmittelpunkten entfernt. Diese Stichprobe bestätigt zusammen mit der Quellenkorrektur die geänderte exportierte Speichenlage; sie ist keine allgemeine Prüfung sämtlicher Mesh-Selbstüberschneidungen.

Alle drei GLBs wurden neu erzeugt. LOD2 besitzt nun 3.990 statt 3.974 Dreiecken. Die aktuelle Dokumentation und das Manifest enthalten die neue Zahl.

## 3. Tatsächlicher GLB-Vertrag

| LOD | Dreiecke aus Indexdaten | Meshobjekte | Primitive/Materialslots | Bytezahl | SHA-256 |
|---|---:|---:|---:|---:|---|
| 0 | 22.790 | 5 | 26 | 1.270.032 | `deae63b1a7c974da92245dc1c8d0c638ebbd8ab8a554e287a441b0f8a325dfc3` |
| 1 | 10.918 | 5 | 26 | 582.780 | `3fad077f2f801b48b2378f641e8c2cdd59d727a81ee24eef1ab67ea56443c653` |
| 2 | 3.990 | 5 | 22 | 205.920 | `1887d2ed76710fefc5776b1288538bfd32ea33b51d36d623c6ebcd87ffccaada` |

Alle Dateien sind GLB-Version 2. Header-Dateilänge, tatsächliche Bytezahl, Manifest und Dateihash stimmen überein. Sämtliche Primitive verwenden Dreiecke und besitzen nicht leere UV-Attribute. Je LOD sind elf Materialdefinitionen vorhanden; alle sind `OPAQUE`. Es gibt **keine Texturen** in diesen GLBs. UVs und konstante PBR-Parameter sind vorhanden; gebackene AO-, Normal- oder ORM-Texturen werden damit nicht nachgewiesen.

### Achsen und Anker

Die tatsächlichen Knoten-Translationen bestätigen die Abbildung `(x, y, z)` aus Blender nach `(x, z, -y)` im GLB. Blender-Vorwärts `-Y` wird folglich zu `+Z` im importierten Modell.

| Knoten | Position im exportierten Modell, Meter |
|---|---|
| `DriverAnchor` | `(0.00, 0.79, -0.18)` |
| `SteeringAnchor` | `(0.00, 1.03, 0.22)` |
| `CameraTarget` | `(0.00, 0.79, -0.10)` |
| `CollisionCenter` | `(0.00, 0.60, 0.025)` |
| `Wheel_FL` / `Wheel_FR` | `(-0.71 / +0.71, 0.34, +0.83)` |
| `Wheel_RL` / `Wheel_RR` | `(-0.71 / +0.71, 0.34, -0.83)` |

Die Werte sind über alle drei LODs gleich; Float-Abweichungen des Exports liegen im üblichen Rundungsbereich dieser angegebenen Dezimalstellen. Radstand: 1,66 m; Abstand der linken/rechten Radmittelpunkte: 1,42 m. Namen und Positionen sind damit überprüft, die Passform zu Produktionsfahrern und -chassis noch nicht.

**Wichtiger Adaptervertrag:** Alle vier Radknoten enthalten die Ruhe-Quaternion ungefähr `(0, 0, -0,707107, 0,707107)`. Ihre lokale Y-Achse zeigt damit entlang der Modell-X-Achse. Ein späterer Adapter muss diese Ruheorientierung erhalten und Lenkpivot sowie Rollachse getrennt behandeln. Ein blindes Ersetzen der Radrotation mit einer angenommenen lokalen X-Rotation wäre nicht durch diesen Exportvertrag gedeckt.

`collision_dimensions_blender_xyz` ist ausdrücklich Metadatum in Blender-Achsen. Die abgeleitete Größenreihenfolge im importierten Raum wäre X/Y/Z = 1,72/1,48/2,84 m. Weder dieses Feld noch `CollisionCenter` erzeugt einen tatsächlichen Kollisionskörper.

### Keine doppelte LOD-Instanz im geprüften Aufbau

Jede GLB-Szene enthält einen LOD-Wurzelknoten mit genau einem `Body`, vier separat benannten Rad-Meshes und vier Ankern. Es sind keine anderen LOD-Wurzeln mitexportiert. Der Builder selektiert nur den aktiven LOD; die Studioszene entfernt beim erfolgreichen LOD-Wechsel die bisherigen Holder-Kinder, bevor sie das neue Modell hinzufügt.

Damit ist keine doppelte **LOD-Instanzierung** im geprüften Pilotaufbau erkennbar. Eine allgemeine Freiheit von sich berührenden oder überlappenden Bauteilen wird daraus nicht abgeleitet. Bei Produktionsintegration bleibt zudem zwingend zu entscheiden, ob Piloträder oder bestehende Produktionsräder sichtbar und animiert sind; beide gleichzeitig wären eine neue Doppelgeometrie.

## 4. Fehler B – Wertebalkenschrift in Fahrzeugkarten: behoben

`kart_stat_bars.gd` erhält bereits skalierte Canvas-Zeilenhöhen. Die korrigierte Berechnung teilt zunächst durch `font_scale`, begrenzt die logische Schriftgröße und multipliziert anschließend genau einmal mit dem Skalierungsfaktor. Das vermeidet, dass eine feste Obergrenze in Canvas-Pixeln auf einem schmalen, hoch skalierten Layout zu winziger Schrift wird.

Beim ersten Review fehlte jedoch in `kart_vehicle_card.gd::apply_size` die Weitergabe dieses Faktors. Dort wurde nur `bars.row_height` skaliert. Die Karte und ihre Balken tragen `kart_self_sized`; die allgemeine Skalierungsroutine überspringt diesen Teilbaum deshalb bewusst. Bei Faktor 3 konnte die 16-Canvas-Pixel-Grenze damit weiterhin effektiv etwa 5,33 logischen Einheiten entsprechen.

Jetzt setzt `apply_size` direkt nach der Zeilenhöhe auch **`bars.font_scale = scale_factor`**. Die Aufrufer in Hauptgarage, Teilebereich und Werkstatt setzen ihren jeweiligen Faktor ebenfalls. Für eine kompakte Zeile von 15 logischen Einheiten wird beispielsweise zuerst eine Schriftgröße von 15,75 berechnet und dann skaliert; die Rundung erfolgt zuletzt. Der konkrete fehlende Übergang ist behoben.

### Grenze der dp-Aussage

Die Garage leitet ihren Faktor aus Canvas-Größe und Fenstergröße geteilt durch `MobileRuntime.get_ui_density()` ab. Diese Dichte kommt aus dem Host-Startparameter oder der Android-Dichte; Desktop fällt auf 1 zurück. Die geprüfte Rechnung ist damit innerhalb dieses vorhandenen Skalierungsvertrags konsistent. Sie ersetzt keine Messung auf einem echten Android-Gerät und prüft weder alle möglichen Textvergrößerungen noch sämtliche Beschriftungslängen.

Die unabhängige **Pilot-Studioszene** verwendet feste Größen: 142 × 52 Canvas-Einheiten pro LOD-Schalter, drei nebeneinander, 12 Einheiten Abstand. Daraus entsteht allein für die Schalter eine Mindestbreite von 450 Canvas-Einheiten, zuzüglich Position des Panels. Für dieses Produktionswerkzeug gibt es keine Dichteumrechnung oder schmale Hochformatanpassung. Seine drei 1.200 × 900-Bilder belegen deshalb keine Android-Bedienung mit 48-dp-Zielen. Vor einer Einbindung als Kinderoberfläche muss es den vorhandenen responsiven UI-Vertrag übernehmen.

## 5. Was die Tests und Bilder tatsächlich belegen

Die gelesene Regression prüft reale GLB-Imports, den Szenentyp, fünf Meshes, vier Ankernamen, vier Radnamen, existierende Meshressourcen, UVs und undurchsichtige `StandardMaterial3D`-Materialien jeder Oberfläche sowie sinkende Dreieckszahlen innerhalb der Pilotbudgets. Das Protokoll enthält für die korrigierten Dateien **202 Prüfungen, 0 Fehler**. Im Importprotokoll sind keine Script-/Parse-/Compile-Fehler erkennbar.

Diese Prüfungen messen weder Speichenanschlüsse noch numerische Ankerpositionen, Rad-Rollachsen, Fahrerpassform, Kollisionsverhalten, LOD-Wechselsprünge oder dp-Schriftgrößen. Genau deshalb konnte der erste Speichenfehler trotz 202 bestandener Prüfungen durch unabhängige Geometrieprüfung gefunden werden.

Die Capture-Routine fordert einen tatsächlichen Renderer, lädt die GLBs über die Studioszene, wartet auf gezeichnete Frames und speichert drei PNGs mit Hashes. Der Workflow prüft Engine 4.6.3, PNG-Größe 1.200 × 900, drei Einträge, Hashes und ausreichend unterschiedliche Bildfarben. Software-GL und ein isoliertes Assetstudio werden ausdrücklich benannt. Es handelt sich damit um einen Rendernachweis des importierten Assets, nicht um einen Renn-, Android- oder FPS-Nachweis.

**Kleine verbleibende Harness-Grenze:** `set_lod` gibt bei Ladefehlern nur einen Fehler aus und hat keinen booleschen Erfolgswert. Eine allein gestartete Capture-Routine könnte dadurch noch das vorige Modell fotografieren. Im vorhandenen Workflow wird ein solcher Lauf durch die Prüfung auf `ERROR:` im Renderlog verworfen; die aktuelle CI-Auswertung hängt also bewusst auch an diesem Log-Gate. Vor einer anderweitigen Wiederverwendung sollten Modellwechsel und aktive LOD-Identität explizit als Erfolg geprüft werden. Dies ist kein Nachweis eines Fehlers der vorliegenden neuen Assets.

### Provenienz beim Abschluss dieses Reviews

Die noch lokal vorliegenden älteren Pilot-Rendererartefakte verweisen in `SOURCE-COMMIT.txt` auf `f31feb4cacb43bb3cf49cd9a266849b2f8580cee`. Der ältere Garage-Ordner nennt in `CANDIDATE-COMMIT.txt` `5012df9685e90c31b10cbf997f4ac029e3d95230`. Diese älteren Bilder dürfen **nicht** als Sichtnachweis der neuen Speichen oder der endgültigen Schriftkorrektur bezeichnet werden.

Die Integrationsleitung wertet neue Captures für `c8c1ed222f73496290fbb4e0a3a24e13689586a4` aus und führt den endgültigen Status im gemeinsamen Übergabebericht. Dieser unabhängige Review behauptet den noch nicht selbst gelesenen neuen Artefaktstatus nicht vorweg. Der vorhandene Garage-Vergleich stellt zudem einen gezielten Rücktausch der Material-/Fahrzeugquellen dar; er ist kein vollständiger Vorher-/Nachher-Vergleich sämtlicher UI-Änderungen.

## 6. Verbleibende Produktionsgates

| Gate | Konkrete Abnahme vor Flottenfreigabe |
|---|---|
| Chassis, Fahrer und Achsen | Adapter mit dokumentierter Vorwärtsrichtung, Sitz-/Lenkradpassung und Ansichten aller zugelassenen Fahrer; Ruheorientierungen der Räder erhalten |
| Radverantwortung | Genau ein sichtbarer und animierter Radsatz; Rollen vorwärts/rückwärts sowie maximaler Lenkeinschlag ohne Verdoppelung |
| Kollision | Tatsächliche einfache Kollisionsform und Fahrversuche an Bande, Rampe, Tunnel und Sprung; Metadaten allein reichen nicht |
| Materialien und Budget | 26/26/22 Oberflächen sind noch keine mobile Produktionsoptimierung; Oberflächenzahl reduzieren, Texturproduktion und Kosten am Zielprofil prüfen |
| LOD im Rennen | Drei Distanzstufen sowie Rückwechsel bei Bewegung ohne störende Silhouetten- oder Farbsprünge |
| UI und Darstellung | Tatsächliche Garage-/Kartenintegration, reproduzierbare Ansichten mit Quellenrevision, kleine Breiten und Textvergrößerung prüfen |
| Android | Gerätemessung von Bildzeit, Speicher und Erwärmung auf Fold7 und einem mittleren Gerät; keine Umdeutung von Software-GL-Zeiten zu Telefon-FPS |

Diese Gates begrenzen die Pilotfreigabe. Im hier geprüften isolierten Pilot- und Skalierungspfad wurde nach den beiden nachgeprüften Korrekturen kein weiterer konkreter Blocker festgestellt.
