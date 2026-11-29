# Fahrer, offene Karosserie und eindeutige Detailstufen – tatsächlicher Stand vom 29.11.2026

## Comet: aktueller numerischer Teilnachweis

Der separat geprüfte Comet-Kandidat besteht mit Godot **4.6.3.stable.official.7d41c59c4** die aktuelle sichtbare Körper-/Schweifprüfung und die Prüfung der realen Sitz- und Pedalflächen in **neun Zuständen × drei Detailstufen = 27 Kombinationen**. Es gibt keine erfassten Körper-/Schweifschnitte, keine eingeschlossenen Körper-/Schweifvertices und keine ungestützten ausgewählten Kontaktpunkte. Das ist keine Freigabe der gesamten Flotte oder des Fold7.

Die tatsächlichen unteren sichtbaren Schuhpunkte liegen rund **2,9998–3,0013 mm** über ihren Pedalen. Der gemessene Sitzabstand reicht von rund **8,0 mm** in der normalen Sitzhaltung bis **30,46 mm** im geprüften Jubel. Es wurden die vorhandenen Grenzwerte und die unabhängige Dreiecksprüfung beibehalten.

Die Erfassung verwendet die echten importierten Render-Arrays ohne Koordinatenrundung. Der erste lokale Erfassungsversuch hatte eine in der engeren Harness-Auswahl fehlende, dynamisch geladene Original-Roster-JSON. Dieser Versuch bleibt getrennt dokumentiert. Erst die nach exakter Wiederherstellung vollständig fehlerfreie Erfassung wurde für den neuen Clearance-Bericht verwendet.

Nachweise:

- [Originale Kompressionskontrolle](evidence/driver_df1_original/): unveränderte Ausgangsberichte aus dem tatsächlichen df1-Review.
- [Neue eindeutige LOD-Verantwortung](evidence/driver_explicit_lods_20261129/explicit_lod_owner.json).
- [Aktueller Clearance-Originalbericht, verlustfrei komprimiert](evidence/driver_explicit_lods_20261129/current_clearance.json.gz).
- [Aktuelles vollständiges Erfassungsmanifest, verlustfrei komprimiert](evidence/driver_explicit_lods_20261129/current_engine_skin_captures.json.gz).
- [Tatsächliche Befehle, Prozessausgänge, Laufzeiten und RSS](evidence/driver_explicit_lods_20261129/execution.json).

Die beiden gzip-Dateien enthalten bytegleich die Original-JSONs. Der Clearance-Bericht hat unkomprimiert 1.299.039 Bytes und SHA256 `ff826bed2cdcc9a3f87555d002564fd2ee365f50503465b68cdd8dd10b87a873`. Das Erfassungsmanifest hat 5.731.388 Bytes und SHA256 `beed527fad4e81489c079c954c7fdcf035f8703ba1c068cd26bf22a2c2c35bd4`. Das Manifest referenziert rohe Dreieckspuffer; es enthält diese Binärdateien nicht selbst.

## Zwei getrennt belegte Importentscheidungen

Der ursprüngliche df1-Vergleich wies nach, dass die Kompression die gemeinsamen Materialränder der geöffneten Hüllen auseinander quantisierte. Nur für die drei neuen Comet-Hüllen wurde daraufhin `meshes/force_disable_compression=true` aktiviert. Die Grundpuffer wuchsen dabei insgesamt um **1.102.488 Bytes**; das ist keine kostenlose Speicheränderung und keine Android-Leistungsmessung.

Die spätere, jetzt tatsächlich ausgeführte Kontrolle änderte ausschließlich `meshes/generate_lods=false`. Die bereits ausdrücklich erstellten Nah-, Mittel- und Fernhüllen sind damit ihre einzigen Hüllen-Detailstufen. Die tatsächlichen internen Index-LOD-Einträge wechselten je Materialfläche von **[4,6] / [2,2] / [0,2]** auf **[0,0] / [0,0] / [0,0]**.

Die Quell-GLBs, materialgetrennten orientierten Float32-Grunddreiecke und ihre geschlossenen Grenzen blieben dabei exakt erhalten. Die Grundpuffer blieben bei **2.217.524 / 418.704 / 260.856 Bytes**. Die Prüfung behauptet keine neue Messung der gesamten GPU-Speicherbelegung.

Der lokale Änderungsimport dauerte 31,49 s bei gemessenen 891.684 KiB Spitzen-RSS. Die fehlerfreie 27er-Erfassung dauerte 5,82 s bei 266.264 KiB; die unabhängige Blender-BVH-Prüfung 25,78 s bei 301.732 KiB. Das sind Arbeitsprozessmessungen unter Linux/x86_64, keine Bildzeiten des Spiels.

## Sichtprüfung und tatsächliche Rennkamera

Aus dem unveränderten df1-Originalartefakt wurden bislang **25 der 108 Studioansichten** persönlich geprüft. Sie zeigen den geöffneten Innenraum, Hände am Lenkrad und die tatsächliche Pedalzone. Die weiße Schweifspitze verliert im damaligen Studiolicht sichtbar Detail; die ferneren Hüllen wirken in Nahansichten facettiert. Der tatsächliche LOD-Wechselabstand und der neue Import ohne interne LODs benötigen eigene aktuelle Ansichten.

Die alten weißen Driftkeile und großen Boostformen wurden als separate Effekte identifiziert. Der neue Comet-Rennkamera-Kandidat erhält die aktuellen zuständigen Vehicle-/DriveFX-/Shaderdateien. Die früheren R02-Dateien überschreiben diese nicht.

Der [exakte getrennte Rennkamera-Overlay](evidence/driver_explicit_lods_20261129/race_candidate_overlay.json) benennt alle 24 benötigten Dateien mit Bytes und SHA256. Er aktiviert nur die Comet-Hüllenfamilie über deren gemessene Fit- und LOD-Registries. Die gemeinsamen neuen Sitz-/Kontrollhooks können auch andere angezeigte Fahrzeuge betreffen; deren Auftreten ist keine Abnahme. Eine neue echte R02-Rennaufnahme ist hier noch nicht als geprüft vermerkt.

## Die weiteren 23 Varianten

Alle 24 Originalquellen sind in der separaten Donorkopie gegen die bereits gebundenen Ausgangs-Hashes geprüft. Für die weitere Bearbeitung wurden anschließend **neun aktuelle Original-Lumo-Posen auf jeder der drei tatsächlichen mechanischen Plattformen** erfasst: Comet, Glider und Aurora GT/Turbo. Dieser neue 27er-Datensatz ist vollständig und fehlerfrei; er zertifiziert die ursprünglichen Hüllen nicht.

Die daraus erzeugten aktuellen Körper-/Fußraumvolumina wurden mit den ursprünglichen gemessenen Volumina vereinigt. Originale Bereiche bleiben erhalten. Die korrigierte sichtbare Fersen-/Schuhform erweitert den gemessenen Fußraum gegenüber der historischen Hüllform in Fahrtrichtung um etwa 9,6–10,7 cm. Das beschreibt eine tatsächliche Volumendifferenz, keine bereits festgestellte Kollision jeder Karosserie.

Der kleine Vereinigungslauf benötigte 2,91 s und 245.144 KiB Spitzen-RSS in Blender 4.3.2. Das Ergebnis `driver_passage_r03_current_controls` ist ein neuer Authoring-Eingang für alle 24 Designs. Die historische Ausgangsspezifikation bleibt durch ihren eigenen SHA gebunden; die 27 frischen Donorposen haben eine getrennte Provenienz.

| ID | Name im Katalog | Mechanische Basis | Individuelle Hüllenarbeit | Tatsächlicher neuer Status |
|---|---|---|---|---|
| `comet` | Comet | comet | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R02: 27/27 numerisch; R03 noch nicht gebaut |
| `boru_rally` | Boru Rally | comet | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `nala_comet` | Nala Comet | comet | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `zuri_volt` | Zuri Volt | comet | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `terra` | Terra | comet | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `koloss` | Koloss | comet | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `glider` | Glider | glider | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `gecko_velo` | Gecko Velo | glider | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `noa_tide` | Noa Tide | glider | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `iva_aurora` | Iva Aurora | glider | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `turbo` | Aurora GT | turbo | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `blitz` | Blitz | turbo | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `phantom` | Phantom | turbo | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `stella` | Stella | turbo | Eigene Meshy-Nahhülle + zwei eigene Ableitungen | R03 noch nicht gebaut/geprüft |
| `kupferpfeil` | Kupferpfeil | comet | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `duenenspur` | Dünenspur | comet | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `schneewacht` | Schneewacht | comet | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `kristallfalter` | Kristallfalter | glider | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `hafenflitzer` | Hafenflitzer | glider | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `glutstrom` | Glutstrom | turbo | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `wolkenkurier` | Wolkenkurier | glider | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `mooslaeufer` | Moosläufer | comet | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `mondsprint` | Mondsprint | turbo | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |
| `werkmeister` | Werkmeister | comet | Drei vorhandene Fleet-Hüllen | R03 noch nicht gebaut/geprüft |

Jede Meshy-Hülle erhält ihre eigene Einpassung und aus genau ihrer geöffneten Nahhülle abgeleitete LOD1/LOD2. Die zehn Fleet-Designs behalten ihre jeweils drei eigenen benannten Hüllen; ihre Öffnungen werden einzeln daraus erzeugt. Die gemessenen Glider-/Turbo-Körperräume ersetzen keine Comet-Pose durch eine angenommene Kopie.

Bislang ist für keine der übrigen Varianten ein zusätzlicher manueller Pose- oder Schweifwinkel als erforderlich nachgewiesen. Das bedeutet ausdrücklich nicht, dass die Standardlösung bereits überall bestanden hat. Ein konkret fehlschlagender Export, Kontakt oder Bildbefund bestimmt die nötige individuelle Korrektur.

Der nächste tatsächliche Hüllenlauf ist ein begrenzter Glider-Kandidat. Danach folgen die übrigen Designs einzeln beziehungsweise als nachvollziehbare mechanische Gruppen. Jede Variante benötigt ihre eigenen 27 aktuellen Geometriezustände und Ansichten. Der historische rote Gesamtflottenbefund wird erst durch passende neue Einzelbelege ersetzt.

## Verbleibende Abnahme

Noch offen sind die aktuellen vollständigen Studioansichten und die normale R02-Rennkamera, die erzeugten und geprüften übrigen Hüllen, kontinuierliche Animationen und Ausrüstungskombinationen sowie die tatsächlichen Zielgerätmessungen. Der neue Kandidatenworkflow bindet die gemessene Float32-/LOD-Regel vor die aktuelle Körper-/Schweif-/Auflagenprüfung. Die neu verdrahtete komplette Flottenpipeline und der Zusammenbau dreier echter Flottenresultate wurden noch nicht ausgeführt.

Die GitHub-Actions-Runner sind aktuell durch den tatsächlich gemeldeten Kontorechnungsstatus blockiert. Verfügbare lokale Prüfungen werden separat fortgeführt; ausgeführte lokale Ergebnisse werden nicht als Cloudausführung oder Fold7-Messung bezeichnet.

Weitere Originalbelege: [Einzelstatus aller Designs](evidence/driver_platform_operands_20261129/fleet_status.json), [aktuelle R03-Volumina](evidence/driver_platform_operands_20261129/r03_driver_clearance.json), [unveränderte Donor-Erfassungsmetadaten](evidence/driver_platform_operands_20261129/current_operand_donors_captures.json.gz), [lokale Prozessprotokolle](evidence/driver_platform_operands_20261129/execution.json).
