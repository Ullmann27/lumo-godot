# Vollständiges Materialinventar der 14 Meshy-Nahhüllen

## 1. Ergebnis und Geltungsbereich

**Alle 14 im Fahrzeugteil des Manifests aufgeführten GLBs wurden vollständig aus dem exakten Git-Stand gelesen. Bytezahl, SHA-256 und Git-Blobkennung stimmen bei 14/14 Dateien mit dem festgelegten Bestand überein.** Die Untersuchung ist abgeschlossen; sie enthält einen konkreten Normalenbefund und ist keine visuelle oder technische Gesamtfreigabe der Fahrzeuge.

Produktcommit: `a67345d72a5c055d56fa4447c964a02deddc564e`.
Manifest: `assets/kart/production/meshy/manifest.json`; 3.493 Bytes.
Manifest-SHA-256: `763df5822780b995ceff8b87d927341374141fb3aa8b3a3d6dda4add49c25f31`.
Manifest-Git-Blob: `b336e35a861228dc73297dcb0ac98c1ae31460fd`.

**Bestandsbefund:** Jede der 14 Nahhüllen enthält ein Mesh, eine indizierte Dreiecksprimitive, ein Material und eine eingebettete BaseColor-PNG mit 2048 × 2048 Pixeln. Keine Hülle bindet eine eigene Metallic/Roughness-, Normal-, AO- oder Emissions-Map. UV0 und geometrische NORMAL-Attribute sind überall vorhanden; TANGENT-Attribute fehlen überall. Diese Angaben beschreiben Quellressourcen und sind keine Aussage über die Qualität ihrer sichtbaren Gestaltung.

**Offener Quellfehler:** Zehn Hüllen enthalten insgesamt 111 tatsächlich von Dreiecken referenzierte Vertexnormalen mit Länge null. Eine Nullnormale beschreibt keine Oberflächenrichtung. Ob die betroffenen Flächen sichtbar sind, eine entartete Geometrie besitzen oder Godot die Daten beim Import korrigiert, wurde in dieser eng begrenzten Prüfung nicht festgestellt. Die GLBs wurden nicht verändert.

Geprüft wurden ausschließlich die 14 `vehicles`-Einträge. Die zwei Garagenobjekte im selben Manifest, die übrigen Flottendesigns, mechanischen Chassis, Produktionsräder, Fahrer, Anker, Kollisionskörper und Fallback-LODs gehören nicht zu diesem binären Materialinventar. Insbesondere bedeutet „eine albedobasierte Materialressource pro Nahhülle“ nicht „ein einziges Material im vollständigen Fahrzeug“.

## 2. Vorgehen und Nachweise

Primärnachweis ist [fleet-material-inventory.json](evidence/fleet-material-inventory.json). Für jedes GLB enthält die Datei den tatsächlichen Hash, Bytezahl, Git-Blob, Mesh-/Primitive-/Accessorwerte, vollständige Materialdefinition, Texturzuordnungen und die Hashes der dekodierten eingebetteten Bildbytes.

1. Ausschließlich die Dateipfade des festgelegten Manifests am genannten Commit gelesen; die vorhandene Arbeitskopie ist nicht die Quelle der GLB-Daten.
2. Dateihash und Länge mit dem Manifest sowie den berechneten Git-Blob mit dem Baumobjekt verglichen.
3. GLB-Header und Chunklängen, eingebettete Buffer, Accessorbereiche, Attributanzahlen, endliche Werte und Indexgrenzen geprüft.
4. Dreiecke aus den tatsächlichen Indizes gezählt; Anzahl einzigartiger Meshressourcen und Anzahl der Instanzen in der ausgewählten Szene getrennt erfasst.
5. Material → Textur → Bild aufgelöst; jedes eingebettete Bild vollständig mit Pillow dekodiert und seine tatsächlichen Abmessungen erfasst.
6. NORMAL-Vektoren zusätzlich auf Länge geprüft und Nullvektoren gegen die tatsächlich referenzierten Vertexindizes abgeglichen.

Fehlende Promisor-Objekte wurden ausschließlich in einen isolierten Git-Objektspeicher unter `/tmp` geladen; der vorhandene Repo-Objektspeicher diente als Alternate. Es erfolgte keine Änderung der Git-Konfiguration und keine GLB-Kopie in das Repository. Kleine Befunde wurden nach jeder Hülle in der JSON-Evidenz gesichert.

Die begriffliche Zuordnung von Attributen, Materialfaktoren und ausgelassenen Standardwerten folgt der [Khronos-glTF-2.0-Spezifikation](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html), insbesondere Abschnitte 3.7.2.1, 3.9.2–3.9.3, 4.4 und 5.19/5.22. Es wurde kein vollständiger Khronos-Konformitätsvalidator ausgeführt.

## 3. GLB- und Geometrieinventar

„Vertices“ bezeichnet die Länge des POSITION-Accessors der jeweiligen Primitive. „Dreiecke“ sind die durch den Indexbuffer beschriebenen Dreiecke einschließlich möglicher entarteter Flächen; deren Flächeninhalt war nicht Gegenstand dieser Prüfung. Jede Datei enthält genau eine sichtbarkeitsunbewertete Meshinstanz in ihrer ausgewählten Szene, sodass die Ressourcen- und Instanzzahlen hier gleich sind.

| Design-ID | GLB-Bytes | Meshes / Primitive | Vertices | Dreiecke | UV0 / NORMAL / TANGENT |
|---|---:|---:|---:|---:|---|
| `blitz` | 3.771.340 | 1 / 1 | 15.894 | 18.961 | vorhanden / vorhanden / fehlt |
| `boru_rally` | 4.128.408 | 1 / 1 | 17.216 | 18.964 | vorhanden / vorhanden / fehlt |
| `comet` | 4.038.768 | 1 / 1 | 15.858 | 19.053 | vorhanden / vorhanden / fehlt |
| `gecko_velo` | 4.162.172 | 1 / 1 | 15.408 | 19.129 | vorhanden / vorhanden / fehlt |
| `glider` | 3.220.640 | 1 / 1 | 13.973 | 18.624 | vorhanden / vorhanden / fehlt |
| `iva_aurora` | 4.446.488 | 1 / 1 | 16.015 | 19.015 | vorhanden / vorhanden / fehlt |
| `koloss` | 4.659.856 | 1 / 1 | 15.508 | 18.899 | vorhanden / vorhanden / fehlt |
| `nala_comet` | 3.704.176 | 1 / 1 | 15.507 | 19.070 | vorhanden / vorhanden / fehlt |
| `noa_tide` | 3.278.228 | 1 / 1 | 15.361 | 19.205 | vorhanden / vorhanden / fehlt |
| `phantom` | 4.623.304 | 1 / 1 | 15.498 | 19.123 | vorhanden / vorhanden / fehlt |
| `stella` | 3.541.772 | 1 / 1 | 15.052 | 19.100 | vorhanden / vorhanden / fehlt |
| `terra` | 3.986.076 | 1 / 1 | 14.889 | 19.083 | vorhanden / vorhanden / fehlt |
| `turbo` | 4.205.864 | 1 / 1 | 14.447 | 18.976 | vorhanden / vorhanden / fehlt |
| `zuri_volt` | 3.712.420 | 1 / 1 | 15.309 | 17.786 | vorhanden / vorhanden / fehlt |
| **Summe** | **55.479.512** | **14 / 14** | **215.935** | **264.988** | **14 / 14 / 0** |

Bei sämtlichen Dateien sind `POSITION` und `NORMAL` als Float32-VEC3 sowie `TEXCOORD_0` als Float32-VEC2 abgelegt. Alle Indexaccessors verwenden UINT32/SCALAR; die Primitive verwenden `TRIANGLES` (Modus 4). Es gibt keine in diesen GLBs deklarierten erforderlichen Erweiterungen. Die gelesenen Attribute enthalten keine nichtendlichen Werte. Alle Referenzindizes liegen innerhalb der Vertexanzahl. Das ersetzt die gesonderte Prüfung von korrekter Topologie oder Oberflächennormalen nicht.

## 4. Materialfaktoren pro Hülle

Alle 14 gespeicherten Materialdefinitionen sind inhaltlich identisch. `metallicFactor=0.0`, `roughnessFactor=1.0` und `doubleSided=true` sind ausdrücklich gespeichert. `baseColorFactor`, `emissiveFactor` und `alphaMode` sind nicht ausdrücklich gespeichert; ihre glTF-Standardwerte sind unten als solche bezeichnet. Die JSON-Evidenz unterscheidet deshalb jeweils `declared` und `effective`.

| Design-ID | Materialien | Metallic gespeichert | Roughness gespeichert | Doppelseitig gespeichert |
|---|---:|---:|---:|---|
| `blitz` | 1 | 0.0 | 1.0 | true |
| `boru_rally` | 1 | 0.0 | 1.0 | true |
| `comet` | 1 | 0.0 | 1.0 | true |
| `gecko_velo` | 1 | 0.0 | 1.0 | true |
| `glider` | 1 | 0.0 | 1.0 | true |
| `iva_aurora` | 1 | 0.0 | 1.0 | true |
| `koloss` | 1 | 0.0 | 1.0 | true |
| `nala_comet` | 1 | 0.0 | 1.0 | true |
| `noa_tide` | 1 | 0.0 | 1.0 | true |
| `phantom` | 1 | 0.0 | 1.0 | true |
| `stella` | 1 | 0.0 | 1.0 | true |
| `terra` | 1 | 0.0 | 1.0 | true |
| `turbo` | 1 | 0.0 | 1.0 | true |
| `zuri_volt` | 1 | 0.0 | 1.0 | true |

Für jede Tabellenzeile gilt außerdem: BaseColor-Faktor `[1, 1, 1, 1]` als Standardwert, Emissionsfaktor `[0, 0, 0]` als Standardwert und Alpha-Modus `OPAQUE` als Standardwert. Ein Normal-Scale oder eine AO-Stärke wird nicht als aktive Einstellung angegeben, weil die jeweiligen Maps fehlen. Die Textur ist über `baseColorTexture.index=0` gebunden; `texCoord` fehlt im JSON und verwendet damit das vorhandene `TEXCOORD_0`.

## 5. Tatsächlich gebundene Maps und Bildmaße

„Fehlt“ bedeutet: keine entsprechende Texturbindung im GLB-Material. Es bedeutet nicht, dass dunkle Fugen, Glanzlichter oder andere Erscheinungen nicht in das Farbbild gemalt sein könnten. Eine solche Bildgestaltung wurde hier nicht visuell bewertet.

| Design-ID | BaseColor-Bild | Metallic / Roughness | Normal | AO | Emission |
|---|---|---|---|---|---|
| `blitz` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `boru_rally` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `comet` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `gecko_velo` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `glider` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `iva_aurora` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `koloss` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `nala_comet` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `noa_tide` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `phantom` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `stella` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `terra` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `turbo` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |
| `zuri_volt` | PNG 2048 × 2048, RGB | fehlt | fehlt | fehlt | fehlt |

Jede BaseColor-Map verweist auf Textur 0 und Bild 0 der jeweiligen Datei. Alle Bilder sind im BIN-Chunk eingebettet; keine Bilddatei muss extern nachgeladen werden. Die Maße stammen aus den vollständig dekodierten PNG-Bytes, nicht aus Dateinamen oder Exportannahmen.

| Design-ID | Eingebettete PNG-Bytes | Dekodierung |
|---|---:|---|
| `blitz` | 3.033.672 | erfolgreich |
| `boru_rally` | 3.348.388 | erfolgreich |
| `comet` | 3.301.176 | erfolgreich |
| `gecko_velo` | 3.438.084 | erfolgreich |
| `glider` | 2.548.532 | erfolgreich |
| `iva_aurora` | 3.704.344 | erfolgreich |
| `koloss` | 3.935.316 | erfolgreich |
| `nala_comet` | 2.977.596 | erfolgreich |
| `noa_tide` | 2.554.732 | erfolgreich |
| `phantom` | 3.896.392 | erfolgreich |
| `stella` | 2.829.380 | erfolgreich |
| `terra` | 3.279.124 | erfolgreich |
| `turbo` | 3.514.348 | erfolgreich |
| `zuri_volt` | 3.007.616 | erfolgreich |
| **Summe** | **45.368.700** | **14 / 14 erfolgreich** |

Diese Dateigrößen sind komprimierte PNG-Quellbytes. Sie sind keine Messung des GPU-Speichers, der Godot-Importtexturen, einer Mipmapkette oder des APK-Zuwachses. 2048 × 2048 Pixel allein belegen weder geeignete Texeldichte noch scharfe beziehungsweise saubere Details.

## 6. Konkreter Normalenbefund

Gemessen wurde die euklidische Länge jedes NORMAL-Vektors. Null wurde mit einer Schwelle von höchstens `1e-12` erfasst; die zusätzliche Prüfung auf Einheitslänge verwendet eine absolute Toleranz von `0.001`. Die Zahlen zählen unterschiedliche Vertexindizes, nicht die Anzahl ihrer Wiederholungen in Dreiecken.

| Design-ID | Nullnormalen im Accessor | Davon von Dreiecken referenziert | Befund |
|---|---:|---:|---|
| `blitz` | 6 | 6 | Quellnormalen prüfen / reparieren |
| `boru_rally` | 9 | 9 | Quellnormalen prüfen / reparieren |
| `comet` | 3 | 3 | Quellnormalen prüfen / reparieren |
| `gecko_velo` | 3 | 3 | Quellnormalen prüfen / reparieren |
| `glider` | 0 | 0 | keine Nullnormalen gefunden |
| `iva_aurora` | 18 | 18 | Quellnormalen prüfen / reparieren |
| `koloss` | 0 | 0 | keine Nullnormalen gefunden |
| `nala_comet` | 28 | 28 | Quellnormalen prüfen / reparieren |
| `noa_tide` | 17 | 17 | Quellnormalen prüfen / reparieren |
| `phantom` | 3 | 3 | Quellnormalen prüfen / reparieren |
| `stella` | 6 | 6 | Quellnormalen prüfen / reparieren |
| `terra` | 0 | 0 | keine Nullnormalen gefunden |
| `turbo` | 0 | 0 | keine Nullnormalen gefunden |
| `zuri_volt` | 18 | 18 | Quellnormalen prüfen / reparieren |
| **Summe** | **111** | **111** | **10 betroffene Hüllen** |

Alle gefundenen Nullnormalen werden durch die Dreiecksindizes verwendet. Die übrigen gelesenen Normalen liegen innerhalb der genannten Einheitslängentoleranz. Beispiele konkreter Vertexindizes sowie Minimum und Maximum der gemessenen Normalenlängen stehen je Primitive in der JSON-Evidenz.

Die glTF-Spezifikation beschreibt `NORMAL` als normalisierte XYZ-Vertexnormalen. Der vorliegende Nullvektorbefund ist deshalb ein tatsächlicher Attributmangel der Quelle. **Offen bleibt seine sichtbare Wirkung.** Nicht festgestellt wurden hier die geometrischen Flächeninhalte betroffener Dreiecke, ihre Sichtbarkeit, die Importbehandlung oder die Beleuchtung im Renderer. Daraus wird kein neuer APK-Absturz oder bereits belegter sichtbarer Fehler abgeleitet.

Für eine spätere gezielte Bereinigung sind zuerst die betroffenen Vertices und angrenzenden Flächen im Originalmodell zu prüfen. Nur tatsächlich fehlerhafte Normalen beziehungsweise zugrunde liegende entartete Geometrie korrigieren; Silhouette, UVs, Texturbild, Materialzuordnung und mechanische Produktionsquellen erhalten. Danach einen neuen GLB-Hash und Manifeststand erzeugen und die betroffenen Nahansichten mit dem unveränderten Ausgangsstand vergleichen. Dies ist ein offener Folgeauftrag, keine ausgeführte Assetänderung.

## 7. Einordnung und Grenzen

Der bisherige Binärbefund für Comet, Glider und Phantom ist nun auf alle 14 Manifest-Nahhüllen ausgedehnt. Die Einzelwerte dieser drei Dateien stimmen mit `evidence/meshy-source-audit.json` überein; der neue Bericht ergänzt unter anderem Attributdaten, Indexprüfung, Bildhashes und den Normalenbefund.

Die einheitlichen Materialien belegen einen Bestand mit farbtexturierten Nahhüllen und konstanten Metallic-/Roughnessfaktoren. Für die bereits geplanten differenzierten Lack-, Kunststoff-, Metall- und Gummimaterialien fehlen in diesen Quellen eigenständig gebundene Materialkarten beziehungsweise eine getrennte Materialzuordnung. Das ist eine konkrete Produktionslücke gegenüber dem Zielbild; ein pauschales Urteil über den gegenwärtigen optischen Eindruck folgt daraus nicht.

Fehlende Tangenten sind hier zunächst ein Quellinventarfakt. Ob und wie der konkrete Godot-Import sie erzeugt, wurde nicht gemessen; die vorhandenen Quellen haben zugleich keine Normal-Maps. Bei einer späteren Normal-Map-Produktion müssen Tangentenbasis und sichtbare Nähte separat im Import und Renderer geprüft werden.

Nicht durchgeführt: neuer Godot-Import, neue Captures, Android-Test, GPU-Profiling, Topologie-/Manifold-Abnahme, Messung realer UV-Texeldichte, Lizenzprüfung der ursprünglichen Erzeugung oder umfassende künstlerische Qualitätsbewertung. Der Bericht ändert keine Laufzeitdatei und keine GLB-Datei.

## 8. Vollständige GLB-Hashes

Jeder Dateiname liegt unter `assets/kart/production/meshy/`. Sämtliche folgenden tatsächlichen SHA-256-Werte stimmen exakt mit dem Manifest überein. Git-Blobkennungen sind zusätzlich in der JSON-Evidenz aufgeführt.

### blitz.glb

Bytes: 3.771.340. SHA-256:

`90bb0b38c788c32b5ec7169df12a08d898eb09c09dd8a0cb5bfe7165a025860f`

### boru_rally.glb

Bytes: 4.128.408. SHA-256:

`f5bffd23d3a95dbe002fccca5c1f0a591f2efb28d0957e48201661273a0bb107`

### comet.glb

Bytes: 4.038.768. SHA-256:

`8feb17e921ee2c64a1cfafdb2fff305701d24256ffdc054726d7d743f0669381`

### gecko_velo.glb

Bytes: 4.162.172. SHA-256:

`a939ce258d2a4774f1337c5050df291e616abce5eae4521b363e8bde028fbc13`

### glider.glb

Bytes: 3.220.640. SHA-256:

`7bfd4d5358f84d9648dd920c3ff30bbdb2655814f91b67ce9f70fe5aff888000`

### iva_aurora.glb

Bytes: 4.446.488. SHA-256:

`adf80a9760556277ce334ebe7e210926fef0cc9576eba6a8ba3b54a21c57451c`

### koloss.glb

Bytes: 4.659.856. SHA-256:

`9f2a475faed1f2dbac01254508ae5f6ed6c9c373828341caa72cc79cefbdae1a`

### nala_comet.glb

Bytes: 3.704.176. SHA-256:

`bf1891545681b6ae1ce368de2f4a2837fe0145f511fdf4bdcdd6c2192779f99f`

### noa_tide.glb

Bytes: 3.278.228. SHA-256:

`06bb5b26551146fc82b4decb47cee26948765e4a43d2ca8004255209a1126d1d`

### phantom.glb

Bytes: 4.623.304. SHA-256:

`6b1bdb9e2d9348719ebb30a866bb8f40daeba8f2f4a89ca9f3fb73cd1b8f6a8d`

### stella.glb

Bytes: 3.541.772. SHA-256:

`ea9cd38d226a3d8394fb7156b9bf980d5d64585adf112e7dd067ed14c92d2ab0`

### terra.glb

Bytes: 3.986.076. SHA-256:

`4ba213e5cb6a57f4eb7ccfc19f35f9a5a17053c80bee6fe9aabb424064edef28`

### turbo.glb

Bytes: 4.205.864. SHA-256:

`67ab2519fab0fdc080af68efcb269d50332bb0398a233e06fab48e2f44ce0f13`

### zuri_volt.glb

Bytes: 3.712.420. SHA-256:

`5a26928fa92938b38a6081251331e31f8700fbd235995d2e197a69ed0b7fe2c6`

## 9. Prüfabschluss

**Inventar vollständig: 14/14. Herkunfts- und Hashprüfung: 14/14 bestanden. Bilddekodierung: 14/14 bestanden. Quellen mit referenzierten Nullnormalen: 10/14.** Die Gesamtbewertung lautet deshalb „vollständig untersucht, mit dokumentierten offenen Quellbefunden“ und nicht „alle Assets qualitativ freigegeben“.

Evidence-SHA-256: `8c736f913156b870c449d51824f463ee44b01e317f9f27b77e8ede9bcdca9504`.

Geänderte Repositorydateien dieses Auftrags: dieser Bericht und `evidence/fleet-material-inventory.json`. Keine Git-Mutation, kein Commit und keine Änderung bestehender Runtimequellen.
