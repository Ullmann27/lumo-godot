# Meshy-Fernmodelle: korrigierter Export und unabhängige Abnahme

## Aktueller Stand

Die **28 neuen Modelldateien für 14 unveränderte Originalfahrzeuge** sind vollständig erzeugt, erneut unabhängig aus ihren Binärdaten geprüft und mit **Godot 4.6.3** tatsächlich importiert. Die endgültige Serie umfasst **14.317.124 Bytes**, **166.860 Dreiecke in LOD1** und **149.802 Dreiecke in LOD2**. Die ausdrücklich neu festgelegten Einzelgrenzen lauten **14.000 / 12.500 Dreiecke**.

Bei allen 14 Familien sinken sowohl die Dreieckszahl als auch die **tatsächlich importierten Schalenvertices** streng: **Original > LOD1 > LOD2**. Die importierten Vertexzahlen stimmen bei allen 28 Dateien mit den binär ausgelesenen Werten überein. Alle 28 vorhandenen Import-UIDs und sogar die vollständigen Importdateien bleiben bytegleich. Die tatsächlichen Exitcodes von Erzeugung, eigenständigem Validator, Godot-Import und Zählprobe sind jeweils 0.

Dieser Bericht belegt Export, geometrische Verträge und Import. Die vollständige visuelle Mehransicht der Flotte, die montierten Rück-/Brems-/Neonflächen, Laufzeit-Rückfallverhalten und Android-Geräteverhalten haben eigene Abnahmeläufe. Ein stabiler Android-FPS-Wert wird aus diesen Daten nicht behauptet.

Verbindliche Dateien: [Produktionsmanifest](../../assets/kart/production/meshy_lods/manifest.json), [identitätsgebundener Abschlussbericht](evidence/fleet_lods_final/final_identity.json), [unabhängiger Binärbericht](evidence/fleet_lods_final/binary_validation.json), [Originalprotokoll des korrigierten vollständigen Builds](evidence/fleet_lods_final/build.log), [tatsächliche Godot-Zählwerte](evidence/fleet_lods_final/godot_counts.json).

## Warum die frühere 8.000/3.000-Serie verworfen wurde

Der frühere Blender-Lauf hatte seine damaligen numerischen Prüfungen tatsächlich bestanden: 6.740.068 Bytes, 111.996/42.000 Dreiecke. Anschließende reale Godot-Bilder zeigten jedoch Risse, starke Falten und falsche dreieckige Haubenflächen, besonders an Nala Comet und Glider. **Dieser alte numerische PASS ist keine aktuelle visuelle Freigabe.** Die ursprünglichen Protokolle bleiben unverändert erhalten: [historischer Blender-Lauf](evidence/fleet_lods/build.log), [historischer Binärbericht](evidence/fleet_lods/binary_validation.json).

Die Untersuchung trennte mehrere Ursachen: getrennte Positionsvertices an UV-/Normalensplits behinderten eine zusammenhängende Vereinfachung; veränderte UV-Chartgrenzen konnten andere Atlasflächen abtasten; alte Cornernormalen passten nicht mehr zu neuen großen Dreiecken. Zusätzlich kreuzten bei zu starker Reduktion dünne Außen-/Innenhäute, sodass korrekt graue Innenflächen vor der blauen Außenhaut erschienen. Dies wurde mit tatsächlichen Strahlen und unabhängigen rationalen Schnittzeugen bestätigt. Neue Atlanten reparierten diese Geometriefehler nicht und wurden nicht übernommen.

Das technische 3.000-Ziel wurde deshalb ausdrücklich aufgegeben. Die jetzigen größeren festen Caps sind eine dokumentierte Qualitätsentscheidung. Die neuen Prüfungen werden nicht rückwirkend als bestanden auf die verworfene Serie angewandt.

## Tatsächliche Werte der neuen Serie

`T / V` bedeutet Dreiecke / Schalenvertices. Die V-Werte der folgenden Tabelle sind sowohl im GLB als auch nach tatsächlichem Godot-Import gemessen. Bytes bezeichnen die endgültigen GLBs, nicht die früheren Probe-Header.

| Design | Original T / V | LOD1 T / V | LOD2 T / V | Bytes LOD1 / LOD2 | LOD1 QEM-Cap |
|---|---:|---:|---:|---:|---:|
| `blitz` | 18961 / 15894 | 10789 / 14163 | 10559 / 13959 | 519068 / 511160 | 0.0018 |
| `boru_rally` | 18964 / 17216 | 12334 / 15745 | 12038 / 15519 | 578956 / 569948 | 0.0018 |
| `comet` | 19053 / 15858 | 13579 / 15161 | 10775 / 13321 | 567744 / 492040 | 0.001 |
| `gecko_velo` | 19129 / 15408 | 11423 / 13847 | 11093 / 13594 | 512760 / 502684 | 0.0018 |
| `glider` | 18624 / 13973 | 11790 / 12583 | 8814 / 10542 | 474512 / 391340 | 0.001 |
| `iva_aurora` | 19015 / 16015 | 11229 / 14276 | 10973 / 14108 | 525324 / 518412 | 0.0018 |
| `koloss` | 18899 / 15508 | 12447 / 13812 | 11973 / 13514 | 517780 / 505400 | 0.0018 |
| `nala_comet` | 19070 / 15507 | 11944 / 15035 | 11560 / 14757 | 553900 / 542700 | 0.0018 |
| `noa_tide` | 19205 / 15361 | 11299 / 14596 | 10969 / 14364 | 535984 / 526580 | 0.0018 |
| `phantom` | 19123 / 15498 | 13087 / 14652 | 10449 / 12863 | 548504 / 475428 | 0.001 |
| `stella` | 19100 / 15052 | 12916 / 14501 | 9736 / 12273 | 542644 / 452264 | 0.001 |
| `terra` | 19083 / 14889 | 11229 / 13833 | 10849 / 13514 | 511144 / 498656 | 0.0018 |
| `turbo` | 18976 / 14447 | 11592 / 12407 | 9094 / 10750 | 467688 / 399676 | 0.001 |
| `zuri_volt` | 17786 / 15309 | 11202 / 14796 | 10920 / 14575 | 541796 / 533032 | 0.0018 |

LOD2 verwendet einheitlich den kombinierten QEM-Cap **0,002**, die UV-Kostenkomponente einheitlich **0,01**. Die fünf ausdrücklich festgelegten Designs Comet, Glider, Phantom, Stella und Turbo behalten in LOD1 die engere **0,001**-Policy. Die übrigen neun verwenden **0,0018**, nachdem 0,001 dort den unverändert strengen Vertexvertrag verletzt hatte. Keine Datei benötigt die nur als mögliche Reserve diskutierte 0,0019-Stufe.

Bei diesen neun Familien ist der Abstand zwischen den beiden Fernstufen bewusst klein, etwa 2–4 % der Dreiecke. Die weiteren Qualitätsgrenzen werden für einen größeren Abstand nicht gelockert. Es handelt sich um die beobachteten deterministischen Stopppunkte dieser festen Rezeptur, nicht um einen Beweis global minimaler Dreieckszahlen. Der QEM-Wert enthält räumliche und UV-Kosten und ist **keine Hausdorff- oder Wandabstandsgarantie**.

## Unveränderte Quellen und gemeinsames Material

Das Originalmanifest ist durch SHA-256 `763df5822780b995ceff8b87d927341374141fb3aa8b3a3d6dda4add49c25f31` gebunden; seine Quellrevision ist `a67345d72a5c055d56fa4447c964a02deddc564e`. Alle 14 Original-GLBs stimmen weiterhin exakt mit den darin festgelegten Bytes und Einzelhashes überein. Auch die dokumentierten 111 referenzierten Nullnormalen der Quellen bleiben als Quellbefund erhalten.

Jede neue Stufe wird unabhängig aus ihrem Original erzeugt. Die Ableitungen enthalten genau eine Oberfläche und einen unveränderten Objektbezug, keine Materialien, Bilder, Texturen, Animationen oder Kompressionserweiterungen. Die Laufzeit verwendet weiterhin das ursprüngliche Surface0-Material derselben Fahrzeugfamilie. Es gibt keine neue Atlasarchitektur, kein Farbbaking und keine zusätzliche Texturkopie. Die Quelldateien werden nicht repariert oder überschrieben.

Jede ausgegebene POSITION+UV-Kombination entspricht exakt einer ursprünglichen Ecke. Es gibt kein UV-Nachklemmen und keine neue UV-Abwicklung. Geometrische Randkanten, bekannte doppelte Flächen und Nichtmanifoldkanten werden an ihren exakten Quellpositionen erhalten; die Zahl der Flächenkomponenten bleibt gleich. Boundingbox-Extrema bleiben diesmal exakt erhalten, anstelle der früheren globalen 2-%-Toleranz.

## Reproduzierbare Offline-Rezeptur

Der [Generator](../../tools/art/build_meshy_lods.py) verwendet lokal eingebundene meshoptimizer-0.25-Quellen. Der feste Upstream-Commit lautet `6daea4695c48338363b08022d2fb15deaef6ac09`. [Provenienz](../../tools/art/vendor/meshoptimizer-0.25/PROVENANCE.json), unveränderte [MIT-Lizenz](../../tools/art/vendor/meshoptimizer-0.25/LICENSE.md), unmodifizierter Ausgangscode und vollständige lokal gepatchte Quelle werden mitgeliefert. Es gibt beim Generieren keinen Fremddownload und keine Cloud-API. Der tatsächliche Build verwendet GCC 14.2.0, Python 3.12 und NumPy 2.3.5; Compiler, Python und NumPy sind ausschließlich Werkzeuge zur Asset-Erzeugung und keine Laufzeitabhängigkeiten des Spiels.

Die lokale C++-Erweiterung prüft UV-Orientierung und Nullflächen an separater UV-Adjazenz, beide Seiten einer Seam, die geometrische Linkbedingung und eine konservative Verhinderung konkaver UV-Charterweiterung. Sie prüft beide Kollapsrichtungen bereits bei der Rangfolge und erneut beim tatsächlichen Kollaps mit den aktuellen Remaps. Upstream-Randschutz und Geometrie-Flip-Prüfung bleiben aktiv; permissive Zusammenlegungen und Pruning bleiben ausgeschaltet.

Die 92 anhand der Glider-Sichtregression bestimmten ursprünglichen Positionsanker werden für **alle 152 zugehörigen UV-Wedges** geschützt. Der [Lock-Vertrag](../../tools/art/meshy_glider_position_locks.json) bindet die genaue Quelle und die Positionen. Diese örtliche Schutzmenge ist kein globaler Nachweis für jede dünne Wand.

Normalen werden ausschließlich aus der endgültigen Geometrie gebildet. Disjunkte Fächer sind über echte zweifach belegte Kanten verbunden; rechte/gegenläufige Kanten, Nichtmanifoldkanten und nur punktberührende Fächer werden nicht gemittelt. Bei einem unzulässigen gewichteten Mittel prüft der Generator tatsächlich mögliche gemeinsame sphärische Normalenkegel und partitioniert zusammenhängende Fächer deterministisch. Die endgültige Grenze bleibt der bestehende Float32-Test **normalisierter Face/Corner-Dot ≥ cos(45°) − 10⁻⁶**. Der größte gemessene normierte Winkel beträgt etwa **45,000001691°**; nach Float32-Rundung wird daher keine mathematisch exakte ≤45°-Aussage behauptet.

Beide Glider-Stufen wurden im endgültigen Generator erneut direkt aus dem Original aufgebaut und waren bytegleich. Nach einer zusätzlich gefundenen Validatorlücke wurde der komplette 28er-Build mit dem korrigierten Prüfcode tatsächlich wiederholt; auch dabei blieben alle 28 GLBs und alle 28 Importprofile bytegleich. Der [Rebuildnachweis](evidence/fleet_lods_final/corrected_validator_rebuild_identity.json) bindet beide echten Protokolle. Das finale Manifest führt den Hash des korrigierten Prüfinputs, nicht den umetikettierten alten Stand.

```sh
python3 tools/art/build_meshy_lods.py \
  --source-root /path/to/lumo-godot \
  --output-dir /path/to/empty/staging/meshy_lods

python3 tools/art/validate_meshy_lods.py \
  --repo /path/to/lumo-godot \
  --report /path/to/binary-validation.json
```

Der Generator verlangt ein leeres Ausgabeziel und die komplette 14er-Quelle; eine unvollständige oder überbudgetierte Familie ist ein harter Fehler. Die unabhängige Lieferprüfung benötigt ausschließlich die Python-Standardbibliothek.

## Zusätzliche unabhängige Fehlergates

Der Validator dekodiert Header, BufferViews, Accessors und Indizes selbst. Er bindet alle Quellen, Ausgabehashes und lokalen Generator-/Vendorinputs; die Caps 14.000/12.500 sind im Validator selbst festgelegt und werden nicht aus einer beliebigen Manifestbehauptung übernommen. Er kontrolliert die vollständigen 28 Dateien, die strengen Dreiecks- und Vertexordnungen, exakte POSITION+UV-Zugehörigkeit, korrekte Chartzugehörigkeit und Orientierung, Chartabdeckung, Rand-/Defektmengen, Komponenten, endliche Einheitsnormalen, deren Winkel zur neuen Geometrie, Flächen, Transformation und Importprofile.

Eine gezielte negative Probe fand dabei noch einen echten Falschpass: eine auf Länge 1,0009 gestreckte Normale mit 45,04° Winkel bestand den alten Roh-Dot-Test. Der korrigierte Test verwendet den normalisierten Dot bei **unverändertem Schwellwert**. Die tatsächlich ausgeführte unabhängige Gegenprüfung bestätigt RED beim alten und GREEN beim korrigierten Validator sowie weiterhin gültige Positivfälle. Insgesamt bestanden elf gezielte Positiv-/Negativfälle, darunter UV-Flip, neue Lochkante, doppelte Fläche, gegenläufige Normale, konkave Charterweiterung, veränderte Quellecke, alte Caps und fehlende Familie. Der vollständige Stand wird anschließend zusätzlich an allen 28 echten Dateien geprüft.

Die Chartabdeckung summiert Schnittflächen innerhalb des jeweiligen ursprünglichen Charts und entfernt exakte UV-Duplikate. Eine unabhängige Prüfung der 14 gepinnten Quellen fand bei Phantom eine sehr kleine bereits vorhandene Überlappung von **1,5537027920685385·10⁻¹⁰ UV-Fläche**, rational bestätigt. Die begrenzte Aussage dieser Summenprüfung wird deshalb ausdrücklich erhalten. Es wird weder perfekte Überlappungsfreiheit aller Originale behauptet noch diese Quellbesonderheit als pauschale Toleranzerhöhung benutzt.

## Räumliche Stichproben und ihre Grenzen

Der unveränderte [Glider-Raumtest beider gewählten Stufen](evidence/glider-independent-self-intersection/original-atlas-pair/glider-original-atlas-pair-distance-and-ray-comparison.json) enthält 578 identische Strahlen und 569 geeignete Originalpaare. Beide Stufen zeigen **0 neue Innenhaut-Ersttreffer, 0 fehlende Paare und 0 Spalte unter der Hälfte des jeweiligen ursprünglichen Abstands**. Die kleinsten gemessenen relativen Abstände betragen 65,8961 % in LOD1 und 60,7629 % in LOD2.

Je Richtung wurden außerdem 512 Flächenpunkte geprüft. Die beobachteten größten Abstände in ursprünglichen GLB-Einheiten betragen LOD1→Original 0,001075443 und Original→LOD1 0,000722464; LOD2→Original 0,001909499 und Original→LOD2 0,002928131. Das sind ausdrücklich Stichprobenwerte, keine vollständige Hausdorff-Abnahme. Die ursprüngliche örtliche Fehlersituation ist damit unter demselben Maßstab korrigiert; die restliche Flotte ist damit nicht pauschal räumlich oder visuell freigegeben.

Die [endgültige Glider-Geometriebindung](evidence/glider-independent-self-intersection/original-atlas-pair/final-product-geometry-binding.json) hält die Proben- und Produktidentitäten ausdrücklich auseinander. Die Probe-GLBs und endgültigen GLBs unterscheiden sich nur in Generator-Metadaten. [Alle vier Arrays jeder der 28 Dateien sind identisch gebunden](evidence/fleet_lods_final/candidate_to_production_identity.json). Für Glider lauten die endgültigen SHA-256-Werte LOD1 `052fb769c66d709c2c1ecc6aa8a429ac919fb54471dd7df35b6b332dbbef78d5` und LOD2 `ef6bf0d5c79ad6f14b1248e7bb5ee6900002fddf41b519afbf8bca1b5f29d77f`.

## Import und verbleibende Produktabnahme

Die echten Godot-4.6.3-Importdateien deaktivieren zusätzliche automatische Fernstufen und Animationsimport. [UID-/Profilnachweis](evidence/fleet_lods_final/import_profile_identity.json), [Originalimportzahlen](evidence/fleet_lods_final/original_godot_counts.log), [neuer Importlauf](evidence/fleet_lods_final/godot_import.log) und [Zählskript](evidence/fleet_lods_final/godot_count_probe.gd.txt) bleiben als ursprüngliche Ausführungsbelege erhalten. Ein allgemeines Bereinigen oder Abschalten der strengen Quellintegritätsprüfung ist dafür nicht erforderlich.

Die Flotten-Mehransichten müssen weiterhin die endgültige Produktgeometrie mit dem gemeinsamen Originalmaterial und den echten montierten Leuchtflächen zeigen. Rennen, Rückfallverhalten, PCK/APK-Auslieferung und Android-Geräteleistung werden durch ihre eigenen Prüfgruppen abgenommen. Dieser Exportbericht nimmt deren Ergebnis nicht vorweg.
