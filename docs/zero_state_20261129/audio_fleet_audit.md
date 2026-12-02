# Audio- und Flottenprüfung · 29. November 2026

## Geltung und Quellen

Diese Prüfung gehört zum isolierten Nullstand-Integrationskandidaten auf Basis `be83771b` (derselbe Git-Baum wie der lokale Merge `4410e01c`). Main wurde nicht geändert. Die ursprünglichen Quellen von PR #233, #234, #235 und #236 wurden zusammengeführt; dieser Bericht erklärt die tatsächlich beobachteten Audio- und Fahrzeugbefunde.

Die lokale Ausführungsumgebung wurde nach den abgeschlossenen Audioprüfungen unerreichbar und anschließend ausdrücklich als `unavailable` gemeldet. Deshalb wurden die zwei überschaubaren Runtimeänderungen aus der festen GitHub-Basis und der zuvor gelesenen lokalen Toolausgabe wiederhergestellt. Hier werden weder nicht mehr abrufbare Logdatei-Hashes noch erfolgreiche Geometrie-, Renderer- oder Gerätetests erfunden.

## Fertig ausgeführte Audioänderung

In `scripts/games/kart_audio.gd` ergänzt die kanonische Thementabelle:

- `apex_lagune` → `coast`
- `tiefenrausch` → `mountain`

Der Recovery-Zweig enthielt bereits Sonderumleitungen in `play_track()` auf Sonnenhafen beziehungsweise Bergwelt. Diese bleiben unverändert. Der konkrete Integrationsfehler war die fehlende explizite Abdeckung beider Katalog-IDs in `MUSIC_THEMES`; für den kombinierten Recovery-Stand wird deshalb kein zuvor tonloser Kurs behauptet.

Vorlage: Git-Blob `e070e377b7b85ce643c31a733fee3e1a1b70d67b`.
Gesicherte Änderung: Git-Blob `09151a7aeb5c49c3a65fbe95f3e5eeee56d97e15`.

Die Produktionsprüfung `tools/run_kart_audio_checks.py` lief vollständig mit **Godot 4.6.3.stable.official.7d41c59c4**. Sie kopiert die wirklichen Produktionsskripte und Audiodateien in eine isolierte Fixture, importiert sie, prüft den nativen Mixer und exportiert anschließend ein PCK. Dieselben Tests laufen erneut aus diesem PCK in einem leeren Arbeitsverzeichnis. Das Skript prüft auch unveränderte Produktions-/Importeingaben.

| Prüfung | Lose importierte Ressourcen | Exportiertes PCK |
| --- | --- | --- |
| `kart_sample_motor_regression.gd` | PASS, 302 Checks, 0 Fehler | PASS, 302 Checks, 0 Fehler |
| `kart_music_refresh_regression.gd` | PASS, 238 Checks, 20 Kurse, 3 Parcours, 0 Fehler | PASS, 238 Checks, 20 Kurse, 3 Parcours, 0 Fehler |
| `kart_workshop_motor_voices.gd` | PASS | PASS |

Zusätzlich bestanden alle **7 Sampledatei-Tests**. Der Runner endete mit:

`[KartAudioChecks] PASS: actual sources, PCM, music and exported PCK verified`

Die beim Test angelegten Belege lagen unter `/tmp/lumo-nullstand-20261129/audio-proof/`, darunter `source-bindings.json`, `summary.json`, Import-/Exportlogs und sechs native Testlogs. Sie waren nach dem Umgebungsverlust nicht erneut lesbar. Die Tabelle dokumentiert die unmittelbar zuvor aus den Toolausgaben abgelesenen Resultate. Für eine dauerhaft abrufbare neue Log-/Quellenbindung wird dieselbe Suite in der CI des gesicherten Kandidaten wiederholt.

Dies ist eine echte native PCM-/Musik-/PCK-Prüfung. Sie bestätigt keinen subjektiven Hörtest, keine Android-Gerätemessung und kein vollständiges gefahrenes Rennen.

## Reparatur der verschwundenen Brems- und Neonflächen

Die tatsächliche Flottenprüfung von PR #236 auf `b69baef6e11c05cf33900039786d4e2a92d9248d` scheiterte dreimal an `Brake state reaches the actual imported rear lenses`; anschließend trat beim Zugriff auf die nicht mehr sichtbare Neonfläche ein Nullzugriff auf. Der Fehler ist im [Flottenlauf 46289068157](https://github.com/Ullmann27/lumo-godot/actions/runs/46289068157) dokumentiert. Die vorherige reine Meshy-Regressionssuite hatte trotzdem 1495 Checks ohne Fehler gemeldet.

Ursache: Beim erfolgreichen Einbau einer vollständigen Meshy-LOD-Familie wurde die ganze bisherige Karosserie ausgeblendet. In derselben importierten Meshressource liegen jedoch auch die separat gesteuerten Materialien `RearBrakeLens` und `InsetCyanLens`.

Die Reparatur in `scripts/games/kart_production_vehicle.gd` kopiert aus jeder importierten LOD-Ressource ausschließlich diese beiden echten Lichtflächen. Alle übrigen Flächen werden aus dieser Kopie entfernt. Die neuen Feedback-Meshes behalten den ursprünglichen Transform und werden in die vorhandene LOD-Umschaltung aufgenommen. Die vorhandene Materialverwaltung liefert weiterhin je Fahrzeug eigene Brems-/Neonmaterialien, die über dessen drei LODs geteilt werden. Die frühere komplette Karosserie bleibt bei aktiver Meshy-Familie ausgeblendet.

Vorlage: Git-Blob `a711fbd56bc5f62f2addf7844a8e5916049e86a6`.
Gesicherte Reparatur: Git-Blob `995c86f94b27ade010a8715a696cb6d938a43dad`.

**Prüfstatus dieser Reparatur in dieser Sitzung:** Code und Ursache geprüft; die vollständige neue native Flottenausführung wurde vor dem Verlust der lokalen Umgebung nicht abgeschlossen. Ein neues CI-Ergebnis ist erforderlich.

Die bestehende `scripts/tests/kart_meshy_assets_regression.gd` wurde deshalb um echte Ressourcenprüfungen erweitert:

- Alle 14 Meshy-Designs und alle drei LODs müssen genau die beiden ursprünglichen Lichtflächen besitzen.
- Vertices, Indizes und alle übrigen ArrayMesh-Attribute müssen mit den importierten Flächen übereinstimmen.
- Transform, LOD-Sichtbarkeit und gemeinsame Materialidentität innerhalb einer Fahrzeugfamilie werden geprüft.
- Losgelassene und volle Bremse müssen an der tatsächlich ausgewählten Fläche 0,35 beziehungsweise 2,6 Emissionsenergie erzeugen.
- Drei unabhängige Lack-/Neonkonfigurationen prüfen die Werkstattfarbe an jedem LOD.

Testvorlage: Git-Blob `ef7f89bd17d36765469bc69a97940730e2cf4c32`.
Erweiterte Suite: Git-Blob `3e280c2e190e307ed8e408a9b72f7f485ffd8015`.
**Diese neue Testerweiterung wurde nach dem Executorverlust geschrieben; ihre native Ausführung ist ausdrücklich noch offen.** Die bisherige Produktionsregression bleibt unverändert erhalten und prüft den ursprünglichen Brems-/Neonfehler zusätzlich.

## Offene Geometrieblockade: kein Nullstand

Die vorhandene vollständige Fahreraufnahme enthält 648 Stichproben: 24 Designs × 9 Posen × 3 LODs. Die unabhängige BVH-Auswertung meldet **1201 Fehlerbefunde** durch Schweif-/Karosseriedurchdringungen beziehungsweise eingeschlossene Schweifvertices. Das sind Fehlerbefunde, nicht 1201 verschiedene Fahrzeuge. Alle 72 Design-/LOD-Kombinationen sind betroffen. Für Comet wurden im sitzenden Zustand beispielsweise 332, 533 und 460 Flächenschnittpaare für die drei LODs beobachtet. Die vorhandenen Hand-/Fußkontaktwerte erklären diese Karosseriefehler nicht.

Recovery enthält einen echten, quellhashgebundenen Tail-Passage-Builder:

- `tools/lumo_kart_art/review/build_tail_passage.py`
- `tools/lumo_kart_art/review/gltf_mesh_geometry.py`
- `assets/kart/production/tail_passage/r01_clearance.json`
- `tools/lumo_kart_art/review/verify_tail_passage_export.py`
- `scripts/tests/kart_tail_fleet_capture.gd`
- `tools/lumo_kart_art/review/verify_tail_fleet.py`

Der R01-Builder leitet einen realen Ausschnitt aus 26 Stützebenen um die tatsächlich gemessene Original-Lumo-Schweifhaut ab. Die Quellen werden über Hashes geprüft; die GLB-Geometrieschreibschicht erhält die ursprünglichen Materialdefinitionen und eingebetteten Bildbytes. Die Recovery-Änderung hatte jedoch keine vollständig registrierte neue Flotten-GLB-Familie geliefert. Einzelne separat vorhandene Comet-Kandidaten waren lediglich offline geprüft. Für die neuen 14 × 3 Meshy-LODs fehlen weiterhin vollständige passgenaue Ableitungen samt Runtimeabnahme.

Zusätzlich wurde die neuere, noch unabhängig bearbeitete Fullbody-Erweiterung kritisch erprobt. Sie ergänzt gemessene Sitz-/Kopf-/Fußraumvolumen aus dem Originalcapture des Quellstands `08e2799`, Workflow `46280289667`. Dessen Capture-SHA256 ist `3163c9ecd83b6c4372fd8bd8774c2e2d91f5a013c192425bd7cc293f8cdf090c`. Die aktuelle Sitzadapterdatei und `kart_vehicle.gd` waren mit diesem gemessenen Stand byteidentisch.

Die erste echte Comet-Ableitung scheiterte bereits beim Aufbau eines Clearance-Operanden:

`Invalid measured clearance operand: vertices=98, faces=92, boundary_edges=116, nonmanifold_edges=116`

Diese Ableitung wurde verworfen; keine unvalidierte neue GLB und keine Umgehung der Material-/LOD-Grenzen wurde aktiviert. Die genaue Ursache zwischen Hüllenerzeugung, Float32-Koordinaten, Vertexverschweißung und Dreiecksbereinigung war beim Umgebungsverlust noch nicht abschließend isoliert. Es wird deshalb keine bewiesene Indexkorrektur behauptet.

Die neuen Fullbody-Skripte beziehungsweise unvollständigen Derivate werden nicht als fertige Runtime-Reparatur übernommen. Erforderlich bleiben: ein nachweislich geschlossen rekonstruierter Operand, getrennte Ableitungen für alle 24 Designs und die vollständigen 14 Meshy-LOD-Familien, erhaltene Originalquellen/Materialien, eingehaltene 8000-/3000-Dreiecksbudgets, erneute echte Godot-Skinaufnahmen, BVH-Prüfung und sichtbare Fahr-/Garagenkontrolle.

## Wiederholbare Prüfpunkte

Die bestehenden Einstiegspunkte sind:

- Audio: `python3 tools/run_kart_audio_checks.py --godot /pfad/zur/Godot-4.6.3-Binary --output exports/zero-state-audio`.
- Native Ressourcen: `res://scripts/tests/kart_meshy_assets_regression.gd` und `res://scripts/tests/kart_production_vehicle_regression.gd`.
- Originalfahreraufnahme: `res://scripts/tests/kart_tail_fleet_capture.gd` mit allen 24 Designs, 9 Posen und 3 LODs.
- Unabhängige Geometrieprüfung: `tools/lumo_kart_art/review/verify_tail_fleet.py` unter Blender 4.3.2 auf den neu aufgenommenen Binärdaten.
- Flottenbilder: bestehender `kart_nextgen_fleet_capture.gd`-Workflow.

**Der Nullstand ist noch nicht erreicht.** Audio ist nativ einschließlich PCK geprüft; Brems-/Neonreparatur und zugehörige erweiterte Tests sind gesichert und warten auf die neue CI-Ausführung. Die nachgewiesenen Fahrer-/Karosserieprobleme sind weiterhin ein eigener offener Abnahmepunkt.
