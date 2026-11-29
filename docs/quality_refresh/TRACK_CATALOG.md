# Gesamtkatalog – individuelle Überarbeitung und Abnahmestatus

Stand: 29.11.2026. Der vorgefundene Katalog enthält **18** Strecken. Mit `apex_lagune` und `tiefenrausch` umfasst er **20**. Maßgeblich sind [kart_tracks.gd](../../scripts/games/kart_tracks.gd), [kart_catalog.gd](../../scripts/games/kart_catalog.gd), die Erweiterungs-/Signaturkataloge und die jeweils integrierten Kursdefinitionen. Strecken-IDs bleiben erhalten; ähnlich klingende Welten werden nicht zusammengelegt. `bergwelt` heißt tatsächlich Himmelsinseln, `jungle_emerald_3600` Dschungelherz.

## Was in diesem Pass tatsächlich geändert wurde

[kart_catalog_quality.gd](../../scripts/games/kart_catalog_quality.gd) ergänzt für jede der 18 vorhandenen IDs eine eigene architektonische/landschaftliche Zeichensprache an drei über die Runde verteilten Stellen. Die Standorte werden gegen vorhandene Straßen geprüft und nötigenfalls versetzt oder ausgelassen. Der Bericht liegt am World-Knoten als `catalog_quality_pass`: Revision, Thema, tatsächlich gesetzte Standorte, ausgelassene Standorte und Instanzzahl. Bei einem reinen Geometriebau werden keine Kulissen erzeugt.

Der Pass verwendet dieselben instanzierten World-Meshes wie die bestehenden Welten. Eine zusätzliche Materialzuordnung trennt matte Felsen/Pflanzen, lackierte/verglaste Architektur, Metallringe und klare Kristallfacetten, ohne Gefahrensignale durch neue Blendlichter zu ersetzen. Es gibt keine neue pauschale Hindernisserie. Die Physik und vorhandenen besonderen Streckenmechaniken werden durch dieses Modul nicht geändert.

**Alle 18 bestehenden Strecken wurden im integrierten Snapshot `eeecdc98c296a49179db259e8b8ec3f3ed176db4` erneut durch den deterministischen Testfahrer über zwei vollständige Runden gefahren.** Je Strecke wurden 16 geordnete Checkpoints, Zieleinlauf, null Rücksetzungen, null Wandkontakte und keine Gegnerrettung protokolliert. Dieser Stand enthält die überarbeiteten Warnpläne und die Winter-Eisregel. Originale und Grenzen stehen unten; der ursprüngliche `40f370c`-Beleg bleibt ausdrücklich historisch. Spielerfeedback, absichtliche Fehlerfälle aller Hindernisse, die gezielte Befahrung beider Eisspuren und Android-Leistung sind damit weiterhin nicht abgenommen.

Statuskürzel: **Q** = individueller Quellcode-/Artpass vorhanden und Parser geprüft. **Feeec** = zwei vollständige automatische Runden im exakten Snapshot `eeecdc98c296a49179db259e8b8ec3f3ed176db4`, keine menschliche Spielprobe. **G offen** = die 36 echten Start-/Zielbilder des vorherigen Stands 69911 wurden einzeln angesehen; wesentliche Qualitätsmängel und fehlende Abschnittsansichten verhindern die Grafikfreigabe. Auch eeec besitzt eigene Originalbilder, ohne dass deren Existenz eine Grafikabnahme ersetzt. **A offen** = Android-/Fold7-Messung fehlt. Ein neuerer Quellstand erbt den Fahrstatus nicht automatisch.

## Alle vorhandenen Strecken

| ID / Name | Thema und vorhandene Stärke | Schwerpunkt des neuen eigenen Artpasses | Zu prüfende Schwäche / unklarer Abschnitt | Kurven-, Höhen- und Routenziel; tatsächlicher Stand | Status |
|---|---|---|---|---|---|
| `sonnenhafen` / Sonnenhafen | Küste, Hafen, Wasserfall; vorhandene umfangreiche Sonderwelt und Brückensysteme | Regatta-Terrassen mit Pavillons und Sitzgruppen; warme Steinflächen gegen Cyanwasser | Lange Küsten-/Brückenfolgen auf Ereignisdichte, Warnsicht und Kameraverdeckung prüfen | Bestehende Stunt-/Brückenroute bleibt Grundlage; keine neue Geometrie in diesem Artpass | Q; Feeec; G/A offen |
| `zauberwald` / Zauberwald | Dunkler leuchtender Wald mit Baumkronen und Pilzen | Wurzellichtungen mit verzweigten Bögen, klaren Laubmassen und bodennahen Lichtgruppen | Ähnliche Baumreihen können Kurvenausgänge verdecken; helle Pilze dürfen Warnfarben nicht ersetzen | Wurzel-/Baumdurchfahrten und thematische Gripwechsel nur nach Fahrprobe übernehmen; jetzt keine Physikänderung | Q; Feeec; G/A offen |
| `bergwelt` / Himmelsinseln | Schwebende Inseln, Wasserfälle und Sternenlandschaft; klare Höhenidentität | Kleine Sternenobservatorien auf echten separaten Felsplattformen | Horizont und Straßenkante bei Sprüngen/hohen Kuppen auf Trennung prüfen | Höhenlesbarkeit und Landevorschau sind Hauptkriterien; bestehende Route bleibt erhalten | Q; Feeec; G/A offen |
| `holo_city` / Holo City | Nachtstadt mit Glastürmen und Lichtbändern | Skyline-Atrien mit Glasfassaden und verbindenden Gebäudeteilen | Neonlinien können mit Fahrbahn-/Gefahrensignalen konkurrieren | Sichtachsen durch Stadtpassagen und angekündigte Elemente prüfen; keine verdeckten neuen Hindernisse | Q; Feeec; G/A offen |
| `crystal_canyon` / Kristall-Canyon | Kühle Fels- und Kristallwelt | Räumliche Amethyst-Geoden mit verschieden hohen Facetten, getrennten Stein-/Kristallmaterialien | Ähnliche Kristallgruppen und starkes Glühen könnten Gelände und Straße verschmelzen lassen | Kurvenradiuswechsel und Engstellen anhand echter Fahrprobe abstimmen; Artpass ändert keine Route | Q; Feeec; G/A offen |
| `jungle_temple` / Dschungel-Tempel | Tempelarchitektur und dichter Dschungel | Gestufte Tempelterrassen mit Pfeilern, Friesen und markanten Proportionen | Architektur-/Vegetationsdichte an Einfahrten auf frühe Kurvenlesbarkeit prüfen | Öffnende Durchgänge und räumliche Entscheidungen bleiben thematisches Ziel; nicht allein durch Deko erfüllt | Q; Feeec; G/A offen |
| `candy_cloud` / Candy Cloud Circuit | Helle Süßigkeiten-/Wolkenformen, vorhandener eigener Materiallook | Zucker-Karussells mit abgestuften Rundungen und kontrastierenden Stützen | Pastelltöne, Randmarkierung und Kart benötigen klare Helligkeitstrennung | Rhythmus aus weiten Driftkurven und kurzen Erholungen prüfen; vorhandene Strecke bleibt | Q; Feeec; G/A offen |
| `volcano_night` / Volcano Night Run | Dunkle Vulkanwelt mit warmer Glut | Gruppen unterschiedlich hoher Basaltschlote mit begrenzter leuchtender Öffnung | Dunkler Asphalt vor dunklem Basalt und rote Gefahren vor Glut auf Lesbarkeit prüfen | Zeitlich angekündigte Vulkanereignisse und sichere Spuren einzeln prüfen; keine generische Rampenkopie | Q; Feeec; G/A offen |
| `winter_sprint` / Winter-Sprint | Schnee-/Eiswelt | Alpenhütten mit Schneekappen, klarer Holz-/Schneegrenze und seitlichen Eisformen | Eisgrenzen und Schneeverwehungen müssen vor der Lenkentscheidung lesbar sein | Neu: reales Eisband 940–980 m links, 120 m sichtbare Vorwarnung, gemeinsame Spieler-/KI-Gripregel; Regeltest und vollständiger eeec-Rennlauf bestanden, gezielte Spur-/Fehlerbilder offen | Q + Eisregel; Feeec; G/A offen |
| `galaxy_ringway` / Galaxy Ringway | Weltraum-/Orbitwelt | Orbit-Relais mit Metallring und heller Kernform | Helle Hintergrundelemente dürfen Kurven und mögliche Landungen nicht überdecken | Höhen- und Kurvenstaffelung mit normaler Rennkamera prüfen; bestehende Mechanik unverändert | Q; Feeec; G/A offen |
| `desert_drift` / Desert Dune Drift | Warme Wüstenlandschaft und Driftidentität | Oasen-Windgärten mit Wasserbecken, Obelisken und Schattendach | Wiederholende Sandflächen können Tempo- und Kurvengefühl verflachen | Brems-/Driftmarken und Unterschied von Straße/Sand bestätigen; keine zusätzliche Pflichtgefahr | Q; Feeec; G/A offen |
| `learning_lab` / Funkel-Labor | Freundliche Labor-/Maschinenwelt | Roboter-Werkinseln mit gestaffelten Köpfen, klaren Plattformen und sparsamem Signalfarbanteil | Ähnliche Laborrequisiten könnten keine Orientierung über die Runde liefern | Maschinenbezogene Spurentscheidungen aus bestehendem Kurs prüfen; Lernspiel bleibt außerhalb des Rennens | Q; Feeec; G/A offen |
| `jungle_emerald_3600` / Dschungelherz | Eigenständige 3,6-km-Expeditionswelt mit Flusshafen, Wurzelgrotte und Kronenbrücke | Kronen-Forschercamps mit erhöhten Plattformen und Laubmassen | Viele Teilwelten müssen zusammenhängend lesbar bleiben; Übergänge nicht als Leerwege | Vorhandene Abschnittsfolge gezielt fahren; Höhen/Brücken und neuere Herausforderungen regressionsprüfen | Q; Feeec; G/A offen |
| `riesengarten_2400` / Riesengarten | Eigene 2,4-km-Welt mit Gießkannen-Schanze, Schlauch und Gewächshaus | Gartenstillleben mit übergroßen Pflanzgefäßen, Blumen und Werkzeugen | Größenmaßstab darf nicht die Landung oder nächste Kurve verdecken | Maßstab für Präzisionslinien nutzen; bestehende Gartengeometrie erhalten und gesondert prüfen | Q; Feeec; G/A offen |
| `windwerk_3000` / Lumos Windwerk | Eigene 3,0-km-Windbahn mit Turbinental, Weichen und Signaltoren | Windbahn-Stellwerke mit deutlichen Gebäudesilhouetten und Signalmasten | Signaltore und Dekosignale dürfen nicht dieselbe verbindliche Bedeutung vortäuschen | Bestehende Weichen-/Windentscheidungen über gleiche Zustände prüfen; neue Kulissen sind keine aktiven Tore | Q; Feeec; G/A offen |
| `vulkanexpress_3100` / Vulkanexpress | Eigenständige Signaturstrecke mit Vulkan-/Expresswelt | Express-Stützpunkte mit Holzschwellen, Gleisstücken und Betriebsbauten | Bahn-/Vulkaneffekte müssen vor der Fahrentscheidung angekündigt bleiben | Vorhandene Streckenabschnitte und Sonderereignisse getrennt testen; Materialpass erhält Hauptidentität | Q; Feeec; G/A offen |
| `wolkensturm_3300` / Wolkensturm | Eigenständige Signaturstrecke mit Sturm-/Wolkenwelt | Wetterbeobachtungstürme und klar erkennbare Messgeräte | Windinformation, Fahrbahn und Himmelswolken müssen unterscheidbar sein | Bestehende Wind-/Höhenmechanik auf Lande- und Kameralesbarkeit prüfen; keine unbemerkte Physikänderung | Q; Feeec; G/A offen |
| `kristallflut_2800` / Kristallflut | Eigenständige Signaturstrecke mit Wasser/Kristall-Thema | Gezeiten-Pavillons mit Stützen, Dach und hervorgehobener Kristallform | Reflexe, Wasserflächen und glatte Straßenränder auf Fahrbarkeit/Gripinformation prüfen | Vorhandene Gezeiten-/Spurabschnitte als eigenes Erlebnis prüfen; neue Landmarken bleiben neben der Fahrbahn | Q; Feeec; G/A offen |

Die Namen und vorhandenen Themen stammen aus den integrierten Kurs-/Katalogquellen. Aussagen unter „zu prüfen“ sind Prüfrisiken, keine als beobachtet ausgegebenen Spielerurteile.

## Aktuelle vollständige Fahrten und tatsächliche Sichtprüfung

Quelle: [unverändertes Gesamt-JSON des Stands eeec](evidence/legacy_runtime_eeecdc98.json), [Run 46299415541](https://github.com/Ullmann27/lumo-godot/actions/runs/46299415541), Legacy-Artefakt `15326167884`. SHA256 des vollständigen Originalarchivs: `a5d53d7e8b21d271a65400c7704b64ad0d3baa7e075cd25480dee8c4ad399ec4`. Jede Zeile umfasst zwei Runden mit 16 geordneten Checkpoints, Zieleinlauf, 0 Rücksetzungen und 0 Wandkontakten. Der gesamte Workflow bleibt wegen der separat fehlgeschlagenen Flottengeometrie rot; die Einzelrennen sind bestanden.

| Strecken-ID | Rundenkoordinate m | Simulierte Zeit für 2 Runden s | Tatsächliche Bewegung m | Fahrstatus |
|---|---:|---:|---:|---|
| `sonnenhafen` | 1851.683 | 77.050 | 3714.859 | Feeec bestanden |
| `zauberwald` | 1994.200 | 81.733 | 3994.566 | Feeec bestanden |
| `bergwelt` | 2009.178 | 84.233 | 4025.965 | Feeec bestanden |
| `holo_city` | 1984.189 | 80.767 | 3974.162 | Feeec bestanden |
| `crystal_canyon` | 1959.052 | 79.467 | 3925.236 | Feeec bestanden |
| `jungle_temple` | 2004.104 | 83.417 | 4013.404 | Feeec bestanden |
| `candy_cloud` | 1979.361 | 79.550 | 3962.746 | Feeec bestanden |
| `volcano_night` | 2009.073 | 81.200 | 4023.169 | Feeec bestanden |
| `winter_sprint` | 1989.180 | 82.967 | 3983.336 | Feeec bestanden |
| `galaxy_ringway` | 2024.002 | 81.117 | 4052.908 | Feeec bestanden |
| `desert_drift` | 2039.322 | 82.950 | 4084.718 | Feeec bestanden |
| `learning_lab` | 1979.262 | 80.450 | 3962.967 | Feeec bestanden |
| `jungle_emerald_3600` | 3600.051 | 149.967 | 7209.862 | Feeec bestanden |
| `riesengarten_2400` | 2411.223 | 105.617 | 4835.885 | Feeec bestanden |
| `windwerk_3000` | 3000.007 | 124.950 | 6014.157 | Feeec bestanden |
| `vulkanexpress_3100` | 3151.446 | 130.000 | 6313.445 | Feeec bestanden |
| `wolkensturm_3300` | 3323.418 | 138.783 | 6664.788 | Feeec bestanden |
| `kristallflut_2800` | 2823.138 | 116.950 | 5654.887 | Feeec bestanden |

Die 36 unveränderten Start-/Zielbilder des **vorherigen 69911-Stands** samt Frame-Metadaten wurden tatsächlich angesehen. Der [individuelle Sichtbericht](LEGACY_VISUAL_REVIEW_69911.md) beschreibt je Strecke sichtbare Stärken, konkrete Mängel und den nächsten eigenen Grafikschritt. Der [Originalbildindex](evidence/legacy_visual_index_69911.json) erhält diese PNG-/Frame-Hashes und ihre genaue Herkunft. Der eeec-Lauf hat eigene 36 Start-/Zielbilder erzeugt. Eine alte Sichtung wird nicht als Sichtung neuer Bilder ausgegeben. Start und Ziel zeigen überwiegend denselben Rundenteil; die Anfahrt der Winter-Eisentscheidung ist darin noch nicht enthalten.

Bedingungen der eeec-Rennen: Godot `4.6.3.stable.official.7d41c59c4`, Linux/X11, tatsächlich `gl_compatibility` / `opengl3`, llvmpipe LLVM 20.1.2, Profil `high`, 1280 × 720, Produktions-Rennkamera, Comet/Lumo und Fahrprofil flott. Protokollierte Skriptschrittzeiten sind keine Renderbildzeiten. Fold7-Leistung, native 4K-Qualität und thermische Langzeitstabilität wurden nicht gemessen.

Für den nächsten gemeinsamen Stand sind je zwei zusätzliche Erstpassage-Aufnahmen pro Bestandsstrecke vorbereitet: eine tatsächliche Themenaufgabe und ein tatsächlich aufgebauter Landschafts-/Architekturort. Der Plan liest aufgelöste Weltmetadaten; fehlende Orte werden nicht durch beliebige Startbilder ersetzt. Eine Vorwärtsüberquerung löst während der vorhandenen Runde ein Bild aus, ohne Fahrzeug, Kamera, Rennuhr oder Hindernisphase zu versetzen. Die vollständige Weltprobe und die neuen 36 Abschnittsbilder sind vor ihrer Ausführung ausdrücklich offen. Der aktuelle Einzelstatus steht in [CURRENT_ACCEPTANCE.md](CURRENT_ACCEPTANCE.md).

## Zwei neue Referenzstrecken

| ID / Name | Eigenständiges Erlebnis | Integrierter und gefahrener Stand eeec | Noch erforderliche Abnahme |
|---|---|---|---|
| `apex_lagune` / Apex-Lagune | Motorsportküste, frühe Haarnadel, Doppelkehren, Brücke, Wasserfenster, gemeinsame Ring-/Haipassage, Hafen/Galerie/Stadion | Revision r2: geschlossene 3.559,43-m-Route. Zwei automatische Runden in 151,850 s, 16 Checkpoints, 0 Rücksetzungen/Wandkontakte; alle fünf Gegner je zwei gültige Sprunglandungen. Ununterbrochenes Original-Rennvideo mit 2.277 Frames / 151,8 s vorhanden. | Der als Küsten-S benannte r2-Abschnitt enthielt noch keine hinreichende wechselnde S-Linie. Die tatsächlich neue r3-Linie ist auf einem getrennten Reviewzweig geometrisch und mit echtem Drift geprüft; sie erbt dieses r2-Vollrennen nicht. Visuelle Referenzabnahme, vollständige r3-Fahrt und Zielgerät bleiben offen. |
| `tiefenrausch` / Tiefenrausch | Bergwerkseinfahrt, 720°-Spiralabfahrt, Tunnelpräzisionssprung, fahrzeugbezogen ×5, physischer Loop und kontrollierte Rückkehr | Revision r2: 6.181,01-m-Hauptkoordinate mit zwingender physischer Looproute und 700-m-Auslauf. Normales 60-Hz-Zweirundenrennen: 205,300 s, 16 Checkpoints, zwei Loops, 0 Rücksetzungen/Wandkontakte, fünf Gegner mit je zwei gültigen Landungen und zwei Loops. Gemessener Faktor 4,997729977. Video: 3.079 Frames / 205,2667 s. | Getrennter wiederholter 100-ms-Test ebenfalls bestanden: 206,983 s und 4,997295691×, 16 Checkpoints, zwei Loops, 0 Rücksetzungen/Wandkontakte. Diese beiden Messsituationen werden nicht vermischt. Grafikabnahme, weitere Fahrzeuge und Zielgerät bleiben offen. |

Originale: [Apex-Rennen](evidence/apex_runtime_eeecdc98.json), [Mine-Rennen](evidence/tiefenrausch_runtime_eeecdc98.json), [Mine-Hitchlauf](evidence/tiefenrausch_hitches_eeecdc98.json), [Video-/Bildprovenienz](evidence/fullrace_media_eeecdc98.json). Die Videos sind deterministische Wiedergaben mit 15 Bildern pro simulierter Sekunde, keine Geräte-FPS-Messung.

Geometrie-, Abschnitts- und Referenzanalyse: [REFERENCE_PLAN.md](REFERENCE_PLAN.md). Maschinell prüfbare historische Quell-/Geometriedaten: [course_contract.json](evidence/course_contract.json). Neuere ausführbare Verträge und der [aktuelle Quellenbericht](evidence/source_acceptance_eeecdc98.json) bleiben von Bild-/Leistungsabnahme getrennt.

## Integrationsvertrag des Altstreckenmoduls

`CATALOG_QUALITY.decorate(world)` wird einmal vor dem Flush der Instanzgruppen aufgerufen. Es ruft selbst keinen Flush auf. Bei Neubau desselben World-Knotens muss dessen Metadatum `catalog_quality_pass` zurückgesetzt werden, damit die neue Strecke wieder ihre eigenen Landmarken erhält.

Optional liefert `material_for(world, kind, glow, base)` ein pro Welt/Materialtyp gecachtes Material; der Aufruf erfolgt nach der generischen Materialwahl und vor spezielleren vorhandenen Shadern. Spezialshader behalten damit Vorrang. Der Pass fügt keine pro-Frame-Suchen und keine dynamischen Lichter hinzu.

Abnahme pro Strecke verlangt weiterhin: vollständige gefahrene Runde, mindestens ein Erfolgs-/Fehlerfall je tatsächlich verwendetem neuen Hindernistyp, lesbare Rennkamera, überprüfte Rücksetzung, konkrete Spielerbeurteilung und dokumentiertes Leistungsprofil. Eine gleiche Anzahl an Landmarken ist kein Nachweis gleicher Spielerfahrung.


## Historischer Vollrundenbeleg 40f370c

Quelle: [legacy_fullrace_40f370c.json](evidence/legacy_fullrace_40f370c.json), Lauf `46281277601`, Artefakt `15318812530`, SHA256 des heruntergeladenen Artefakts `d67fc3ca7cd4228f623d52807aba08a37436ea35654854f87563f7636bf64ba0`. Gemessen wurden echte Weltbewegung und Spiel-Checkpoints; ein deterministischer Testfahrer gab die Eingaben vor. Jede Zeile umfasst **zwei Runden, 16 Checkpoints, Zieleinlauf, 0 Rücksetzungen und 0 Wandkontakte**.

| Strecken-ID | Rundenkoordinate m | Simulierte Zeit für 2 Runden s | Tatsächliche Bewegung m | Fahrstatus |
|---|---:|---:|---:|---|
| `sonnenhafen` | 1851.683 | 75.833 | 3714.924 | F40 bestanden |
| `zauberwald` | 1994.200 | 81.450 | 3993.969 | F40 bestanden |
| `bergwelt` | 2009.178 | 81.867 | 4026.710 | F40 bestanden |
| `holo_city` | 1984.189 | 80.867 | 3974.162 | F40 bestanden |
| `crystal_canyon` | 1959.052 | 78.600 | 3924.496 | F40 bestanden |
| `jungle_temple` | 2004.104 | 81.883 | 4013.063 | F40 bestanden |
| `candy_cloud` | 1979.361 | 80.567 | 3962.093 | F40 bestanden |
| `volcano_night` | 2009.073 | 82.400 | 4024.412 | F40 bestanden |
| `winter_sprint` | 1989.180 | 83.517 | 3984.148 | F40 bestanden |
| `galaxy_ringway` | 2024.002 | 81.417 | 4052.899 | F40 bestanden |
| `desert_drift` | 2039.322 | 82.533 | 4083.910 | F40 bestanden |
| `learning_lab` | 1979.262 | 79.433 | 3962.838 | F40 bestanden |
| `jungle_emerald_3600` | 3600.051 | 146.400 | 7211.278 | F40 bestanden |
| `riesengarten_2400` | 2411.223 | 105.533 | 4832.409 | F40 bestanden |
| `windwerk_3000` | 3000.007 | 125.850 | 6014.778 | F40 bestanden |
| `vulkanexpress_3100` | 3151.446 | 129.617 | 6313.953 | F40 bestanden |
| `wolkensturm_3300` | 3323.418 | 136.700 | 6661.487 | F40 bestanden |
| `kristallflut_2800` | 2823.138 | 117.100 | 5653.913 | F40 bestanden |

Testbedingungen: Godot `4.6.3.stable.official.7d41c59c4`, Linux, llvmpipe (LLVM 20.1.2, 256 bits), Profil `high`, tatsächlich 1280×720, normale Verfolgerkamera. `rendering_driver=opengl3` ist protokolliert. Das zusätzliche Feld `rendering_method=forward_plus` stammt in diesem Snapshot aus der Projektkonfiguration und widerspricht dem tatsächlichen Treiber; daraus wird **kein gemessener Forward+-Betrieb** abgeleitet. Der Nachfolger korrigiert diese Metadaten. Die protokollierten `script_step_ms` messen manuell fortgeschrittene Skriptphysik und Animation, keine GPU-Bildzeit. 60 FPS auf Fold7, Speicher unter Android und thermisch lange Spielsitzungen sind nicht gemessen.

## Historischer Bildbefund aus den 40f-Startaufnahmen

Alle 18 Dateien `<id>_start.png` aus demselben Artefakt wurden einzeln angesehen. Dieser eng begrenzte Befund betrifft die sichtbare Startansicht; er ist keine Beurteilung aller Kurven, Landmarken oder Hindernisse. Bei mehreren Aufnahmen zeigt das HUD noch die vorige Runde, obwohl die neue Welt geladen ist. Neue Vergleichsaufnahmen müssen den HUD-Aktualisierungsschritt abwarten. Der große blaue Comet und Lumos sichtbare Sitz-/Schweifform benötigen den separat geprüften Driver-Pass.

| Strecke | Sichtbare Stärke | Tatsächlich sichtbarer Mangel / nächste konkrete Prüfung |
|---|---|---|
| Sonnenhafen | Detaillierte Hafenfassaden, klare Randsteine und gestaffelte Gebäude | Sehr helle Stein-/Bogenbereiche; prüfen, ob Belichtung auf der ganzen Küstenrunde Materialabstufungen erhält. |
| Zauberwald | Erkennbare dichte Laubkronen, Erdboden und Waldtunnelgefühl | Helle Cyanränder und grüne Hintergrundflächen konkurrieren; Baumkronen am Kurvenausgang in Fahrt überprüfen. |
| Himmelsinseln | Klare blauviolette Höhenwelt, Straße deutlich geführt | Sehr grobe violette Platten und fast gleichfarbiger Horizont; Höhenstaffelung ist im Startmotiv kaum sichtbar. Neuer Fugenpass braucht Bildvergleich. |
| Holo City | Dunkle Fahrbahn und rosa/cyanfarbene Hochhausreihen erzeugen eigene Nachtidentität | Stark gesättigte Kulissen und gleichförmige Türme; Lichttore brauchen strengere Priorität gegenüber Dekoneon. |
| Kristall-Canyon | Cyanfarbene Kristallspitzen gegen violette Felsen erkennbar | Großes dunkles Fugenraster dominiert die Straße; Felsen sind noch einfache getrennte Massen. Fugenpass und zusammenhängende Canyonstaffelung prüfen. |
| Dschungel-Tempel | Stufenbauwerke und Palmgruppen sind als Thema lesbar | Helle grobe Steinplatten, einfache freie Tempelblöcke, dünne Vegetation; Architektur/Boden sollen räumlich zusammenwachsen. |
| Candy Cloud | Regenbogenbelag und Keks-/Zuckerrequisiten klar eigenständig | Helle Fahrbahn geht im weißlichen Fernhimmel auf; Kontrast der nächsten Aufgabe und Kurvenränder prüfen. Eigener Candy-Shader bleibt separat. |
| Volcano Night | Dunkler Basalt und warme Glutlinien sind sofort erkennbar | Sehr helle, über die ganze Fahrbahn verteilte dekorative Glutrisse konkurrieren mit echten Gefahren. Emission reduziert, neuer Renderbeleg offen. |
| Winter-Sprint | Schnee, Tannen und Eisbergformen eindeutig | Schnee sehr hell, vorher zufällige blaue Flächen ohne eindeutige Gripgrenze. Jetzt getrenntes tatsächliches Eisband; Vorwarnung/Fläche bei 940 m eigens aufnehmen. |
| Galaxy Ringway | Planeten, Sterne und Weltraumhimmel erkennbar | Neonviolette Straße und regelmäßige helle Querbänder dominieren; reduzierte dekorative Emission muss echte Führung klar lassen. |
| Desert Dune Drift | Warme Sandfarbe und große Dünen bilden klare Identität | Straße und Umgebung besitzen fast gleiche Helligkeit; abrupte einfache Dünenkegel und fremdartige hohe Bauten im Fernbild prüfen. |
| Funkel-Labor | Hellblaue Technikgebäude und saubere Spurführung | Große Laborkacheln erinnern an eine grobe Rasterfläche; kleinerer, schwächerer Fugenpass und stärkere Maschinen-Silhouetten nötig. |
| Dschungelherz | Größerer Maßstab, Holzgeländer und Vegetationsdichte unterscheiden die Strecke | Blassgrüner flacher Fernraum, lange sichtbare Gerade; Ereignisdichte nicht allein durch zusätzliche Kuppen lösen. |
| Riesengarten | Riesige Grashalme, Blüten und erdige Platten vermitteln den Maßstab | Blasse gleichmäßige Umgebung, dominant lange Gerade; der Maßstabswechsel braucht klarere räumliche Staffelung und die Gartensprünge separate Aufnahmen. |
| Lumos Windwerk | Kupferfarbene Fahrbahn und technische Startarchitektur | Weitgehend leere Flächen und Horizont hinter der Kuppe; das kommende Weichensystem muss während der Fahrt früh lesbar sein. |
| Vulkanexpress | Warme Vulkanlandschaft, Station und Bahnlinie rechts geben Orientierung | Startstraße/Palmen sehr einfache Formen; Vulkanausbruch und Zugdurchfahrt sind hier nicht nachgewiesen und brauchen eigene Zustandsbilder. |
| Wolkensturm | Hellblaue Wolkenstadt und dunkle Straße klar getrennt | Dichte weiße Ferntrübung schluckt den Straßenverlauf; Windinformationen und Landepunkte in den jeweiligen Abschnitten prüfen. |
| Kristallflut | Holzsteg, Hafenpfosten und Boot erzeugen Wasserweltcharakter | Blassgrüne steile Flächen und einfache Felsformen, Hafen wirkt noch leer; Wasser-/Kristallstaffelung und Gezeitenzustand getrennt prüfen. |

Dieser Bildbefund liegt deutlich unter der gewünschten Referenzabnahme. Die danach geänderten gemeinsamen Asphalt-/Stein-/Labormaterialien sind eine konkrete Korrektur, aber erst neue Enginebilder können deren Ergebnis bestätigen. Die eigene Farbwelt jeder Strecke bleibt erhalten.

## Nachweisbare mechanische Verbesserungen und offene Prioritäten

### Winter: eine echte angekündigte Spurentscheidung

[kart_road_surfaces.gd](../../scripts/games/kart_road_surfaces.gd) definiert ein 40 m langes Eisband bei **940–980 m**, seitlich −4,75 bis −0,55 m. Rechts bleibt eine durchgehende Schneespur von 5,95 m. Die erste Warnung steht 120 m vorher, eine Wiederholung 32 m vorher; Cyanpfeile führen zur sicheren rechten Spur. Die zufälligen blau glänzenden Shaderflächen sind auf dieser Strecke abgeschaltet. Sichtbares Eis und geringer Grip entstehen aus demselben tatsächlich angenommenen TrackPiece.

Der zunächst untersuchte Standort bei 360 m wurde wegen des vorhandenen Gletschertunnels verworfen. Die Geometriemessung für 820–1000 m ergab maximal rund 7,07 % Längsneigung und 5,48° Richtungsänderung pro 10 m. Der erste Survey erfasste jedoch den zusätzlichen generischen `world.jump` noch nicht: dessen Lippe bei 842,456 m und Ende bei 850,456 m hätten die Eisvorwarnung in einen Flugabschnitt gelegt. Der vollständige Warnbereichstest deckte dies auf. `ROAD_SURFACES.prepare()` ersetzt deshalb ausschließlich bei Winter-Sprint diesen Standard-Expansionssprung durch die explizite Eisentscheidung. Die drei eigenen Schneekuppen, Gletscherspalte und Gletscherbrücke bleiben erhalten. Der generische Engpass 905–933 m wird ebenfalls aus der reservierten Eis-Anfahrt verdrängt. Der alte [Survey](evidence/catalog_mechanics_selected.json) bleibt als entsprechend begrenzte Ausgangsinformation erhalten; die neue tatsächliche World-Prüfung hat die vollständig aufgelöste Platzierung mit den erhaltenen Themenhindernissen bestätigt.

Der Gripfaktor 0,18 reduziert die Geschwindigkeit der Richtungsanpassung, nicht pauschal das Tempo. Spieler und Gegner verwenden denselben zeitbasierten Integrator. Vorsichtige Gegner wählen ab der sichtbaren Vorwarnung Schnee; der Pro-Modus und jeder dritte schnellere Gegner können bewusst die Eislinie nehmen. Sie erhalten keine Gripbefreiung. Die [aktuelle Ergebnissicherung](evidence/local_gate_summary_20261129.json) dokumentiert 60 erfolgreiche Regelprüfungen: identische Kontaktgrenzen und Spieler-/KI-Reaktion, 30/60/120-Hz-Vergleich, Erholung und 200-ms-Schritt. Das sind Physikregeln. Die vollständige Winterstrecke wurde zusätzlich im Stand eeec über zwei automatische Runden befahren. Die gezielte Befahrung beider Eisspuren, ihre Fehlerfälle und eine Android-Messung sind dadurch weiterhin nicht belegt.

### Drei vorrangige weitere Fahrproben

| Priorität | Konkrete Lücke | Prüfaufgabe und Grenze des vorhandenen Belegs |
|---|---|---|
| 1: Winter-Lesbarkeit und Beherrschbarkeit | Die neue explizite Eisfläche ersetzt zuvor rein optische Zufallsflecken; Regelgleichheit ist belegt, Fahrbarkeit im Verkehr noch nicht. | Beide Spuren mit gleichem Kart, bewusst zu spätes Einlenken, Wiedererlangung der Kontrolle und gleichzeitige Gegnerdurchfahrt in normaler Rennkamera fahren; LOW/HIGH vergleichen. |
| 2: Dschungelherz-Rhythmus | Belegter Planungskonflikt: Die 88-m-Warnung vor der Engstelle bei 2.922 m lag bei 2.834 m innerhalb des vorherigen generischen Sprung-/Landebereichs 2.778–2.866 m. Die bisherige Reservierung berücksichtigte nur 34 m. | Volle Warnspannen und eigene Themenwarnungen sind nun reserviert. Der gezielte World-Survey erhielt alle acht eigenen Kuppen; zwei generische Zusatzsprünge wichen optionalen Turbofeldern. Der vollständige neue eeec-Rennlauf ist bestanden. Eigene Bilder und absichtliche Fehlerproben an Kiri-Passage, Warnung, Engstelle und Zielkuppe bleiben erforderlich. |
| 3: Themenbezogene Tore der klassischen Kurse | Vollrunden-PASS belegt erfolgreiche Navigation, aber nicht die Fairness eines bewusst falsch getimten Tores. | Hafen-Tor, Holo-Lichttor, Tempel-Steintor und Laborroboter jeweils mit gültiger sowie absichtlich ungültiger Anfahrt prüfen; dieselben Zustände müssen Grafik, Ton, Treffer und KI steuern. |

Die übrigen vorhandenen Themenaufgaben bleiben individuelle Prüfgegenstände: Wurzelöffnungen im Zauberwald, Amethyst-Doppelkehre im Canyon, drei Candy-Wellen, Planeten-Doppelkehre, Oasenkurve, Vulkanimpuls, Gartenschlauch/Gießkanne, Windweichen, Expresszug, Wolkenauftrieb und Gezeitenpassage. Sie werden weder durch drei neue Landmarken noch durch den automatischen Zieleinlauf als ausgewogen erklärt.


## Kontrollierter Warnbereichsvergleich und aktuelle Kursrevisionen

Der aktuelle strikte Godot-4.6.3-Lauf hat **484 Prüfungen bei 18 real aufgebauten Strecken ohne Fehler** abgeschlossen. Er prüft Warnungen außerhalb tatsächlicher Lücken, Rampen und Flug-/Landeräume, die physische Engstellenbreite sowie den Erhalt der eigenen Themenaufgaben. Winter besitzt im aufgebauten World-Knoten die sichtbare Eisfläche; Spieler und Gegner erhalten dort dieselbe Gripregel, während die sichere Schneespur frei bleibt.

Für die Revisionszuordnung wurden anschließend beide tatsächlichen 18-Strecken-Pläne verglichen. Die Vergleichsbasis ersetzt ausschließlich `kart_course_spectacle.gd` und `track_pieces/kart_track_pieces.gd` durch deren genaue `01810e2`-Fassungen; alle übrigen aktuellen World-Quellen und Assets bleiben gleich. Die Winter-Ersetzung des generischen Expansionssprungs ist bereits in beiden Läufen aktiv und deshalb zusätzlich zu betrachten. Dies ist ein kontrollierter Vergleich der Warnplaner, keine behauptete vollständige Wiederholung des historischen Builds.

| Strecke | Sprungrampen vorher → nachher | Boostfelder vorher → nachher | TrackPieces vorher → nachher | Zusatzaktionen vorher → nachher | Mechanischer Plan geändert |
|---|---:|---:|---:|---:|---|
| `sonnenhafen` | 5 → 4 | 4 → 6 | 1 → 1 | 3 → 3 | Ja |
| `zauberwald` | 5 → 5 | 9 → 9 | 0 → 0 | 2 → 2 | Nein |
| `bergwelt` | 5 → 4 | 9 → 9 | 1 → 0 | 4 → 2 | Ja |
| `holo_city` | 5 → 5 | 12 → 9 | 1 → 0 | 4 → 2 | Ja |
| `crystal_canyon` | 4 → 4 | 12 → 14 | 1 → 0 | 4 → 4 | Ja |
| `jungle_temple` | 5 → 5 | 13 → 5 | 0 → 0 | 4 → 0 | Ja |
| `candy_cloud` | 3 → 3 | 12 → 12 | 1 → 1 | 4 → 4 | Ja |
| `volcano_night` | 4 → 3 | 12 → 12 | 0 → 1 | 4 → 4 | Ja |
| `winter_sprint` | 4 → 4 | 10 → 8 | 1 → 1 | 2 → 1 | Ja |
| `galaxy_ringway` | 4 → 4 | 13 → 15 | 1 → 0 | 4 → 4 | Ja |
| `desert_drift` | 5 → 5 | 12 → 7 | 1 → 0 | 4 → 1 | Ja |
| `learning_lab` | 4 → 4 | 14 → 11 | 1 → 0 | 4 → 2 | Ja |
| `jungle_emerald_3600` | 10 → 8 | 9 → 13 | 2 → 2 | 6 → 6 | Ja |
| `riesengarten_2400` | 2 → 2 | 13 → 13 | 0 → 0 | 3 → 3 | Nein |
| `windwerk_3000` | 4 → 3 | 16 → 18 | 2 → 2 | 5 → 5 | Ja |
| `vulkanexpress_3100` | 6 → 4 | 19 → 23 | 2 → 2 | 5 → 5 | Ja |
| `wolkensturm_3300` | 4 → 4 | 26 → 26 | 2 → 2 | 6 → 6 | Ja |
| `kristallflut_2800` | 3 → 2 | 21 → 27 | 2 → 0 | 5 → 5 | Ja |

Gleiche Zähler bei Candy Cloud und Wolkensturm bedeuten keine unveränderte Position: Dort verschieben sich die tatsächlichen Pläne. Bei allen 18 Strecken bleiben die gezählten eigenen Themenaufgaben und Passagen erhalten; die acht eigenen Dschungelherz-Kuppen sowie die Winter-Kuppen, Gletscherspalte und Brücke wurden zusätzlich einzeln geprüft. Wirkliche Verlagerungen der Produktions-Tunnelgeometrie wurden nur bei Dschungel-Tempel, Candy Cloud und Desert Drift festgestellt; zusätzliche Unterschiede in anderen Tunnel-Dictionaries betreffen reservierte Bereiche, nicht deren Baupositionen.

Die 16 als geändert ausgewiesenen Strecken erhalten durch den integrierten [Revisionshelper](../../scripts/games/kart_record_revision.gd) die Kursrevision `20261129-r2`. Zauberwald und Riesengarten bekommen allein wegen dieser Warnplanung keine neue Geometrierevision. Eine gemeinsame Fahrverhaltensrevision wegen des zeitbasierten Gripintegrators bleibt ein eigener, übergreifender Grund für die Zuordnung von Rekorden. Materialänderungen werden nicht als neuer Kursweg ausgegeben.

Die [gesicherte Ergebnistabelle](evidence/local_gate_summary_20261129.json) enthält Beobachtungen und Quellblobs. Wegen erneuter Trennung der Arbeitsumgebung konnten die vollständigen lokalen Rohberichte noch nicht dauerhaft archiviert werden; die Tabelle ist als übertragener Befund gekennzeichnet. Die älteren vollständigen 40f-Fahrten bleiben historisch gültig. Die oben dokumentierten eeec-Fahrten prüfen zusätzlich alle 18 neueren Fassungen einschließlich der 16 geänderten Pläne und der vorhandenen Winter-Regel im vollständigen Rennen mit Gegnern. Ein eigener Erfolgs-/Fehlerbeleg für jede besondere Herausforderung und die normale Rennansicht der konkreten Entscheidung bleiben getrennte Anforderungen.
