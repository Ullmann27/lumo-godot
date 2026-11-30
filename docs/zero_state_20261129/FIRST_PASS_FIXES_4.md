# Erster vollständiger Durchgang – Korrekturen, Checkpoint 5

Stand: 29. November 2026. Vorgänger: `9b6aa0a68200891326888cd5f17ea4dcf855e4f9`.
Der erste gemeinsame Abschluss ist noch nicht erreicht. Die vom Nutzer verlangten
**drei zusätzlichen vollständigen Durchgänge** haben deshalb noch nicht begonnen.

## Was dieser Kandidat konkret korrigiert

| Bereich | Beobachteter Fehler oder offene Integration | Änderung und erforderlicher Nachweis |
|---|---|---|
| Lernwelt verlassen | Der tatsächliche 9b6-CI-Lauf erreichte nach `super._layout()` noch die Unterklasse, obwohl die Szene nicht mehr im Baum lag. `get_viewport()` war null. | Lernwelt und Kameradirektor prüfen ihren Lebenszyklus selbst. Sieben zusätzliche echte Szenen-/Signalprüfungen bleiben im Safe-Area-Test. Erneute Engine-Ausführung auf diesem Kandidaten ist erforderlich. |
| Sternenkompass / Minikarte | Originalbilder des QA-Standes 4ce5 zeigten den Kompass hinter bzw. unter der Minikarte. Die bisherige Minikartenberechnung berücksichtigte seine gemalte Fläche nicht. | Die Minikarte reserviert den maximalen Ring und die tatsächliche Ergebnisplakette. Die Reservierung bleibt während der Animation konstant; bei Ende wird sie freigegeben. Die Kompassgeometrie bleibt innerhalb des sicheren HUD-Randes. Die Fahrknöpfe werden dafür nicht verkleinert. |
| Koordinaten | Der Item-Knopf liefert Canvas-Koordinaten; das HUD zeichnet lokal innerhalb der Safe Area. Die Kamerabahn liefert dagegen Viewport-Koordinaten. | Der Knopf wird mit der inversen globalen HUD-Transformation umgerechnet, die Kamerabahn mit der inversen Transformation einschließlich Canvas. Der unabhängige Review hat diese Unterscheidung geprüft. |
| Bestandswelten | Zehn begrenzte Material-/Formänderungen aus 4ce5 waren im gemeinsamen Stand noch nicht enthalten. | Geformte Dünen, Kristallflächen, Materialabschluss der sechs betroffenen Welten und gezieltes Winter-Eis werden integriert. Keine Apex-r3-Routen-, Rekord-, Kamera- oder Laufzeitquelle wird pauschal ersetzt. |
| Winter-Bildlücke | Das betrachtete Winterbild lag bei 901,52 m, vor der Eiszone bei 940 m. Es belegt deren Kontaktmaterial nicht. | Eine zusätzliche Aufnahme erfolgt innerhalb der tatsächlich geplanten Eiszone während derselben vollständigen ersten Fahrt. Spieler-/Rivalen-Grip auf Eis und trockene Ausweichspur werden zugleich geprüft. |
| Bildprovenienz | Im echten 9b6-Apex-Artefakt überschrieben Abschnitt `start`/`finish` und Rennstart/-ziel dieselben PNG-Namen. 24 Beobachtungen hatten nur 22 eindeutige Bilddateien. | Eindeutige Abschnittsnamen, nummerierte wiederholte Fixture-Starts und strikter Überschreibschutz für PNG und Video-JPG. Die bestehenden acht Loopbilder und Headless-Zählregeln bleiben erhalten. |
| Prüfungsausführung | Vier vorhandene Prüfworkflows starteten für diesen Integrationskopf nicht über den Draft-PR. | Der exakt benannte Integrationszweig wird zusätzlich als Push-Auslöser aufgenommen. Kein bisheriger Test oder Grenzwert entfällt. Der tatsächliche Renderer erhält einen eigenen HUD-Job. |

## Präzise Abnahme des Kompasses

Der erweiterte `mobile_safe_area_regression.gd` verwendet die echte Produktionsszene.
Er prüft sieben Bildschirm-/Dichte-/Inset-Konfigurationen, jeweils mit normaler und
reduzierter Bewegung, in den drei Zuständen Auswahl, Ergebnis und Ende: **42 Beobachtungen**.

Die Fixture führt `_update_item_experience` und `_update_item_hud` mit positiven
Schritten von höchstens 1/60 Sekunde aus. Sie prüft die realen Timerabschlüsse,
unverbrauchte Item-Ladungen, die richtige Zuordnung des Item-Knopfs, stabile
Minikartenlage während der Animation, freie Ring-/Namensflächen und die Rückkehr
der normalen Karte. Die bestehenden 48-dp-, Safe-Area- und Lifecycle-Gates bleiben.

Bei echter Renderausführung entstehen zwölf zusätzliche Kompass-Originalbilder:
zwei ausgewählte Oberflächen × zwei Bewegungsmodi × drei Zustände. Die vorhandenen
Safe-Area-, Minikarten-, Sprunghilfe- und Countdownbilder bleiben vorgeschrieben.
**Diese Beschreibung ist ein ausführbarer Prüfplan, noch kein PASS dieses neuen Kandidaten.**

## Was am Vorgänger tatsächlich bestanden wurde

Reference-Run `46310676466` auf `9b6aa0a`:

- Apex-Job `141496118368`: vollständige Fahrt, 156,4167 simulierte Sekunden,
  16 Kontrollpunkte und 0 Rettungsresets; Job einschließlich Video-Provenienz erfolgreich.
- Tiefenrausch-Job `141496118400`: vollständige Fahrt, 205,3000 simulierte Sekunden,
  16 Kontrollpunkte und 0 Rettungsresets; Job erfolgreich.
- Legacy-Job `141496118450`: alle 18 Bestandsstrecken, jeweils 16 Kontrollpunkte
  und 0 Rettungsresets; Job erfolgreich.
- Mechanics-Job `141496118459`: mehrere Komponenten bestanden vor dem echten
  Lernwelt-Lifecyclefehler. Die nachfolgenden Schritte wurden dadurch nicht ausgeführt.
  Details: `../quality_refresh/evidence/reference_components_9b6a_20261129.json`.
- Der Driver-BVH-Job blieb rot. Der Reference-Gesamtlauf ist deshalb **nicht grün**.
- Audio-Run `46310676461` auf demselben 9b6-Kopf war erfolgreich.

Die zwei überschriebenen Apex-Abschnittsbilder sind ausdrücklich **nicht akzeptiert**.
Die Fahrdaten bleiben davon getrennt. Die neue Winteraufnahme, der neue Kompass
und die begrenzten Legacy-Materialänderungen brauchen ihren eigenen gemeinsamen Lauf.

## Sichtbare Belege und ihre Grenzen

Zwölf originale, unveränderte 1280×720-PNGs aus dem QA-Run `46306611283`,
Commit `4ce5a11c18e406ce9aa830e2c1240ba230ae04e9`, wurden tatsächlich angesehen.
Archivgröße, SHA256, ZIP-CRC und Original-Git-Blobs wurden geprüft.
Bilder und Einzelbefunde stehen unter `../quality_refresh/evidence/legacy_interiors_4ce5/`.

Sichtbar sind geformte Dünen, beleuchtete Kristallflächen und unterscheidbare
Labor-, Wald-, Winter- und Weltraumkulissen. Das ist kein vollständiger Grafik-PASS
für alle 18 Welten und keine Android-FPS-Messung. Die Winter-Kontaktfläche und die
Kompassüberdeckung bleiben bis zu den neuen Originalaufnahmen offen.

Die historischen Comet-v2-Rohbelege sind unter
`evidence/driver-clearance/historical-comet-v2/` gerettet. Ihr damaliger enger
Nahmodell-Prüfstand wird nicht auf heutige Far-Modelle oder die Flotte übertragen.
Der diagnostische Lauf `46312777917` auf `61fd663402131e8674011633989c90b90026e5f5`
bestand 19 Surface-, 20 Export-, 5 Writer- und 8 Builder-Fixtures; der gesamte Job
scheiterte an einem separaten Far-Test. Die echte Flotten-/LOD-Abnahme bleibt offen.

## Arbeitsumgebung und Reproduzierbarkeit

Nach dem Executor-Neustart existierten 126 zuvor ausgelagerte Originalassets nur
noch als Verweise auf fehlende eigene temporäre Dateien. Auch ein lokales
Git-Objekt fehlte. Der erste lokale Importaufruf brach deshalb bereits beim
Quell-Snapshot ab und startete keine Engine. Dies wird als Wiederherstellungsproblem
dokumentiert, nicht als bestandener oder fehlgeschlagener Spieltest.

Die fehlenden Originalbytes werden ausschließlich aus ihren bekannten Repository-
SHAs wiederhergestellt. Die Engine meldet `4.6.3.stable.official.7d41c59c4`.
Die verbindliche gemeinsame Abnahme erfolgt zusätzlich auf dem vollständigen
neuen Remote-Commit. Die fünf Workflowdefinitionen wurden als YAML gelesen,
der ausdrückliche Integrationsauslöser geprüft und alle 21 bisherigen
`run_acceptance`-Fälle erhalten; vier weitere Fälle kommen hinzu.

## Noch offene gemeinsame Abschlussbedingungen

1. Frischer gemeinsamer Engine-/Rendererlauf einschließlich Lernwelt, 42 Kompass-
   Beobachtungen, Countdown, Sprunghilfe, Rivalen-LOD, Hafenrouten, Extremfahrten,
   acht Loopansichten, Winter-Eis und aller 18 Altwelten.
2. Reale Fahrerfreiräume und Haut-/Lack-/Nahtnachweise der neuen Fahrzeugableitungen,
   alle erforderlichen LODs innerhalb ihrer unveränderten Budgets und tatsächliche
   Distanzbilder. Noch keine neue Kandidatenfamilie wurde als fertige Flotte registriert.
3. Endgültiger nativer Pin, passende Hostversion/Requests, PCK-Bindung und Android-
   Tour auf dem danach vollständigen Stand. Host-Änderungen und ihre 17 Cleanup-
   Tests liegen im separaten Repository `Ullmann27/lumo-lernen`.
4. Der vierte ursprüngliche Lumo-Chat bleibt nachprüfbar offen. Drei Lumo-Aufträge
   sind identifiziert; der zusätzlich gefundene Imparathen-Auftrag ist ausdrücklich
   kein vierter Lumo-Auftrag. Die bisherigen Produktionsaufträge für weitergehende
   Konzepte werden nicht als bereits fertig implementierte Serienassets bezeichnet.
5. Nach dem ersten vollständigen Abschluss folgen die ausdrücklich verlangten
   **drei weiteren Durchgänge** mit erneutem Auftrags-/Code-/Funktionsabgleich.
   Bisher absolvierte zusätzliche Durchgänge: **0**.
