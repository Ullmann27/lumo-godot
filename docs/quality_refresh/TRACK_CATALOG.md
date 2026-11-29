# Gesamtkatalog – individuelle Überarbeitung und Abnahmestatus

Stand: 29.11.2026. Der vorgefundene Katalog enthält **18** Strecken. Mit `apex_lagune` und `tiefenrausch` umfasst er **20**. Maßgeblich sind [kart_tracks.gd](../../scripts/games/kart_tracks.gd), [kart_catalog.gd](../../scripts/games/kart_catalog.gd), die Erweiterungs-/Signaturkataloge und die jeweils integrierten Kursdefinitionen. Strecken-IDs bleiben erhalten; ähnlich klingende Welten werden nicht zusammengelegt. `bergwelt` heißt tatsächlich Himmelsinseln, `jungle_emerald_3600` Dschungelherz.

## Was in diesem Pass tatsächlich geändert wurde

[kart_catalog_quality.gd](../../scripts/games/kart_catalog_quality.gd) ergänzt für jede der 18 vorhandenen IDs eine eigene architektonische/landschaftliche Zeichensprache an drei über die Runde verteilten Stellen. Die Standorte werden gegen vorhandene Straßen geprüft und nötigenfalls versetzt oder ausgelassen. Der Bericht liegt am World-Knoten als `catalog_quality_pass`: Revision, Thema, tatsächlich gesetzte Standorte, ausgelassene Standorte und Instanzzahl. Bei einem reinen Geometriebau werden keine Kulissen erzeugt.

Der Pass verwendet dieselben instanzierten World-Meshes wie die bestehenden Welten. Eine zusätzliche Materialzuordnung trennt matte Felsen/Pflanzen, lackierte/verglaste Architektur, Metallringe und klare Kristallfacetten, ohne Gefahrensignale durch neue Blendlichter zu ersetzen. Es gibt keine neue pauschale Hindernisserie. Die Physik und vorhandenen besonderen Streckenmechaniken werden durch dieses Modul nicht geändert.

**Alle 18 bestehenden Strecken wurden im Snapshot `40f370c` anschließend durch einen automatischen Fahrer vollständig über zwei Runden gefahren.** Je Strecke wurden 16 Checkpoints, Zieleinlauf, null Rücksetzungen und null Wandkontakte protokolliert. Das ist eine aktuelle Funktionsprüfung dieses Snapshots. Spielerfeedback, absichtliche Fehlerfälle aller Hindernisse, Bildnähe zu den Referenzen und Android-Leistung sind damit nicht abgenommen. Die später ergänzte Winter-Eisregel und der neue gemeinsame Materialpass benötigen ihren eigenen wiederholten Lauf.

Statuskürzel: **Q** = individueller Quellcode-/Artpass vorhanden und Parser geprüft. **F40** = zwei vollständige automatische Runden im Snapshot `40f370c`, keine menschliche Spielprobe. **G offen** = echte Startbilder wurden geprüft und weisen noch Qualitätsmängel auf; ganze Runde nicht grafisch freigegeben. **A offen** = Android-/Fold7-Messung fehlt. Ein neuerer Quellstand erbt den Fahrstatus nicht automatisch.

## Alle vorhandenen Strecken

| ID / Name | Thema und vorhandene Stärke | Schwerpunkt des neuen eigenen Artpasses | Zu prüfende Schwäche / unklarer Abschnitt | Kurven-, Höhen- und Routenziel; tatsächlicher Stand | Status |
|---|---|---|---|---|---|
| `sonnenhafen` / Sonnenhafen | Küste, Hafen, Wasserfall; vorhandene umfangreiche Sonderwelt und Brückensysteme | Regatta-Terrassen mit Pavillons und Sitzgruppen; warme Steinflächen gegen Cyanwasser | Lange Küsten-/Brückenfolgen auf Ereignisdichte, Warnsicht und Kameraverdeckung prüfen | Bestehende Stunt-/Brückenroute bleibt Grundlage; keine neue Geometrie in diesem Artpass | Q; F40; G/A offen |
| `zauberwald` / Zauberwald | Dunkler leuchtender Wald mit Baumkronen und Pilzen | Wurzellichtungen mit verzweigten Bögen, klaren Laubmassen und bodennahen Lichtgruppen | Ähnliche Baumreihen können Kurvenausgänge verdecken; helle Pilze dürfen Warnfarben nicht ersetzen | Wurzel-/Baumdurchfahrten und thematische Gripwechsel nur nach Fahrprobe übernehmen; jetzt keine Physikänderung | Q; F40; G/A offen |
| `bergwelt` / Himmelsinseln | Schwebende Inseln, Wasserfälle und Sternenlandschaft; klare Höhenidentität | Kleine Sternenobservatorien auf echten separaten Felsplattformen | Horizont und Straßenkante bei Sprüngen/hohen Kuppen auf Trennung prüfen | Höhenlesbarkeit und Landevorschau sind Hauptkriterien; bestehende Route bleibt erhalten | Q; F40; G/A offen |
| `holo_city` / Holo City | Nachtstadt mit Glastürmen und Lichtbändern | Skyline-Atrien mit Glasfassaden und verbindenden Gebäudeteilen | Neonlinien können mit Fahrbahn-/Gefahrensignalen konkurrieren | Sichtachsen durch Stadtpassagen und angekündigte Elemente prüfen; keine verdeckten neuen Hindernisse | Q; F40; G/A offen |
| `crystal_canyon` / Kristall-Canyon | Kühle Fels- und Kristallwelt | Räumliche Amethyst-Geoden mit verschieden hohen Facetten, getrennten Stein-/Kristallmaterialien | Ähnliche Kristallgruppen und starkes Glühen könnten Gelände und Straße verschmelzen lassen | Kurvenradiuswechsel und Engstellen anhand echter Fahrprobe abstimmen; Artpass ändert keine Route | Q; F40; G/A offen |
| `jungle_temple` / Dschungel-Tempel | Tempelarchitektur und dichter Dschungel | Gestufte Tempelterrassen mit Pfeilern, Friesen und markanten Proportionen | Architektur-/Vegetationsdichte an Einfahrten auf frühe Kurvenlesbarkeit prüfen | Öffnende Durchgänge und räumliche Entscheidungen bleiben thematisches Ziel; nicht allein durch Deko erfüllt | Q; F40; G/A offen |
| `candy_cloud` / Candy Cloud Circuit | Helle Süßigkeiten-/Wolkenformen, vorhandener eigener Materiallook | Zucker-Karussells mit abgestuften Rundungen und kontrastierenden Stützen | Pastelltöne, Randmarkierung und Kart benötigen klare Helligkeitstrennung | Rhythmus aus weiten Driftkurven und kurzen Erholungen prüfen; vorhandene Strecke bleibt | Q; F40; G/A offen |
| `volcano_night` / Volcano Night Run | Dunkle Vulkanwelt mit warmer Glut | Gruppen unterschiedlich hoher Basaltschlote mit begrenzter leuchtender Öffnung | Dunkler Asphalt vor dunklem Basalt und rote Gefahren vor Glut auf Lesbarkeit prüfen | Zeitlich angekündigte Vulkanereignisse und sichere Spuren einzeln prüfen; keine generische Rampenkopie | Q; F40; G/A offen |
| `winter_sprint` / Winter-Sprint | Schnee-/Eiswelt | Alpenhütten mit Schneekappen, klarer Holz-/Schneegrenze und seitlichen Eisformen | Eisgrenzen und Schneeverwehungen müssen vor der Lenkentscheidung lesbar sein | Neu: reales Eisband 940–980 m links, 120 m sichtbare Vorwarnung, gemeinsame Spieler-/KI-Gripregel; Regeltest bestanden, neuer Rennlauf offen | Q + Eisregel; F40 vor Eis; G/A offen |
| `galaxy_ringway` / Galaxy Ringway | Weltraum-/Orbitwelt | Orbit-Relais mit Metallring und heller Kernform | Helle Hintergrundelemente dürfen Kurven und mögliche Landungen nicht überdecken | Höhen- und Kurvenstaffelung mit normaler Rennkamera prüfen; bestehende Mechanik unverändert | Q; F40; G/A offen |
| `desert_drift` / Desert Dune Drift | Warme Wüstenlandschaft und Driftidentität | Oasen-Windgärten mit Wasserbecken, Obelisken und Schattendach | Wiederholende Sandflächen können Tempo- und Kurvengefühl verflachen | Brems-/Driftmarken und Unterschied von Straße/Sand bestätigen; keine zusätzliche Pflichtgefahr | Q; F40; G/A offen |
| `learning_lab` / Funkel-Labor | Freundliche Labor-/Maschinenwelt | Roboter-Werkinseln mit gestaffelten Köpfen, klaren Plattformen und sparsamem Signalfarbanteil | Ähnliche Laborrequisiten könnten keine Orientierung über die Runde liefern | Maschinenbezogene Spurentscheidungen aus bestehendem Kurs prüfen; Lernspiel bleibt außerhalb des Rennens | Q; F40; G/A offen |
| `jungle_emerald_3600` / Dschungelherz | Eigenständige 3,6-km-Expeditionswelt mit Flusshafen, Wurzelgrotte und Kronenbrücke | Kronen-Forschercamps mit erhöhten Plattformen und Laubmassen | Viele Teilwelten müssen zusammenhängend lesbar bleiben; Übergänge nicht als Leerwege | Vorhandene Abschnittsfolge gezielt fahren; Höhen/Brücken und neuere Herausforderungen regressionsprüfen | Q; F40; G/A offen |
| `riesengarten_2400` / Riesengarten | Eigene 2,4-km-Welt mit Gießkannen-Schanze, Schlauch und Gewächshaus | Gartenstillleben mit übergroßen Pflanzgefäßen, Blumen und Werkzeugen | Größenmaßstab darf nicht die Landung oder nächste Kurve verdecken | Maßstab für Präzisionslinien nutzen; bestehende Gartengeometrie erhalten und gesondert prüfen | Q; F40; G/A offen |
| `windwerk_3000` / Lumos Windwerk | Eigene 3,0-km-Windbahn mit Turbinental, Weichen und Signaltoren | Windbahn-Stellwerke mit deutlichen Gebäudesilhouetten und Signalmasten | Signaltore und Dekosignale dürfen nicht dieselbe verbindliche Bedeutung vortäuschen | Bestehende Weichen-/Windentscheidungen über gleiche Zustände prüfen; neue Kulissen sind keine aktiven Tore | Q; F40; G/A offen |
| `vulkanexpress_3100` / Vulkanexpress | Eigenständige Signaturstrecke mit Vulkan-/Expresswelt | Express-Stützpunkte mit Holzschwellen, Gleisstücken und Betriebsbauten | Bahn-/Vulkaneffekte müssen vor der Fahrentscheidung angekündigt bleiben | Vorhandene Streckenabschnitte und Sonderereignisse getrennt testen; Materialpass erhält Hauptidentität | Q; F40; G/A offen |
| `wolkensturm_3300` / Wolkensturm | Eigenständige Signaturstrecke mit Sturm-/Wolkenwelt | Wetterbeobachtungstürme und klar erkennbare Messgeräte | Windinformation, Fahrbahn und Himmelswolken müssen unterscheidbar sein | Bestehende Wind-/Höhenmechanik auf Lande- und Kameralesbarkeit prüfen; keine unbemerkte Physikänderung | Q; F40; G/A offen |
| `kristallflut_2800` / Kristallflut | Eigenständige Signaturstrecke mit Wasser/Kristall-Thema | Gezeiten-Pavillons mit Stützen, Dach und hervorgehobener Kristallform | Reflexe, Wasserflächen und glatte Straßenränder auf Fahrbarkeit/Gripinformation prüfen | Vorhandene Gezeiten-/Spurabschnitte als eigenes Erlebnis prüfen; neue Landmarken bleiben neben der Fahrbahn | Q; F40; G/A offen |

Die Namen und vorhandenen Themen stammen aus den integrierten Kurs-/Katalogquellen. Aussagen unter „zu prüfen“ sind Prüfrisiken, keine als beobachtet ausgegebenen Spielerurteile.

## Zwei neue Referenzstrecken

| ID / Name | Eigenständiges Erlebnis | Tatsächlicher Quellstand | Noch erforderliche Abnahme |
|---|---|---|---|
| `apex_lagune` / Apex-Lagune | Motorsportküste, frühe Haarnadel, Doppelkehren, S-Kurven, Brücke, Wasserfenster, gemeinsame Ring-/Haipassage, Hafen/Galerie/Stadion | Geschlossene 3.559,43-m-Route, zusammenhängendes Deck mit Kollisionsflächen, Stuntdaten, Umgebung und Kameraanker; Parser-/Geometrieprüfung vorhanden | Zwei automatische Runden in r1 belegt; Hafen r2, KI-/Warn-/Fehlerfälle der neuen Revision, Bildabgleich und Zielgerät weiter gesondert prüfen |
| `tiefenrausch` / Tiefenrausch | Bergwerkseinfahrt, 720°-Abfahrt, Tunnelpräzisionssprung, fahrzeugbezogen ×5, echter Loop und kontrollierte Rückkehr | Geschlossene 6.181,01-m-Hauptkoordinate, separate zwingende physische Looproute, 700-m-Auslauf, Sprungdaten, Höhle/Bergwelt und Kameraanker | 40f370c ist wegen 0 gefahrenen Loops und 162 Rücksetzungen kein Kurs-PASS; Loopkorrektur/Präzisionsmatrix, ×5, KI und Bildvergleich in neuem Snapshot getrennt nachweisen |

Geometrie-, Abschnitts- und Referenzanalyse: [REFERENCE_PLAN.md](REFERENCE_PLAN.md). Maschinell prüfbare Quell-/Geometriedaten: [course_contract.json](evidence/course_contract.json). Diese Dateien bleiben von aktuellen Fahr-/Performanceberichten getrennt.

## Integrationsvertrag des Altstreckenmoduls

`CATALOG_QUALITY.decorate(world)` wird einmal vor dem Flush der Instanzgruppen aufgerufen. Es ruft selbst keinen Flush auf. Bei Neubau desselben World-Knotens muss dessen Metadatum `catalog_quality_pass` zurückgesetzt werden, damit die neue Strecke wieder ihre eigenen Landmarken erhält.

Optional liefert `material_for(world, kind, glow, base)` ein pro Welt/Materialtyp gecachtes Material; der Aufruf erfolgt nach der generischen Materialwahl und vor spezielleren vorhandenen Shadern. Spezialshader behalten damit Vorrang. Der Pass fügt keine pro-Frame-Suchen und keine dynamischen Lichter hinzu.

Abnahme pro Strecke verlangt weiterhin: vollständige gefahrene Runde, mindestens ein Erfolgs-/Fehlerfall je tatsächlich verwendetem neuen Hindernistyp, lesbare Rennkamera, überprüfte Rücksetzung, konkrete Spielerbeurteilung und dokumentiertes Leistungsprofil. Eine gleiche Anzahl an Landmarken ist kein Nachweis gleicher Spielerfahrung.


## Gemessene vollständige Fahrten der 18 Altstrecken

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

## Einzelner Bildbefund aus den tatsächlichen Startaufnahmen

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

Der zunächst untersuchte Standort bei 360 m wurde verworfen, weil er mit dem vorhandenen Gletschertunnel kollidiert hätte. Für 820–1000 m wurde der echte integrierte Plan geprüft: maximale Längsneigung rund 7,07 %, Richtungsänderung höchstens rund 5,48° pro 10 m, kein Produktionstunnel und keine überlagerte generische Engstelle. Der sonst vorgesehene generische Engpass 905–933 m wird durch die reservierte Eis-Anfahrt verdrängt. Siehe [catalog_mechanics_selected.json](evidence/catalog_mechanics_selected.json).

Der Gripfaktor 0,18 reduziert die Geschwindigkeit der Richtungsanpassung, nicht pauschal das Tempo. Spieler und Gegner verwenden denselben zeitbasierten Integrator. Vorsichtige Gegner wählen ab der sichtbaren Vorwarnung Schnee; der Pro-Modus und jeder dritte schnellere Gegner können bewusst die Eislinie nehmen. Sie erhalten keine Gripbefreiung. [surface_grip.json](evidence/surface_grip.json) enthält 58 erfolgreiche Regelprüfungen: identische Kontaktgrenzen und Spieler-/KI-Reaktion, 30/60/120-Hz-Vergleich, Erholung und 200-ms-Schritt. Das sind Physikregeln, noch kein neuer kompletter Eis-Rennlauf und keine Android-Messung.

### Drei vorrangige weitere Fahrproben

| Priorität | Konkrete Lücke | Prüfaufgabe und Grenze des vorhandenen Belegs |
|---|---|---|
| 1: Winter-Lesbarkeit und Beherrschbarkeit | Die neue explizite Eisfläche ersetzt zuvor rein optische Zufallsflecken; Regelgleichheit ist belegt, Fahrbarkeit im Verkehr noch nicht. | Beide Spuren mit gleichem Kart, bewusst zu spätes Einlenken, Wiedererlangung der Kontrolle und gleichzeitige Gegnerdurchfahrt in normaler Rennkamera fahren; LOW/HIGH vergleichen. |
| 2: Dschungelherz-Rhythmus | Acht eigene Kuppen plus zwei generische Sprünge und weitere generische Engstellen können thematische Entscheidungen überdecken. Eine hohe Zahl allein ist kein Qualitätsmerkmal. | Kiri-Passage um 2652–2704 m, generischen Sprung um 2778–2866 m, Engstelle um 2922–2950 m und eigene Kuppe um 3092–3168 m zusammen fahren. Überlappungen anhand wirklicher Warn-/Flug-/Erholungsräume entscheiden; ohne belegten Konflikt keine bestehende Mechanik entfernen. |
| 3: Themenbezogene Tore der klassischen Kurse | Vollrunden-PASS belegt erfolgreiche Navigation, aber nicht die Fairness eines bewusst falsch getimten Tores. | Hafen-Tor, Holo-Lichttor, Tempel-Steintor und Laborroboter jeweils mit gültiger sowie absichtlich ungültiger Anfahrt prüfen; dieselben Zustände müssen Grafik, Ton, Treffer und KI steuern. |

Die übrigen vorhandenen Themenaufgaben bleiben individuelle Prüfgegenstände: Wurzelöffnungen im Zauberwald, Amethyst-Doppelkehre im Canyon, drei Candy-Wellen, Planeten-Doppelkehre, Oasenkurve, Vulkanimpuls, Gartenschlauch/Gießkanne, Windweichen, Expresszug, Wolkenauftrieb und Gezeitenpassage. Sie werden weder durch drei neue Landmarken noch durch den automatischen Zieleinlauf als ausgewogen erklärt.
