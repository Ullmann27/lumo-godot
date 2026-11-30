# Fahrer-/Schweiffreiraum: Befund und unterbrochener Entwurf, 30.11.2026

**Status: Produktfehler nachgewiesen. Keine Gesamtfreigabe und kein freigegebener Geometriekandidat.**

## Tatsächlich abgeschlossene Prüfung

Die frische Godot-4.6.3-Erfassung enthält alle 24 Fahrzeugdesigns, neun echte Fahrerposen und drei Detailstufen: 648 Samples. Der unveränderte Blender-4.3.2-BVH-Prüfer untersuchte die jeweils sichtbaren Fahrzeugflächen sowie alle 34.320 Dreiecke des tatsächlich ausgewerteten Originalfahrers einschließlich anatomischer Übergänge. Alle 648 Samples haben mindestens einen Fehler; der Prüfer meldete 2.457 Einzelverletzungen. Dies sind tatsächliche Fahrer-/Karosserie- und Schweifüberschneidungen beziehungsweise offene Fahrerhüllen.

Die unabhängigen Kontaktgrenzen bestehen: maximal 0,980442 mm Handfehler, 0,000537 mm Fußfehler und 0,004566 mm Sohlenfehler. Freie Schweif-/Körper-Selbstkontakte sind in allen Samples null. Ein solcher Kontakt-Teilerfolg hebt die Karosseriefehler nicht auf.

`full-fleet-bvh-summary.json` enthält 72 Zeilen für alle Designs und LODs, neun Samples pro Zeile, Maxima/Minima, ursprüngliche Quellhashes und Prüfhashes. `tail-fleet-bvh.log.gz` enthält das vollständige unveränderte Prüfprotokoll; sein entpackter SHA-256 ist `b4c5976b0838cb937b74f8e31f0fcbcd4e0b78172eb912c39ed191437b3f81f2`. Die Rohgeometrie unter /tmp ging bei einem erneuten Laufzeitneustart verloren und muss für eine Wiederholung neu erfasst werden.

## Beziehung zur vorhandenen R03-Reparatur

Alle 648 frisch erfassten Original-Skin-Dateien und alle 48 ursprünglichen Fahrzeugquellen stimmen mit der Provenienz des vorhandenen R03-Freiraumprofils überein. `r03-source-comparison.json` hält diesen Vergleich fest. Der R03-Umschlag ist damit für diese gemessenen Posen relevant. Die alten Archiv-, Manifest- und 8.000/3.000-Meshy-LOD-Pins ersetzen die aktuellen Quellen und 14.000/12.500-Budgets nicht. In dieser Runde wurden keine dieser Produktionsregeln geändert.

## Konkreter Kupferpfeil-Befund

Die Original-LOD0/LOD1 sind geschlossen. LOD2 enthält sieben bereits ursprünglich offene Kühlerlamellen mit je zwei Dreiecken und vier Randkanten. Der alte Generator führt den ganzen gemischten Körper einer Volumen-Boolean-Operation zu. Er scheitert anschließend mit 94 offenen und 876 nichtmannigfaltigen Kanten. Der Fehler wurde mit unveränderten Originaldateien reproduziert; die Originalquellen wurden nicht überschrieben.

| Kupferpfeil | LOD0 | LOD1 | LOD2 |
| --- | ---: | ---: | ---: |
| Maximale Schweif-/Fahrzeug-Dreiecksüberschneidungen | 652 | 567 | 503 |
| Maximale Fahrer-/Hüllen-Dreiecksüberschneidungen | 1.381 | 1.222 | 1.094 |
| Maximale enthaltene Fahrervertices | 1.903 | 1.894 | 1.845 |

## Gesicherter Arbeitsentwurf

Die vier Dateien in `in-progress-code/` sind vollständige, inaktive Quellkopien. Ihre zusätzliche `.txt`-Endung verhindert versehentliches Einlesen durch Godot oder Test-Discovery. `authoring-existing-files.patch` zeigt Änderungen an den beiden vorhandenen Generatoren. Ihre Rückführung in aktive Werkzeugpfade erfordert die ausstehenden Prüfungen. Dieser Checkpoint aktiviert weder einen neuen Fahrzeugkörper noch einen neuen Produktionsloader.

Der Entwurf trennt Originalteile anhand ihrer tatsächlichen Topologie. Geschlossene Teile werden separat geschnitten; ursprüngliche offene Lamellen erhalten über den vorhandenen Thin-Panel-Pfad eine begrenzte innere Wand von 4 mm. Verzweigte oder nichtmannigfaltige Quellverbindungen, degenerierte Dreiecke, NaN und unbelegte Gesamtentfernung werden abgewiesen. Entfernte komplette Teile müssen nachweislich vollständig innerhalb eines einzelnen konvexen Freiraumvolumens liegen.

Eine erste Fassung bestand acht gezielte Tests, einschließlich der sieben echten Kupferpfeil-Lamellen, unveränderter Originalarrays und negativen Geometriefällen. Das beiliegende Testprotokoll gehört zu dieser Fassung. Danach wurde die Außenrandprüfung präzisiert: Der zulässige gemessene Fahrerausschnitt entfernt am Sitzrand 17,665803 mm in der Höhe. Die letzte Entwurfsfassung erlaubt Schrumpfung nur, wenn jeder betroffene Originalpunkt im gemessenen R03-Freiraum liegt; Erweiterung oder Verlust unbeeinflusster Randpunkte bleibt auf 2 µm begrenzt. **Diese letzte Fassung wurde vor dem Laufzeitabbruch nicht erneut getestet.**

Der letzte isolierte Neubau wurde durch den Neustart unterbrochen. Eine neue GLB wurde nicht bestätigt. Der neue Kandidaten-Erfasser ist geschrieben, seine Godot-Parseprüfung wurde wegen des verlorenen Godot-Binaries nicht ausgeführt. Die anschließenden 27 echten Kandidatenposen, deren unveränderte BVH-Prüfung sowie sichtbare Material-/Silhouetten-/Animationsprüfung sind offen. Die separat festgestellte X11-Socket-Berechtigungssperre bleibt ein Infrastrukturblocker für echte Renderbilder.

## Reproduktionsfolge

1. Die endgültigen Entwurfswerkzeuge in einem isolierten Checkout übernehmen und ihre negativen Tests mit Blender 4.3.2 erneut ausführen.
2. Ausschließlich Kupferpfeil mit dem aktuellen, hashgeprüften Original und dem exakten R03-Spec in einen separaten Kandidatenpfad exportieren.
3. Den Kandidaten per SHA-256 binden und alle neun Posen × drei LODs mit `kart_authored_clearance_candidate_capture.gd` in Godot 4.6.3 neu erfassen. Keine Produktionsressourcen überschreiben.
4. Den unveränderten `verify_tail_fleet.py` auf sämtliche 27 Samples anwenden. Sichtbare Materialien und ursprüngliche Fahrer-/Mechaniktransformationen bleiben Pflicht.
5. Erst nach zusätzlichen tatsächlichen Render-/Animations- und Budgetnachweisen über eine Produktübernahme entscheiden. Ein Geometrie-Teilerfolg ist keine Gesamtfreigabe.
