# Stage2: fehlende stabile Import-UID

## Belegter Fehler

Run [46292064021](https://github.com/Ullmann27/lumo-godot/actions/runs/46292064021), Job `141437657995`, am exakten nativen Stand `1049f441efac2052da6255b62e3cc64262279a6e` scheitert am unveränderten strengen `git diff --quiet HEAD --`.

Das Originalartefakt `15323178182` besitzt 46.570.868 Bytes und SHA-256 `f9548f9961f1727fe80abba11b091b6d9de1ac4a333271107825bc0293e4e101`. Seine beiden vollständigen Quellsnapshots direkt nach dem Import und vor dem abschließenden Quellgate sind bytegleich. Beide zeigen genau eine getrackte Änderung: Godot ergänzt in der Learning-Animated-Sidecar die fehlende UID `uid://doi1ro1mlahsg`. Laufzeitprüfungen verändern keine weitere getrackte Datei. Die unveränderten Snapshots sind unter `original/` enthalten.

## Eng begrenzte Korrektur

Die vorhandene Importdatei erhält ausschließlich die beobachtete UID-Zeile; ihr Git-Blob wechselt von `e43f5d5ead64e9c71be3e8ac9839cdd04d3f356f` auf `9bee187219a8a131e97fca4588ce1f7349a31987`. Alle Importparameter, Pfade, der Actor-GLB und die Workflows bleiben unverändert. Es gibt keine Bereinigung, zusätzliche Ignorierregel oder Ausnahme im Quellgate.

Der originale Actor wurde am exakten Commit erneut heruntergeladen und vollständig geprüft: 6.012.864 Bytes, Git-Blob `a294871f5bfa3e11b8d1bf9f0e6fd2e11b74618d`, SHA-256 `48801da4e10e297902d493c7d9dab6e2fac2800dd3ee6779d3f98ba6d17ffada`.

## Tatsächliche Prüfung

Mit `4.6.3.stable.official.7d41c59c4` wurden isolierte frische Projekte mit exakt diesem GLB und unveränderten Ressourcenpfaden importiert. Die alte Sidecar reproduziert einen UID-only-Diff und Quellgate-Exit 1. Die korrigierte tatsächliche CI-Sidecar bleibt sowohl beim ersten Import als auch beim erneuten Import bytegleich; beide Quellgate-Aufrufe liefern Exit 0. Importprotokolle, vollständiger negativer Diff, leere positive Diffs und `reimport-validation.json` dokumentieren diese Läufe.

Alle 2.011 getrackten Godot-Dateien mit UID-Definitionen (`.uid`, `.import`, `.tscn`, `.tres`, `.godot`) wurden aus dem exakten Commit ausgecheckt und vor der Suche einzeln gegen ihren Git-Blob geprüft. Andere binäre Godot-Ressourcendateien (`.res`/`.scn`) existieren in diesem Quellbaum nicht. Die neue UID kommt vorher nirgends und nach der Änderung genau einmal in der beabsichtigten Sidecar vor. `uid-definition-source-manifest.json` enthält alle geprüften Pfade und Quellblobs; `uid-definition-scan.json` bindet dessen tatsächliche Bytes.

Die endgültige integrierte Quelle benötigt weiterhin einen vollständigen nativen CI-Lauf. Der getrennte FontGlyph-Fehler und die visuelle LOD-Korrektur sind nicht Gegenstand dieser UID-Abnahme. Historische Host-Importfreigaben bleiben erhalten; der neue Host-Pin muss exakt die neue, gemessene Sidecar binden.
