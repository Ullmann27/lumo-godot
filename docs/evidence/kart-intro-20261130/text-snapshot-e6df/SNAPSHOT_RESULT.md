# Tatsächlicher Text-/Szenen-Snapshot auf Godot 4.6.3

## Identität und tatsächlich ausgeführter Umfang

Der freigegebene einzelne CPU-Snapshot verwendete die sieben unveränderten Authoring-Dateien aus `e6dfc3ee34820e87455e0c09e6931263af199ad3`. Diese Dateien wurden vor dem Aufruf mit ihren bereits vollständig auf GitHub zurückgelesenen Bytehashes verglichen; der Produzent prüfte sämtliche Originaleingaben nochmals vor und nach der Ausführung.

Das Produkt blieb das bereits geprüfte PCK aus `9616e292c468cea6022351d0eae527248b30d3bf`: 479.107.220 Bytes, SHA-256 `4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db`. Engine: originale Godot 4.6.3, Binary-SHA `f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3`. Der native Produktcommit ist nicht der Authoring-Commit.

**Tatsächliches Ergebnis:** Exit 0, 13,426430234 Sekunden, maximal 643.608 KiB Kindprozess-RSS. Vorab waren 3.011.153.920 Bytes RAM verfügbar und 2.057.965.568 Bytes auf dem Ausgabedateisystem frei. Kein Timeout, keine Enginefehler, Warnungen oder Leaks im Originalprotokoll; exakt ein erforderlicher Abschlussmarker. Die vollständige strenge Nachprüfung des Produzenten bestätigte `status:captured` ohne Fehler.

Die Aufnahme zeigt den programmierten Filmzustand von Windwerk3000, Sektion 0, Frame 66 bei 24 fps (Shaderzeit 2,75 s). Tatsächlich übertragen wurden 5.099 Meshinstanzen, 4.490 MultiMeshinstanzen, 56.229 geskinte Vertices und 395 eindeutige Geometrieeinträge mit 465.079 Dreiecken. Alle 140 Materialeinträge und 18 Texttransfers wurden ohne gemeldete Übertragungsfehler erfasst; keine erkannten sichtbaren Nichtmesh-Objekte blieben unübertragen. Die Textmetadaten enthalten die ursprünglichen Text-/Font-/Atlaswerte, tatsächliche Glyphenzahl und Image-Hashes.

Der GLB hat 41.084.940 Bytes und SHA-256 `705c52222c4d0d74e215635ab7f18879d1ca54a6b3871121672c65785eb1c0e6`. Er bleibt für den nächsten ausdrücklich koordinierten Bildrender unter `/run/lumo-intro-e6df-snapshot-20261130-v1/scene/original-scene.glb`. Der gesamte lokale Snapshot umfasst 44.229.437 Bytes. **Der große GLB selbst ist in diesem kleinen Git-Belegcheckpoint nicht enthalten.** Sein kompletter Daten-/Materialbericht, Eingabeinventar, Quellbindung und Originalprotokoll sind enthalten; die Ausführung ist anhand der gebundenen Quellen reproduzierbar.

## Grenzen

Dies ist der erste streng erfolgreiche Lauf des neuen TextServer-Übertragungswegs. Der frühere TextMesh-Lauf mit neun echten Enginefehlern bleibt unter `source-snapshot-followup/` erhalten. Sein Exit 0 wurde ausdrücklich nicht als Erfolg gewertet.

Noch kein Blenderbild wurde in diesem Slot gerendert. Ein fehlerfreier Szenenexport beweist weder die visuelle Qualität des Bildes noch Gleichheit mit dem nativen Godot-Rasterbild. Die bekannten Unterschiede von Shader-Ableitungen, Rasterisierung und Transparenzmischung bleiben offen ausgewiesen. Der vollständige 18-Sekunden-Film, dessen Audio, der reale Flutter→Godot-Einstieg und die Gesamtspielprüfung sind dadurch nicht freigegeben. Beide Maschinenbelege halten `native_raster_equivalent:false` und die Filmfreigabe ausdrücklich falsch.

## Vollständigkeit der kleinen Rohbelege

- `execution.json`: unveränderte Originalquittung mit tatsächlichem Kommando, Zeiten, RSS, Eingabehashes und Dateieninventar.
- `capture.log`, `capture.json`: vollständiges Originalprotokoll und Zustandsaufnahme.
- `snapshot.json.gz`: vollständiger ursprünglicher JSON-Szenen-/Material-/Textbericht, verlustfrei komprimiert.
- `native-source-files.json.gz`, `native-source.json`, `native-candidate.json`: vollständige Originalquellen- und PCK-Bindung, ohne neue Freigabebehauptung.
- `AUTHORING_SOURCE_CHECK.json`: die sieben tatsächlich mit e6df verglichenen Quellhashes vor Ausführung.
- `ARCHIVED_FILES.json`: Hashes und Größen der archivierten Originaldateien; gzip ist verlustfreie Speicherung, kein veränderter Testbericht.

Die komprimierten Dateien müssen für eine Wiederverwendung auf ihre ursprünglichen relativen Pfade entpackt werden. Der unveränderte lokale Ausgabebaum bleibt bis zum nächsten koordinierten Schritt erhalten. Dieser Commit enthält keine Produktcode- oder Testgrenzenänderung.
