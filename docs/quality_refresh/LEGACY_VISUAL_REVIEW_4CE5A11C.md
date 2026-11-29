# Sichtprüfung der 18 Bestandsstrecken – reale Passagen im Stand 4ce5a11c

Stand: 29. November 2026. **Alle 36 vorgesehenen Originalbilder wurden tatsächlich angezeigt und geprüft: je eine Mechanik- und eine Landmarkenpassage für jede der 18 Bestandsstrecken. Keine Strecke erhält dadurch eine vollständige Grafikfreigabe.** Die Bilder zeigen weiterhin konkrete Qualitätsmängel. Diese Sichtprüfung ergänzt die automatischen Vollrunden; sie ersetzt weder menschliche Fahrproben noch Messungen auf Android/Fold7.

## Quelle und Prüfgrenzen

Quelle ist ausschließlich Commit `4ce5a11c18e406ce9aa830e2c1240ba230ae04e9`, [QA-Run 46306611283](https://github.com/Ullmann27/lumo-godot/actions/runs/46306611283), Artefakt `15329171822` (`LUMO-KART-REFERENCE-LEGACY-46306611283`). Das ursprüngliche ZIP hat 67.383.218 Bytes und SHA256 `982645383e4a94b525d31d406328580d49f8e1bca8fa5faf2a23f23cb42191f8`. Die Gesamt-Run-Metadaten enthalten `failure`; die erfolgreich abgeschlossene Legacy-Fahrt und diese Bildsichtung sind getrennte Teilnachweise und machen den Gesamt-Run nicht nachträglich grün.

Die Aufnahmen entstanden bei der tatsächlichen ersten Vorwärtsdurchfahrt mit normaler Rennkamera, ohne nachträgliches Versetzen für das Bild. Sie sind jeweils 1280 × 720 Pixel im Profil `high`, Renderer `gl_compatibility`. Angezeigte Draw Calls und Primitive sind Renderzähler des CI-Renderers, keine Bildzeit- oder Fold7-Messung. Die sechs lesenden Relay-Auswahlen prüften Run, Commit, Versuch, Artefakt, ZIP-Digest, PNG- und Frame-Hashes. Sie haben keine Bilder gerendert, skaliert oder retuschiert. Die [vollständige Einzelbildakte](evidence/legacy_visual_review_4ce5a11c_working.json) enthält alle Originalpfade, SHA256-Werte, tatsächlichen Positionen, Kameradaten und Sichtbefunde. Der historische Dateiname `working` bleibt aus Linkkontinuität erhalten; ihr Status ist jetzt `VIEWING_COMPLETE_VISUAL_ACCEPTANCE_OPEN`.

Die zwei ausgewählten Blickpunkte decken keine ganze Runde visuell ab. Viele Bilder enthalten echte Boosts oder Items; deren helle Effekte werden ausdrücklich von der Umgebungsbeleuchtung unterschieden. Fehlende Sichtbarkeit einer neuen Landmarke in einer Aufnahme beweist nicht, dass sie nicht gebaut wurde; umgekehrt beweist ein gebautes Objekt keinen sichtbaren Qualitätsgewinn.

## Konkrete gemeinsame Befunde

- Die Schnee- und Dünenmaterialkorrekturen sind in echten Passagen sichtbar. Der Winterhinweis „EIS LINKS / Rechts sicher“ ist erkennbar; auf dem Anflug bei 901,524 m überdecken drei große Items jedoch einen Teil der anschließenden Entscheidung. Die eigentliche Eisfläche beginnt erst später. Diese Darstellung ist an den gemeinsamen Item-Owner weitergegeben.
- Die Wurzelpassage des Zauberwalds bildet einen räumlichen Tunnel; die Windwerk-Fachwerkbrücke ist konstruktiv nachvollziehbar. Holo City rahmt die Strecke tatsächlich mit naher Architektur. Diese Stärken sollen erhalten bleiben.
- Kristall- und Tempelgewölbe bleiben in den Mechanikbildern große flache Farbflächen. Der konkrete Owner `kart_adventure_tunnels.gd/ContinuousInnerVault` ist identifiziert. Ein enger Materialkandidat für genau diese zwei Strecken ist separat implementiert, aber noch nicht ausgeführt oder bildlich freigegeben.
- Der zusätzliche Sonnenhafen-Pavillon steht in der Landmarkenaufnahme sichtbar über dem Gelände, ohne ausreichende tragende Verbindung, und überlagert optisch ein kleines Haus. Dieser Fehler betrifft die räumliche Platzierung des Artpasses; eine erfolgreiche Rundfahrt löst ihn nicht.
- In mehreren Welten dominieren weiße Booststreifen, Jetkerne und Itemprismen. Sie rechtfertigen keine pauschale weitere Abdunklung aller Umgebungen. Der VFX-/Item-Owner bearbeitet diese gemeinsamen Ursachen getrennt.
- Candy Cloud zeigt an der Landmarke 739 Draw Calls und 1.957.380 Primitive, Zauberwald an der Mechanikpassage 1.032 und 1.473.248. Das sind Belastungsindikatoren. Ein lesendes Szeneninventar ist erforderlich, um reale Objekt-/Materialanteile und reduzierbare Ferngeometrie zu bestimmen; aus dem Gesamtzähler wird kein einzelner Verursacher erfunden.

## Einzelstand je Strecke

### sonnenhafen

**Eigene Identität:** Unterirdische schnelle Hafenpassage mit gestapelten Felsformen, Kristallen und einer angekündigten Schranke. Panorama-Sprung entlang der Küste mit Regattapavillon, Ballons und Hafenstrecke.

**Im aktuellen Bild gelungen:** Fahrbahn, Gegner und rotweiße Schranke bleiben erkennbar; die dunkle Passage unterscheidet sich vom Küstenaußenbereich. Die Rennstraße und das vorliegende Küstenpanorama sind als Sonnenhafen erkennbar.

**Sichtbare Mängel:** Sehr helle weiße Pfeile und flache graue Block-/Kristallformen bestimmen die Ansicht; die komplexe Szene zeigt hier wenig glaubwürdiges Gestein. Der zusätzliche Pavillon steht sichtbar ohne tragende Verbindung über dem Gelände und kollidiert optisch mit einem kleinen Haus darunter; Meer und Küstenflächen bleiben flach.

**Nächster eigener Grafikschritt:** Tunnelwand und Gesteinsmaterial nach tatsächlich verwendetem Builder bearbeiten; Dekoration von Streckenpfeilen trennen und äußeren Hafen separat sichten. Pavillonplatzierung gegen vorhandene Architektur prüfen und einen echten Geländesockel bzw. konstruktive Stützen schaffen; Meer und Ufer später im eigenen Sonnenhafenprofil verfeinern.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 1303.750 m | 609 | 976632 | `legacy/sonnenhafen_catalog_mechanic.png` |
| Landmarke | 615.940 m | 632 | 895304 | `legacy/sonnenhafen_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### zauberwald

**Eigene Identität:** Durchfahrbarer Baumtunnel mit Wurzelbögen, warmem Boden und sichtbarem Ausgang. Offener Waldabschnitt mit Blätterdach, grünbrauner Fahrbahn und Wasser im Hintergrund.

**Im aktuellen Bild gelungen:** Räumliche Tiefe und Fahrbahnführung funktionieren im gezeigten Tunnel; Zierkanten sind gegenüber dem früheren Neonbefund zurückgenommen. Die Pflanzenstaffelung und bernsteinfarbene Straße sind auch außerhalb des Tunnels erkennbar.

**Sichtbare Mängel:** Rinde trägt ein sehr dichtes gleichförmiges Muster; warme Effektflächen und zahlreiche Lichtpunkte konkurrieren stellenweise mit der Straße. Hohe aktuelle Szenenzähler. Einzelne große einfache Kronenteller mischen sich mit den detaillierten Originalpflanzen; Blattglanz ist teilweise sehr hell; Außenwelt endet flach.

**Nächster eigener Grafikschritt:** Nahes Rindenmaterial und tatsächliche sichtbare Pflanzen-/Bogenbatches prüfen; Landschaftsdetail nur außerhalb der wichtigen Sichtachse verdichten. Doppelte primitive Baumdekoration anhand des Builders entfernen oder durch vorhandene LOD-Bäume ersetzen und sichtbare Blattoberflächen gezielt abstimmen.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 899.200 m | 1032 | 1473248 | `legacy/zauberwald_catalog_mechanic.png` |
| Landmarke | 1464.748 m | 896 | 1285105 | `legacy/zauberwald_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### bergwelt

**Eigene Identität:** Sternen-/Wolkenpassage mit Sprung links, sicherer rechter Route und Observatoriumszeichen. Panorama-Flug zwischen Sternenlampen, Wolkeninseln und Sternenrampe.

**Im aktuellen Bild gelungen:** Die Wahl zwischen Sprung und sicherer Linie ist vor dem Hindernis klar beschriftet. Sprunglinie und rechter Straßenfortsatz sind erkennbar; Sternenmotive geben der bestehenden Himmelswelt eine klare Identität.

**Sichtbare Mängel:** Sehr starke violette/blaugrüne Flächen und flache Kulisse; nahe Bergformen fehlen in diesem Blick. Die Bühnenmischung wirkt wenig räumlich. Rampe ist sehr reinblau und flächig, Inseln haben harte Tellerformen und weit auseinanderliegende Kleinstpflanzen.

**Nächster eigener Grafikschritt:** Die bestehende Sternen-Bergwelt über tatsächliche Kamm-/Inselformen und klar abgegrenzte Materialflächen vertiefen, ohne das etablierte Thema umzudeuten. Himmelsinseln mit abgestuften Fels-/Wolkenkörpern und sinnvoll nahen Sternenobservatorien ausarbeiten; keine unmotivierte Umdeutung zur realistischen Alpenstrecke.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 713.771 m | 908 | 999256 | `legacy/bergwelt_catalog_mechanic.png` |
| Landmarke | 1596.557 m | 942 | 1059483 | `legacy/bergwelt_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### holo_city

**Eigene Identität:** Nächtliche Stadt mit gläsernen Türmen, Datenkluft-Sprung und getrennter sicherer Route. Nachtfahrt zwischen nahen Glasfassaden, Neonbändern und einer klar angekündigten Linkskurve.

**Im aktuellen Bild gelungen:** Die Sprungentscheidung und der Straßenverlauf sind vor einer deutlich eigenen Stadtsilhouette lesbar. Die Gebäude rahmen die Strecke tatsächlich; Tiefe und Stadtidentität funktionieren besser als auf vielen offenen Welten.

**Sichtbare Mängel:** Dunkelblaue Straße/Kartflächen und sehr helle Zierpfeile besitzen wenig Zwischentöne; Gebäude sind häufig einfache wiederholte Quader. Helle vertikale Lichtleisten und Bodenlichtflecken erzeugen starke lokale Spitzen; Gebäudeflächen wiederholen dieselben Fensterblöcke.

**Nächster eigener Grafikschritt:** Stadtfassaden mit Sockeln/Unterführungsdetails staffeln und nur dekorative Neonflächen materialgerecht abstimmen; Sprunghinweise unberührt lassen. Dekorative Fassadenleuchten und raues/glattes Gebäudematerial differenzieren, einzelne nah sichtbare Straßensockel ergänzen; Leuchtkurvenhinweise erhalten.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 949.379 m | 891 | 1020870 | `legacy/holo_city_catalog_mechanic.png` |
| Landmarke | 1595.890 m | 762 | 936166 | `legacy/holo_city_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### crystal_canyon

**Eigene Identität:** Violetter Kristalltunnel mit wiederholten Spanten und leuchtenden Wandkristallen. Tatsächlicher Sprung über eine Schlucht zwischen Felsinseln mit großen türkisfarbenen Kristallen.

**Im aktuellen Bild gelungen:** Kommende Kurve und Gegner bleiben im Tunnel sichtbar. Absprungkante, gegenüberliegende Landung und räumliche Lücke sind klar sichtbar; Kristalle geben der Umgebung eine eigene Silhouette.

**Sichtbare Mängel:** Sehr gleichförmiger röhrenartiger Raum, flache Wandflächen und weiße Spanten; die große Geodenänderung allein verbessert diese Passage nicht. Sehr große einförmige Kristallkörper auf glatten Inselhügeln; Felsen zeigen grobe Wiederholungsstruktur, ferne Welt bleibt flach.

**Nächster eigener Grafikschritt:** Den tatsächlichen Tunnelmaterialbesitzer identifizieren und Felsrelief, Wandabstände sowie dekorative Kristallfacetten separat verbessern. Kristallgruppen über Formgrößen und lokale Gesteinsbettung staffeln; vorhandene Felsoberfläche mit stimmigem Weltmaßstab und normaler Rennkamera prüfen.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 271.644 m | 797 | 878448 | `legacy/crystal_canyon_catalog_mechanic.png` |
| Landmarke | 830.793 m | 956 | 734846 | `legacy/crystal_canyon_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### jungle_temple

**Eigene Identität:** Grüner Tempeltunnel mit beweglichem Durchgang und steinfarbener Fahrbahn. Steinterrasse mit Säulenportal an einer geschwungenen Tempelstraße.

**Im aktuellen Bild gelungen:** Der Durchgang, die freie Fahrbahn und die nächste Tunnelöffnung sind im gezeigten Moment gut erkennbar. Das Portal ist als eigener Tempelbaustein sichtbar, Kurvenführung und Gegner bleiben gut lesbar.

**Sichtbare Mängel:** Große glatte grüne Tunnelpolygone und wiederholte Spanten vermitteln wenig Mauerwerk oder Tempelarchitektur. Portal, Bäume und wenige Gebäude stehen weit auseinander auf einer großen flachen Außenfläche; zusammenhängende Dschungellandschaft fehlt.

**Nächster eigener Grafikschritt:** Gezielt den Tempeltunnel mit passendem vorhandenen Steinmaterial und erkennbaren Bauteilanschlüssen verbessern; beweglichen Durchgang und seine Signale getrennt erhalten. Tempelplateau und nahe Ufer-/Dschungelstaffelung verbinden, vorhandene Pflanzen in wenigen gut sichtbaren Gruppen platzieren; keine zusätzliche Warnhindernisfolge.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 1118.621 m | 973 | 963226 | `legacy/jungle_temple_catalog_mechanic.png` |
| Landmarke | 1552.787 m | 800 | 757544 | `legacy/jungle_temple_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### candy_cloud

**Eigene Identität:** Zuckerwellen mit Regenbogenfahrbahn, Gebäckformen und fernem Märchenschloss. Regenbogenstraße am Zuckerkarussell vor einem violetten Tunnel.

**Im aktuellen Bild gelungen:** Eigene Farbwelt, Schloss und Gebäckformen unterscheiden die Strecke klar von den anderen Welten. Karussell und Regenbogenstrecke sind als eigene Süßigkeitenwelt erkennbar.

**Sichtbare Mängel:** Die Regenbogenfahrbahn und Boostlinien laufen bis in Weiß zusammen; Plattformränder und einzelne Zuckerkörper wirken sehr schlicht. Auch ohne dichten Boostvorhang überstrahlen Cyan-/Mintflächen und gelbe Pfeile die Fahrbahn; Himmel, Tunnelhülle und Boden bleiben sehr leer. Hoher tatsächlicher Primitive-Counter.

**Nächster eigener Grafikschritt:** Nur das Candy-Fahrbahnmaterial in seinem Helligkeitsumfang begrenzen und farbige Spuren lesbar erhalten; Zuckerarchitektur an der tatsächlichen Wellenpassage ausarbeiten. Fahrbahnglasur und essbare Materialfarben gezielt kontrastieren; Karussell-/Ferngeometrie mit Inventar und vorhandenen LODs reduzieren.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 1465.730 m | 844 | 1717646 | `legacy/candy_cloud_catalog_mechanic.png` |
| Landmarke | 959.197 m | 739 | 1957380 | `legacy/candy_cloud_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### volcano_night

**Eigene Identität:** Dunkle Vulkanfahrt mit Lavasee, Basaltformen und Feuerstellen. Lavapuls-Kurve zwischen Basaltschloten und rotem Industriegebäude.

**Im aktuellen Bild gelungen:** Orange Lava und dunkle Felsen ergeben eine eigenständige Nachtidentität. Warme Gefahrenankündigung, dunkle Basaltspur und Vulkanmotiv sind auch ohne dichten Boostvorhang getrennt erkennbar.

**Sichtbare Mängel:** Sehr helle Fackelkerne, große Leuchtpfeile und starke Booststreifen überlagern feine Fahrbahn- und Materialinformationen; Felsen bleiben schlicht. Basaltformen und rote Schlotkörper bleiben glatt; Fahrbahn-Lavazeichnung ist großflächig und wiederholt sich deutlich.

**Nächster eigener Grafikschritt:** Vulkanstein mit realem Oberflächendetail und zusammenhängender Form bearbeiten; dekorative Feueremission gezielt begrenzen, echte Gefahrenwarnungen erhalten. Bestehenden Basalt und Industriekörper mit Material-/Kantendetail verfeinern; Lavawarnung und freie Außenspur unverändert lesbar halten.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 1015.379 m | 785 | 743750 | `legacy/volcano_night_catalog_mechanic.png` |
| Landmarke | 853.838 m | 706 | 650896 | `legacy/volcano_night_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### winter_sprint

**Eigene Identität:** Anfahrt zur tatsächlichen Eisentscheidung links mit sicherer rechter Spur und naher Schneekuppe. Überhöhte Schneekurve mit Hütte, Schneespitzen und erkennbarer blauer Fahrbahnstruktur.

**Im aktuellen Bild gelungen:** Das Schild EIS LINKS / Rechts sicher ist klar und passt zur angekündigten Spurwahl; blaue Schneefahrbahn zeigt Struktur. Die überhöhte Fahrbahn und ihr Schatten sind im aktuellen Bild deutlich lesbar.

**Sichtbare Mängel:** Drei große Itemprismen liegen in der Bildmitte und verdecken den folgenden Straßenabschnitt; der eigentliche Eisfleck beginnt erst hinter der Kameraposition. Sehr harte Treppenschatten und schlichte große Schnee-/Hüttenkörper; die eigentliche Eisentscheidung ist in dieser späteren Ansicht nicht abgebildet.

**Nächster eigener Grafikschritt:** Weitere Ansicht während der Überfahrt des Eisbandes aufnehmen; Schild/Grip erhalten und den gemeinsamen Itemdarstellungsbefund getrennt beheben. Schnee- und Eispassage zusätzlich aus ihrer tatsächlichen Überfahrt prüfen; nahe Hütte und Schneekanten ausarbeiten, Schattenprofil separat messen.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 901.524 m | 644 | 597205 | `legacy/winter_sprint_catalog_mechanic.png` |
| Landmarke | 1560.877 m | 449 | 498914 | `legacy/winter_sprint_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### galaxy_ringway

**Eigene Identität:** Orbitstraße mit Planetenringen, Relais und Sternenhimmel. Raumstation mit gewölbter Passage, Planeten und markiertem freien Straßenrand.

**Im aktuellen Bild gelungen:** Die Fahrbahn hat einen begrenzteren blauen/violetten Ton und eine sichtbare Linie durch die Kulisse. Die violettblaue Fahrbahn und die Kegel am Rand bleiben gegenüber dem Weltraum abgesetzt.

**Sichtbare Mängel:** Große flach beleuchtete Planeten und starke weiße Boostlinien dominieren; seitliche Leuchtflecken sind sehr hell. Boosteffekt dominiert Vordergrund; große Stationselemente sind sehr einfach, kleine Lichtkerne stark weiß.

**Nächster eigener Grafikschritt:** Eigene Planeten-/Relaismaterialien mit Formschattierung und räumlicher Staffelung überarbeiten; Boostüberlagerung gemeinsam mit der Kamera prüfen. Wenige Stationselemente mit klarer Hülle und Schatten staffeln; Vergleich ohne aktiven Boost ergänzen, bevor Lichtprofil weiter geändert wird.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 554.576 m | 892 | 1002585 | `legacy/galaxy_ringway_catalog_mechanic.png` |
| Landmarke | 920.720 m | 616 | 755420 | `legacy/galaxy_ringway_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### desert_drift

**Eigene Identität:** Warme Wüstenfahrt zwischen den neu geformten Dünen und einer bestehenden Glasstadt. Warme Dünenpassage mit Toren, Fackeln, Turbofeld und fernem Felsdurchgang.

**Im aktuellen Bild gelungen:** Die asymmetrischen Dünen liegen tatsächlich fahrnah und sind deutlich als räumliche Formen sichtbar. Die neuen asymmetrischen Dünenformen sind im echten Rennbild erkennbar; Straße und Dünen haben unterschiedliche Helligkeit.

**Sichtbare Mängel:** Booststreifen und heißer Jetkern überstrahlen Vordergrund; futuristische Hochhäuser und flache Baumteller bleiben stilistisch uneinheitlich zur neuen Wüste. Die Landschaft ist noch karg; Fackeln sind weiße Lichtkerne, die Tore wirken sehr schematisch.

**Nächster eigener Grafikschritt:** Vorhandene Stadt-/Oasenidentität bewusst zusammenführen, nahe Bäume und Übergänge ausarbeiten; echte Dünenwirkung nicht aus dem Boostframe allein beurteilen. Vorhandene Wüstenarchitektur/Vegetation an sichtbaren Blickpunkten staffeln und dekorative Fackelgehäuse ausarbeiten.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 279.293 m | 1006 | 936309 | `legacy/desert_drift_catalog_mechanic.png` |
| Landmarke | 846.663 m | 732 | 772280 | `legacy/desert_drift_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### learning_lab

**Eigene Identität:** Molekül-Kuppe zwischen modularen blauen Laborgebäuden und technischen Leuchten. Langer heller Versuchstunnel mit strukturierten Fahrbahnplatten und seitlichen Gerätefeldern.

**Im aktuellen Bild gelungen:** Fahrbahnfliesen und Gebäude trennen sich jetzt voneinander, die Kuppenvorwarnung ist lesbar. Straßenverlauf und dunklere Gewölbewand bleiben gut getrennt; die frühere vollständig weiße Fläche ist in dieser Ansicht nicht vorhanden.

**Sichtbare Mängel:** Die Stadtblöcke wirken gleichförmig; große weiße Pfeile und einzelne überhelle Fenster haben kaum Materialzeichnung. Gewölbe ist eine gleichmäßig gemusterte flache Röhre; Geräte bestehen überwiegend aus schlichten Rechtecken, Wiederholung wird sichtbar.

**Nächster eigener Grafikschritt:** Gezielt Laborfassaden und nichtmechanische weiße Leuchtflächen ausarbeiten; Hinweise und Gefahrensymbole unverändert erhalten. An bestehenden Gewölbesegmenten technische Fugen und reale Materialteilung ergänzen; wenige erkennbare Laborgeräte statt zusätzlicher Leuchtflächen.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 393.294 m | 641 | 973800 | `legacy/learning_lab_catalog_mechanic.png` |
| Landmarke | 978.808 m | 738 | 906404 | `legacy/learning_lab_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### jungle_emerald_3600

**Eigene Identität:** Holzweg nach erfolgreicher Landung unter dichtem Dschungelblattwerk. Dichtes Blätterdach über einer erhöhten hölzernen Forschungsstraße.

**Im aktuellen Bild gelungen:** Plankenfahrbahn, Holzgeländer und dichtes Blattwerk geben dieser Strecke einen eigenen nahen Raum. Originalbäume bilden im aktuellen Bild einen zusammenhängenden Raum statt bloßer einzelner Kronen.

**Sichtbare Mängel:** Blätter sind sehr groß, grell und überdecken die seitliche Tiefe; vereinfachte kugelige Baumkronen widersprechen der übrigen Pflanzengeometrie. Viele Blätter und die Fahrbahn liegen im selben hellgrünen Tonbereich; niedrige Vegetation und Deckrand verlieren teilweise ihre Trennung.

**Nächster eigener Grafikschritt:** Die primitive Camp-Bepflanzung durch bereits vorhandene Dschungelbäume ersetzen und das tatsächliche Blattlicht/Detailbudget gezielt prüfen. Fahrbahnholz und nahe Blattmaterialien aus ihren tatsächlichen finalen Ownern abstimmen; durch Szeneninventar redundante Kronen/ferne Geometrie bestimmen.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 1857.323 m | 832 | 553212 | `legacy/jungle_emerald_3600_catalog_mechanic.png` |
| Landmarke | 1605.333 m | 731 | 440400 | `legacy/jungle_emerald_3600_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### riesengarten_2400

**Eigene Identität:** Fahrt im Riesenmaßstab zwischen großen Blättern und Pflanzenbögen auf gepflasterter Gartenstraße. Fahrt auf breiten Gartenplanken zwischen riesigen Blumen, Häusern und Spielzeugeisenbahn.

**Im aktuellen Bild gelungen:** Die gebogene Pflasterfahrbahn und die Blattkulisse machen das Gartenthema unterscheidbar. Größenverhältnisse und Spielzeug-/Pflanzenkombination machen den Riesenmaßstab gut erkennbar.

**Sichtbare Mängel:** Nahe Pflanzen, Bögen und Hintergrundhügel bleiben sehr glatt und flächig; große einfache Außenwand wirkt wie Bühnenbegrenzung. Große Planken und Gebäudewände sind nahezu detailfrei; helle Blumenstiele und Gras bilden eine sehr gleichmäßige Farbe.

**Nächster eigener Grafikschritt:** Blattadern, Pflanzenstiele und nahe Gartenkanten im tatsächlichen Maßstab ausarbeiten; Umgebungswand in gestaffelte Gartenformen auflösen. Gezielte Holzmaserung und Fugen im tatsächlichen Maßstab, Blatt-/Stielvariation und wenige nahe Hausdetails ausarbeiten, ohne den Maßstab zu verlieren.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 1495.537 m | 687 | 576855 | `legacy/riesengarten_2400_catalog_mechanic.png` |
| Landmarke | 1324.240 m | 797 | 612295 | `legacy/riesengarten_2400_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### windwerk_3000

**Eigene Identität:** Erhöhte Werkstraße mit sicheren und schnellen Linien zwischen Windanlagen. Überhöhte Fachwerkbrücke mit tragenden Querrahmen und Windbahn-Farben.

**Im aktuellen Bild gelungen:** Metallplattenfahrbahn und gelbe Konstruktionskanten sind klar lesbar, die Gabel ist beschriftet. Der gebaute Brückenraum ist zusammenhängend und die kommende Neigung erkennbar; dies ist eine klare eigene Stärke der Strecke.

**Sichtbare Mängel:** Drei große Item-Prismen verdecken einen Teil der Entscheidung; Umgebung bleibt eine flache mintgrüne Fläche mit einfachen Baumformen. Sehr gleichmäßige glatte Träger, starke einfache Farbfelder und Booststreifen verringern Materialwirkung; Umgebung außerhalb der Brücke bleibt blass.

**Nächster eigener Grafikschritt:** Nahe Windwerkskonstruktion und Gelände staffeln; Itemdarstellung an den Root weitergeben, Warn-/Routenmarkierungen beibehalten. Vorhandenes Tragwerk materialseitig differenzieren und Anschlussfundamente prüfen, statt weitere Konstruktionen über dieselbe Fahrbahn zu legen.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 571.121 m | 603 | 461554 | `legacy/windwerk_3000_catalog_mechanic.png` |
| Landmarke | 1299.551 m | 670 | 399782 | `legacy/windwerk_3000_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### vulkanexpress_3100

**Eigene Identität:** Warme Industriefahrt mit Dampfsäulen, Vulkan, Seitenkanal und LAVALOOP-Verzweigung. Expressfahrt vorbei an großen Mineralgruppen, einem Stützpunkt und Vulkanlandschaft.

**Im aktuellen Bild gelungen:** Vorausliegende Dampfwolke und Streckenlinien sind sichtbar. Mineralgruppen und freie linke Fahrspur sind klar unterscheidbar; warme Industriestimmung bleibt erhalten.

**Sichtbare Mängel:** Weite große Flächen bleiben weitgehend leer; Vulkan und Umgebung sind schematisch, Straße wirkt uniform braun. Kristalle haben sehr gleichmäßige leuchtende Farben, Plateau und Stützpunkt sind schlichte Körper; weiter Landschaftsraum bleibt leer.

**Nächster eigener Grafikschritt:** Wenige fahrnahe Bergwerks-/Rohrkonstruktionen und basalte Geländeabstufungen entwickeln; Dampf-/Warnzustände nicht verändern. Geologische Bettung und Stützpunktkonstruktion ausarbeiten, Mineralfarben als Material differenzieren; echte Hindernisflächen und Ankündigungen unverändert lassen.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 2203.361 m | 665 | 453148 | `legacy/vulkanexpress_3100_catalog_mechanic.png` |
| Landmarke | 1241.755 m | 576 | 462370 | `legacy/vulkanexpress_3100_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### wolkensturm_3300

**Eigene Identität:** Helle Skyway-Straße mit Lobby-Abzweigung und hohen Fassaden im Wolkenraum. Hohe Skyway-Kurve zwischen hellen Fassaden, Wolken und Windzeichen.

**Im aktuellen Bild gelungen:** Weite Sicht und verständlicher Wegweiser zur sicheren Außenroute bzw. Lobby. Kurvenrand und Wegweiser sind trotz Höhe erkennbar.

**Sichtbare Mängel:** Helle Fahrbahn, Wolkenboden und Leuchtkanten liegen tonal zu nah beieinander; Fassaden bestehen aus flachen repetitiven Mustern. Wolkennebel überstrahlt rechte Fassade, Straße bleibt sehr hell; nahe Itemreihe und Booststreifen addieren weitere starke Flächen.

**Nächster eigener Grafikschritt:** Skyway-Fahrbahnmaterial gegenüber Wolkenrand absetzen und nahe Lobby räumlich ausarbeiten; Warnhinweise und getroffene Raketenwarnung unverändert. Material-/Nebelübergang der bestehenden Wolkenwelt örtlich abstimmen und genügend Kontrast der Randlinie erhalten; Item-/Boostprobleme bleiben gemeinsamer Owner.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 2273.804 m | 981 | 714593 | `legacy/wolkensturm_3300_catalog_mechanic.png` |
| Landmarke | 1245.433 m | 671 | 655706 | `legacy/wolkensturm_3300_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

### kristallflut_2800

**Eigene Identität:** Fontänenplatz mit angekündigter Wasserwand und freier Seitenwahl. Ruineninsel mit steinernem Säulengang links und breiter sicherer Fahrbahn rechts.

**Im aktuellen Bild gelungen:** Hinweis und lange Anfahrt erlauben die Entscheidung vor dem Fontänenplatz; Straße ist deutlich sichtbar. Säulen und Spurunterschied sind tatsächlich sichtbar und passen zum angekündigten Routenentscheid.

**Sichtbare Mängel:** Weite blasse Grünflächen und wenige einfache Baukörper lassen die Gezeiten-/Kristallkulisse leer wirken; sehr langer Texthinweis. Große weiße Säulen und blassgrüne Hügel bleiben form- und materialarm; Wasser erscheint als grobes helles Raster.

**Nächster eigener Grafikschritt:** Vorhandene Wasser-/Hafenarchitektur am Platz sichtbar verbinden, Kulisse in mehrere Tiefenebenen gliedern und den Hinweis mit dem HUD-Verantwortlichen kürzen. Steinlagen, Sockel und Uferverbindung an der bestehenden Ruineninsel ausarbeiten; dekoratives Wasser getrennt von echten Wassergefahren abstimmen.

| Originalrolle | Tatsächliche Streckenposition | Draw Calls | Primitive | Bild im Artefakt |
|---|---:|---:|---:|---|
| Mechanik | 1891.383 m | 633 | 433606 | `legacy/kristallflut_2800_catalog_mechanic.png` |
| Landmarke | 1248.469 m | 613 | 463222 | `legacy/kristallflut_2800_catalog_landmark.png` |

**Status:** zwei echte Passagen gesichtet; vollständige grafische Abnahme offen; menschlicher Spielspaßtest offen; Android-/Fold7-Messung offen.

## Abgegrenzte Folgekandidaten

Die in einem separaten Mine-Folgestand enthaltene Rückkehrlandschaft, der geschlossene Höhlenboden, die danach korrigierte World-/Dictionary-Schnittstelle und die noch ungetesteten fahrnahen Apex-Siedlungen gehören nicht zum hier beurteilten 4ce-Bildstand. Ebenso zeigen diese Originalbilder nicht den danach erstellten Kristall-/Tempelmaterialkandidaten. Solche Änderungen erben weder einen Fahr- noch einen Grafikpass dieses Dokuments. Für jede Folgestufe sind die tatsächlich gebauten Quellen und neuen normalen Rennbilder maßgeblich.
