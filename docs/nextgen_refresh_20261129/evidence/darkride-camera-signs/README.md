# Sonnenhafen: freie Capture-Spur und begrenzte Schildtexte

## Beobachtung und enger Eingriff

Ausgang ist der tatsächlich gerenderte native Commit `72cd124f37d7bca04bcb4d772718176cf0baacc2`. Die unveränderte Capture-Quelle hat Git-Blob `2e7d70538c6ff4f17beb95f476b725282ee15914`. Die Vorherbilder und die originale `capture.json` sind über SHA-256 und Bytezahl in den Belegen gebunden.

Der rote/graue Pfosten ist das vorgesehene Objekt `Passage_hafenschranke/GateObject0`, dessen erstes Mesh den 0.5 × 3.4 × 0.5 m großen Pfosten bildet. Das Tor steht bei Streckenmeter 1336, sein gesperrtes Band reicht von lateral −5.0 bis −0.8 m. Die Pfostenmitte liegt bei −0.3 m. Hinzu kommen der aufgerichtete Schrankenarm, Wimpel und der niedrige Trennstreifen.

Die bisherige feste Capture-Probe setzte das Kart bei 1339.661174 m auf lateral 0; die Kamera stand 6.2 m dahinter. Die aus den exakten 23 Streckenankern und den vorhandenen Curve3D-/Frame-Funktionen rekonstruierte Kamera stimmt mit der echten Vorheraufnahme bis 5.12e−13 je gespeicherter Komponente überein. Die Pfostensilhouette liegt im alten Bild bei x = 553.55…660.80 px. Sowohl der Strahl zum Kart als auch zum Blickziel trifft das tatsächliche Dreiecksmesh.

Die Capture-Quelle verwendet nun `PASSAGES.free_lane` derselben eingefrorenen Hafenschranke für Kart, Kamera und Blickziel. Das ergibt +1.7 m lateral. Die Torobjekte, ihre Sichtbarkeit, Abmessungen, Animation und Fahrregeln bleiben bytegleich. Die Capture-JSON nennt die konkrete Passage, den eingefrorenen Zustand und den verwendeten lateralen Abstand.

Das 8.6 × 2.2 m große Portalboard erhält zwei getrennte Textflächen. Die Hafenschranken-Schilder erhalten getrennte Titel-/Hinweisflächen innerhalb ihrer bestehenden 3.0 × 1.4 m großen dunklen Front. Nur die Passage-ID `hafenschranke` aktiviert dieses Layout. Alle übrigen Passagenschilder und alle Aufrufe des bisherigen `_sign`-Standardverhaltens behalten ihre Layoutparameter. Die neue optionale Begrenzung berücksichtigt die gemessene Schrift und deren vorhandene Outline; Texte und Boardgeometrie bleiben erhalten.

## Tatsächlich ausgeführter Nachweis

Die offizielle Engine `4.6.3.stable.official.7d41c59c4` wurde lokal anhand ihres Binär-SHA-256 `f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3` geprüft. Der isolierte, quellengebundene Headless-Lauf bestand **18 Prüfungen**, Exit 0, ohne SCRIPT ERROR, ERROR, Parse Error oder Compile Error. Vollständige Ausgabe: `geometry-check.log`; tatsächlicher Aufruf, Zeit und Artefakthashes: `execution.json`.

- Sämtliche 388 Dreiecke der Hafenschranke einschließlich Trennstreifen sind vor/nach der Capture-Änderung gleich. SHA-256 der rohen PackedVector3Array-Bytes: `0088089a351255b805a2e8aee3e31ca78a6f2adace0ea7495540b788b3c990c8`.
- Der Sichtkorridor verwendet die vorhandene Autorität `PASSAGES.WIDEST_KART_M = 2.19`. Gemessen werden 9 Querpositionen bei 7 Höhen von Straßenhöhe bis 3 m, insgesamt 63 reale Segment-Dreiecksprüfungen. Vorher sind 35 verdeckt, nachher 0. Das ist eine begrenzte Geometrieprobe und kein vollständiger Fahrzeugrender.
- Die beiden ursprünglichen Zielstrahlen sind vorher blockiert und nachher frei. Nachher endet die gesamte frustumgeschnittene Pfostensilhouette bei x = 381.94 px; der projizierte Fahrkorridor beginnt bei x = 570.37 px.
- Die 221 breiteren Bildschirmstrahlen bleiben als Diagnose vollständig im Report. Sie treffen vorher 48-mal und nachher 29-mal sichtbare linke Hindernisgeometrie. Der korrekte Nachweis verlangt deren Erhalt, keine allgemeine Unsichtbarkeit des Tores.
- Die tatsächlichen Godot-Label3D-AABBs werden zusätzlich um die Outline erweitert und in die jeweilige Boardebene transformiert. Beide neuen Portalzeilen liegen innerhalb des Boards, mit 0.0750019 m Abstand. Die zwei Hafenschrankenzeilen liegen innerhalb der Front, mit 0.313301 m Abstand.
- Der alte Portalüberlauf, die alte Zeilenüberschneidung und der alte Hafenschrankenüberlauf werden reproduziert. Eine unveränderte Standardbeschriftung behält ihre identische AABB und Pixelgröße.

`initial-wide-grid-report.json` bewahrt die erste Diagnose unverändert: Deren Erwartung, dass die ganze mittlere Bildschirmhälfte hindernisfrei sein müsste, war zu breit. Der beabsichtigte Pfosten und der Trennstreifen sollen links sichtbar bleiben. Das anfängliche Feld `faces_sha256` wurde aus der Hex-Textdarstellung berechnet; nur der finale Report verwendet den oben genannten SHA-256 der Rohbytes. Beide Details sind ausdrücklich keine Produkt- oder Abnahmebehauptung.

## Grenzen und nächster bestehender CI-Schritt

Diese Probe baut nur die quellengebundene Sonnenhafen-Kurve, die vollständige unveränderte Schranke und die beiden betroffenen Schildlayouts. Sie importiert keine Fahrzeug-/Weltassets und erzeugt keinen neuen Welt- oder Android-Render. Die Frame-Funktion wird auf den Sonnenhafen-Zweig beschränkt; ihr Bankgewicht ist im durch die Passage geschützten Messintervall null. Die Metadaten führen diese Fixture-Spezialisierungen auf.

**Die neuen tatsächlichen Bilder beider Qualitätsstufen werden erst durch den bestehenden Darkride-CI-Lauf am Folgecommit abgenommen.** Kein Workflow, Importbudget, Fehlergate, Token oder Host-Pin wurde durch dieses Delta verändert.

Es werden ausschließlich vier vorhandene Produktdateien geändert: `kart_world.gd`, `kart_passage_art.gd`, `kart_sonnenhafen_stunt_sequence.gd` und die vorhandene Darkride-Capture-Datei. Capture, World und Passage-Art behalten ihre drei getrackten UID-Dateien. Für Stunt/Portal enthält bereits der exakte Ausgangs-Tree keine getrackte UID; dieser Zustand bleibt unverändert. Die isolierte Prüfquelle liegt bewusst als `.gd.txt` bei, damit ihre Fixture-Preloads nicht als Produktquellen importiert werden.

## Geometrieprobe reproduzieren

Der bestehende Checkout muss die Git-Objekte von Commit72 enthalten. Der Vorbereiter lädt ausschließlich die 16 explizit gebundenen alten Textquellen aus diesen lokalen Objekten, prüft jeden Blob und kopiert keine Assets. Er verwendet die aktuellen vier Produktquellen des angegebenen Checkouts. Er führt weder Fetch noch Clone aus.

```sh
python3 docs/nextgen_refresh_20261129/evidence/darkride-camera-signs/prepare_probe.py \
  --repo "$LUMO_NATIVE_REPO" \
  --output-dir /tmp/lumo-darkride-geometry-recheck \
  --reference-capture docs/nextgen_refresh_20261129/evidence/darkride-camera-signs/reference_capture.json \
  --probe-source docs/nextgen_refresh_20261129/evidence/darkride-camera-signs/geometry_probe.gd.txt

"$LUMO_GODOT_BINARY" --headless --single-threaded-scene \
  --path /tmp/lumo-darkride-geometry-recheck/fixture \
  --script res://geometry_probe.gd
```

`source_bindings.json` enthält die exakten Vorher-/Nachher-Blobkennungen, Bytezahlen und SHA-256-Werte des ausgeführten Laufs. `changes.diff` zeigt ausschließlich den begrenzten Produktdelta.
