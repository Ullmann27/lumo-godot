# Comet df1: tatsächlicher Import- und Sichtbefund

Stand: 29.11.2026. **Numerischer Comet-Teilnachweis bestanden; selektive Sichtprüfung durchgeführt; grafische Gesamtfreigabe offen.**

## Unveränderliche Quelle

- Commit df1ba481b298169b84b33748a157dc068e1c6f28.
- Workflowlauf 46314619180, Job 141508561299, Artefakt 15331881328.
- Originalarchiv 73.578.321 Bytes, SHA256 `3e70dc6a3e168d7267a2695d5ba9cbec1c11f712b24e50058218158fa010fecd`.
- Godot 4.6.3; tatsächliche Engineansichten 1280 × 720. Vier ausdrücklich bezeichnete Prüfkameraansichten, keine normale Rennkamera und kein Gerätebildratenbeleg.
- Die sieben ursprünglichen JSONs wurden persönlich gelesen und bleiben bytegleich als eigener Belegsatz gespeichert.

## Tatsächlicher A/B-Befund

Identische exportierte GLB-Bytes. Ausschließlich `meshes/force_disable_compression` wurde von false auf true gesetzt.
Alle anderen Einstellungen, insbesondere `meshes/generate_lods=true`, blieben für diesen Ursachenvergleich identisch.

| Hülle | Basisdreiecke | Offene Kanten vor → nach | Geschlossene Komponenten danach | Basisbuffer vor → nach |
|---|---:|---:|---:|---:|
| Nah |38.450|1.622 →0|19|1.366.028 →2.217.524 B|
| Mittel |9.976|1.634 →0|17|264.912 →418.704 B|
| Fern |5.676|1.634 →0|17|163.656 →260.856 B|

Danach: keine offenen oder nichtmanifold Kanten, identische tatsächliche Float32-Positionsmengen je Materialfläche,
keine aktive Attributkompression. Die zuvor verlorenen gemeinsamen Materialrandpositionen sind wieder erhalten.

Basisbuffer insgesamt 1.794.596 →2.897.084 Bytes, also **+1.102.488 Bytes / etwa 61,4 %**.
Dies umfasst keine Texturen und keine zusätzlichen internen LOD-Indexbuffer; keine Gesamt-GPU-Speicher- oder Bandbreitenmessung.

Die weiterhin beobachteten rohen internen LOD-Einträge pro Materialfläche sind [4, 6], [2, 2] und [0, 2].
Ein separater Folgeschritt soll für genau diese neu erzeugten Hüllen `meshes/generate_lods=false` setzen,
damit ausschließlich die drei eigens erzeugten Stufen zuständig sind. Dieser Schritt ist hier noch nicht geprüft
und verändert den ursprünglichen Kompressionsvergleich nicht.

## Tatsächliche Fahrer-/Auflagenprüfung

Alle 27 erfassten Comet-Zustände (neun Posen × drei Hüllenstufen) bestehen den unabhängigen aktuellen Engine-Test:
keine Körper-/Hüllen-, Schweif-/Hüllen- oder freien Schweif-/Körperschnitte,
keine enthaltenen Körper-/Schweifpunkte und keine offene ausgewählte Hülle.
Verwendet wurden die tatsächlichen unverrundeten Renderarrays, einschließlich der sichtbaren Felloberfläche.

Pedalauflagen liegen bei ungefähr 3 mm. Die Sitzauflage liegt in den üblichen Posen bei ungefähr 8 mm,
im Sprung bei 8,27 mm und beim Jubeln bei 30,46 mm innerhalb der ausdrücklich vorhandenen Bewegungsgrenze.
Diese Stichproben sind kein Nachweis für die gesamte kontinuierliche Animation,
Ausrüstungsvarianten oder andere Fahrzeugdesigns.

## Persönlich betrachtete Originalansichten

25 der 108 erfassten Bilder wurden tatsächlich betrachtet. Die unten aufgeführten Dateihashes beziehen sich
auf unveränderte Original-PNGs aus genau diesem Artefakt. Noch ungesehene Bilder erhalten keinen Sicht-PASS.

Beobachtungen:

- Das Cockpit ist tatsächlich offen; Oberkörper, Arme, Lenkrad, Beine und die innere Fußzone sind sichtbar.
  Die Figur sitzt räumlich im Fahrzeug; der frühere breite Karosseriedeckel verdeckt den Körper nicht mehr.
- Sitzen, Lenken, Driften, Beschleunigung, Sprung, Landung, Treffer und Jubeln sind in der Auswahl vertreten.
  In den betrachteten Seiten- und Schrägansichten ist kein eindeutiger zusätzlicher Körper- oder Schweifschnitt sichtbar.
  Die Rückansicht allein verdeckt Teile des Schweifverlaufs durch den Spoiler; sie beweist deshalb keinen geometrischen Abstand.
- Die Originalfigur und ihre durchgehende orange/weiße Schweifform bleiben erkennbar.
  Die weiße Spitze verliert jedoch im Studiolicht stellenweise ihre Zeichnung. Die Ursache wird hier nicht als
  Material-, Textur- oder Beleuchtungsfehler festgelegt; eine ausreichend lesbare aktuelle Lichtfassung bleibt zu prüfen.
- Mittel- und Fernstufe behalten die Comet-Karosseriefamilie. Die Fernstufe zeigt in dieser absichtlich nahen Prüfansicht
  deutliche Facetten und vereinfachte Flächen an Tür-/Schwellerbereich, Radhaus und Heck.
  Die tatsächlichen Umschaltdistanzen und die Darstellung nach Entfernung der zusätzlichen automatischen Index-LODs sind offen.
- Weiße keilförmige Flächen unter den Hinterrädern der Driftbilder und die sehr hellen großen Boostkörper stammen aus
  dem älteren Effektstand dieses isolierten Reviews. Die getrennten späteren VFX-Korrekturen sind in diesen Bildern nicht enthalten.
  Sie werden nicht als neuer Schweifschnitt ausgegeben.

### Gesehene Dateien

| Originaldatei | SHA256 |
|---|---|
| comet_seated_lod0_cockpit.png | 48adac40f673a29d7eb7d59db1160df712b118ca104d27c1ddff4e90b3306f0a |
| comet_seated_lod0_rear.png | 8ab3b8753f57d30bd0567f381abf10356595a4864dadf2f114396ef9ae8f61e7 |
| comet_seated_lod0_side.png | 75f27a6178f4e07ebd98dcfaee31592feccd338371d1514c07a514aad8c19529 |
| comet_seated_lod1_side.png | b717d319aecd953dc4e19d09d03b96fe560d5c7835b64c54312e571293ac7d3e |
| comet_seated_lod2_side.png | a2f4cf86e1f8bc18d26e0fda3f7c74f810048d8527a344a74c657f72b1976ef5 |
| comet_left_lod0_rear_quarter.png | 1b0dcc5b7659eca852f016466f440c547bb53cd088fb9f0ab586241fe505385f |
| comet_right_lod0_cockpit.png | ed6dcdf5db3aabc5ea7810c72c25a01337ecd90838826327f6de39bb92ade4fb |
| comet_drift_lod0_rear.png | ece059d8fbd133ee51c894e675b74760dac4f10af1a5ecfa919d31be0d46a045 |
| comet_drift_lod0_side.png | b5b5d1960923ed6a16f4b12f51e22966a5f43bcc59bebdca2f061732fc5cc350 |
| comet_drift_lod0_rear_quarter.png | 92e04250bd56f8537d8f7901ee8c578a54083705c8726f2a1e6720d51838c33e |
| comet_drift_lod2_rear_quarter.png | 92520d792ca0343945de44846acf41ee4d106bcc0af6bd3addfb2e7f0b841b55 |
| comet_boost_lod1_rear_quarter.png | 0351b17aff28c8a7977f2637200d63571edf2160a47dc2a6f670946b316b255f |
| comet_jump_lod1_side.png | 10d7625bb555a65827f6e161abf20d9af371c7925454310247ee637319ea7400 |
| comet_landing_lod0_side.png | 80d1127b055faa595eeed5f2c059fcf6d580a8fe65c97662e1a0091083ec2c5a |
| comet_landing_lod0_rear.png | 774aa5bf5ae629e7f2c635cd5e19654be171969422a34136815907d7e01f901e |
| comet_landing_lod0_rear_quarter.png | e4c2e5dd3b25b0f21cb1e0722faf72a57edbe6735a05c3e03a61c39927143e80 |
| comet_landing_lod2_rear_quarter.png | 080c89a2596af3f633382f1fd6184838fb8bc9d79d4ea2248fd31a1f8767f097 |
| comet_hit_lod0_rear.png | e067bbbe453d05aa29a7face0be62f6e9f38e0ee251af1a26621a42d2c80f131 |
| comet_hit_lod0_side.png | 7ec6f50e3f0de28fbc4d00f70afd3ff7fa3747808598ba407b857bc17afc41ca |
| comet_hit_lod0_rear_quarter.png | 46e9b71480dd7f659a0164eecc8418bfec142cd52d77b32f5690c878034ec52b |
| comet_hit_lod2_rear_quarter.png | 8b955c3d8317c515e5e15d1d8f4e9915c81ac03a529751307392329ff570a8b8 |
| comet_celebrate_lod0_rear.png | 1b94fd3c6671b53b422cc85bd4fd0e3d0f81b92c0d5e10d230883fd36b1101e8 |
| comet_celebrate_lod0_side.png | 5c048bbbbb9215a298853a8c35328740c45a9ea3f02ac11480b7ccc9678ddfdc |
| comet_celebrate_lod0_rear_quarter.png | e99c57a7eba76df40c7363b10d084302f565ea2e78eff1a1d382cae30d080864 |
| comet_celebrate_lod2_rear_quarter.png | 9452f6c277f99d32df17958a7d4f9795424a508004ae7cdc10a996dca90a772c |

## Offene Abnahme

- Separater tatsächlicher Importnachweis: unveränderte orientierte Float32-Basisdreiecke, null interne Index-LODs.
- Vollständige aktuelle Posen-/Kamera-Sichtprüfung und tatsächliche LOD-Umschaltung während der Fahrt.
- Schärfe/Zeichnung des weißen Fells und Kontrolle des gesamten sichtbaren Schweifvolumens in brauchbarer Beleuchtung.
- Kontinuierliche Animation, tatsächliche Ausrüstung, alle 24 Designs, normaler Rennkameraeinsatz und Zielgerät.
