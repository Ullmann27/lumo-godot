# Abgegrenzte Art-Folgekandidaten nach der Sichtung von 36 Legacy-Passagen

Stand: 29. November 2026. Die folgenden Änderungen sind als Quellblobs gesichert. **Sie sind noch keine grafisch freigegebenen Spielstände.** Laufende Mine- und Winterprüfungen wurden für diese Änderungen nicht umgebaut. Commit-/Workflowzusammenstellung bleibt beim Integrationsowner.

Die vollständige [Legacy-Sichtprüfung](LEGACY_VISUAL_REVIEW_4CE5A11C.md) und ihre [36 Originalbilder betreffende Hashakte](evidence/legacy_visual_review_4ce5a11c_working.json) bleiben auf 4ce beschränkt. Der neuere Apex-Meerbefund wurde zusätzlich am unveränderten03016-Original gesehen: Run 46313471638, Commit 03016b235de81333d94c74adf55c93d6badc2b9f, Artefakt 15331665074; `states/apex_coast_drift_release_drift_release.png`, PNG-SHA256 08d2eec735555e766b40d60d0335a9de9a8eda8e0a02622ba169da53b96eb562, 788,469673847231 m bei 6,61666666666665 s, 1280×720/high/GLCompatibility. 657 Draw Calls und 642.061 Primitive sind Zähler, keine Gerätebildzeit.

## Apex: sichtbare Siedlungen und begrenzte Seeoberfläche

Mine-Umgebung mit unverändertem Boden aba und Kontextfix2ab; ersetzt den separaten Küstenstand4cc/beinhaltet dessen noch ungeprüfte Siedlungen.

**Status:** Noch nicht in Godot ausgeführt oder im neuen Rennbild gesehen.

**Erforderliche Prüfung:** REFERENCE_SETTLEMENT_VISIBILITY_OK; strikter Shader-/World-Bau; normale Apex-Start/Küste/Hafen- und Drift/Meeraufnahme mit tatsächlichem Material-/Szeneninventar.

| Datei | Gesicherter Quellblob |
|---|---|
| `scripts/games/kart_reference_environment.gd` | `be27037f0ab343d47a844063bad7d8e5c6b91395` |
| `scripts/games/kart_reference_settlements.gd` | `ac36a1f49006eb838b5948c38c0e482eccd2535f` |
| `scripts/tests/kart_reference_settlement_visibility.gd` | `fba6dec5465b644858c148d35e5324de38dd9a60` |
| `assets/shaders/kart_reference_water.gdshader` | `e8184219f69042be6ac519f2dff967294d99308c` |

## Kristall- und Tempelgewölbe

Exakter 4ce-AdventureTunnel-Builder; nur die vorhandene Innengewölbeoberfläche dieser beiden Strecken erhält Material und metrische UVs.

**Status:** Noch nicht in Godot ausgeführt oder im neuen Rennbild gesehen.

**Erforderliche Prüfung:** CATALOG_TUNNEL_FINISH_OK (vier echte Welten high/low); zwei normale Mechanikpassagen crystal_canyon und jungle_temple.

| Datei | Gesicherter Quellblob |
|---|---|
| `scripts/games/kart_adventure_tunnels.gd` | `e44311a63cc5604db593eac6cc82a30375a6a1dc` |
| `scripts/games/kart_catalog_tunnel_finish.gd` | `4c17ca4b31b62b43d0105a48d767d06d25042b53` |
| `assets/shaders/kart_catalog_tunnel_surface.gdshader` | `94f97c555486dd2b1a0c295d93e851d250c88a7c` |
| `scripts/tests/kart_catalog_tunnel_finish_regression.gd` | `deb78e41643f3cc84aa694712135f44f5b890de1` |

## Sonnenhafen: echte Pavillongründung und Architekturfreiraum

CatalogQuality auf dem bestandenen Lifecyclefix aaf64; übrige 17 Themen unverändert.

**Status:** Noch nicht in Godot ausgeführt oder im neuen Rennbild gesehen.

**Erforderliche Prüfung:** CATALOG_PAVILION_GROUNDING_OK (zwei echte Welten high/low); alter Materialbatchtest; tatsächliche neue Sonnenhafen-Landmarkenaufnahme.

| Datei | Gesicherter Quellblob |
|---|---|
| `scripts/games/kart_catalog_quality.gd` | `1ae2ee976de917fb490191d2be7002a5f48f17c7` |
| `scripts/games/kart_catalog_pavilion_grounding.gd` | `b2448f75e585bc36c6c9a4e057ebc649f9178274` |
| `scripts/tests/kart_catalog_pavilion_grounding_regression.gd` | `7c9e20dc5164c5962729da0da509cd0b7218dd68` |

## Candy Cloud: Material der Regenbogenfahrbahn

Original kart_candy_road aus 4ce, keine Licht-/Umgebungsänderung.

**Status:** Noch nicht im Renderer ausgeführt oder im neuen Rennbild gesehen.

**Erforderliche Prüfung:** Strikter Shaderimport; normale Candy-Passage ohne dichten Boostvorhang, plus tatsächliches Szeneninventar wegen der bisherigen hohen Primitivezahl.

| Datei | Gesicherter Quellblob |
|---|---|
| `assets/shaders/kart_candy_road.gdshader` | `7efb4b6b306e5100f3df58170f6276389bee900b` |

## Inhalt und Zuständigkeitsgrenzen

- Die neuen Apex-Siedlungen liegen aus aktuellen Abschnittsgrenzen abgeleitet näher an der Fahrbahn. Sie verwenden drei gebackene Hausvarianten aus dem vorhandenen Sonnenhafen-Kit und dessen bestehenden räumlichen Instanzweg. Grundstück und Geländeauflage werden geprüft. Die tatsächliche Sichtbarkeit muss der neue echte World-Sichttest und anschließend das Rennbild bestätigen.
- Der Seezweig wird ausschließlich über `open_sea=true` im Apex-Builder aktiviert. Lange Wellenphasen erhalten eine seitliche Modulation; gemalte weiße Kammstreifen entfallen. Unterirdischer See und Minefluss behalten den bisherigen Shaderzweig. Es gibt keinen neuen Tiefenpufferzugriff, keine zusätzliche Wasserfläche und keine Änderung der Wasserstrahl-/Hai-/Warnzustände.
- Die beiden Tunnel behalten ihre vorhandenen Dreieckspositionen, Normale, Palette und Warninstanzen. UVs folgen tatsächlichen Straßen- und Gewölbemetern. Tempelstein erhält versetzte Steinlagen, Kristallgestein begrenzte Mineralbänder. Der feine Oberflächennormalenanteil entfällt bei LOW; die Makrostruktur bleibt. Es entsteht kein weiterer Drawpass und kein zusätzliches Licht.
- Der Sonnenhafen-Pavillon verwendet echte bereits emittierte `SculptedIslandTerrain`-Dreiecke. Er wird nicht über bestehende Box-/Roof-/Tower-Architektur gelegt; sein vollständiger Grundriss wird auch gegen benachbarte Fahrbahnen geprüft. Sechs tatsächliche Pfosten reichen in das Gelände, vier Dachstützen verbinden Deck und Dach. Alle Teile verwenden vorhandene räumliche Meshbatches. Kein anderer Streckenplan wird verändert.
- Candy Cloud behält ihre Regenbogenidentität, bekommt eine begrenzte nichtmetallische Glasur statt der bisher sehr glatten metallischen Antwort. Nur der Roadshader ändert sich. Warnpfeile, Items, Umgebung, Kamera, Physik und globale Belichtung bleiben im bestehenden Owner.

## Bereits verfügbare, eng begrenzte Prüfbeobachtung

Die neuen analytischen See-Wellenableitungen wurden in einem separaten CPU-Rechenvergleich an 2048 Positionen gegen zentrale finite Differenzen geprüft: maximaler Gradientenfehler 8,504529441788478e−10; größte beobachtete Neigung 0,10301371788582925; Mischfaktor 0,3528545923493973 bis 0,4074422280162023. Das betrifft die mathematische Nahfeldfunktion bei Einheitsgewichten, nicht die Übergänge der bildschirmabhängigen Filterung. Es war kein Godot-/Shader-/GPU-/Fahrtest und begründet keine Bildfreigabe.

Unabhängig hiervon meldete die Integration nach dem Mountain-Kontextfix 2ab489 den erfolgreichen tatsächlichen World-/39-Blick-Gate und den 100-ms-Fahrtest im Mine-Folgestand `81b2e07b358907cdc49e6b7c10e982d9545bcc76` / Run 46313698864. Die Integration meldet inzwischen auch den erfolgreichen normalen Vollfahrtjob. Die Originalwerte und Bildsichtung sind weiterhin getrennt offen; aus dieser Meldung wird kein Artpass der oben stehenden neuen Pakete abgeleitet.
