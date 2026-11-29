# Aktueller Prüfstand LUMO Kart

Stand: 29.11.2026. Letzter vollständig gefahrener integrierter Prüfstand ist `eeecdc98c296a49179db259e8b8ec3f3ed176db4`. Beide neuen Strecken und alle 18 Bestandsstrecken sind auf diesem Stand in tatsächlichen automatischen Zweirundenrennen bestanden. Der gesamte Qualitätslauf bleibt **fehlgeschlagen**, weil die aktuelle Serienflotte den geometrischen Fahrer-/Hüllenabstandstest nicht besteht. Die visuelle Referenzabnahme, vollständige Fahrzeugfamilien, die neue Android-APK und die Fold7-Messung sind weiterhin offen.

Der Review-PR wird auf diesen geprüften Quellstand plus die hier verknüpften Originalnachweise gebracht. Neuere Küsten-, Wasser-, Bay- und Fahrerkandidaten laufen auf getrennten Prüfzweigen. Ihre Teilresultate werden unten mit eigenem Commit genannt und ändern frühere Ergebnisse nicht rückwirkend.

## Versionsgebundene Ergebnisse

Alle eeec-Belege stammen aus [Run 46299415541](https://github.com/Ullmann27/lumo-godot/actions/runs/46299415541), Versuch 1.

| Bereich | Originalbeleg | Ergebnis und Grenze |
| --- | --- | --- |
| Import und Quellen-/Weltverträge | [Original-Quellenbericht](evidence/source_acceptance_eeecdc98.json) | Vollständiger Import und 15 konkrete Vertragsprüfungen bestanden. Dies ist kein Grafik- oder Gerätepass. |
| Apex-Lagune r2 | [Original-Rennbericht](evidence/apex_runtime_eeecdc98.json), Artefakt 15326635997 | Zwei vollständige Runden, 151,850 s, 16 Checkpoints, 0 Rücksetzungen und 0 Wandkontakte. Durchgehendes Rennvideo vorhanden. |
| Tiefenrausch r2, normale 60-Hz-Schritte | [Original-Rennbericht](evidence/tiefenrausch_runtime_eeecdc98.json), Artefakt 15327255096 | Zwei vollständige Runden, 205,300 s, 16 Checkpoints, zwei physische Loopings, 0 Rücksetzungen und 0 Wandkontakte; tatsächlicher Faktor 4,997729977. |
| Tiefenrausch r2, wiederkehrende 100-ms-Schritte | [Original-Hitchbericht](evidence/tiefenrausch_hitches_eeecdc98.json), Artefakt 15325767440 | Zwei Runden, 206,983 s, 16 Checkpoints, zwei Loopings, 0 Rücksetzungen und 0 Wandkontakte; tatsächlicher Faktor 4,997295691. Headless, kein Bild-/Gerätebeleg. |
| Alle 18 bestehenden Strecken | [Original-Katalogrennen](evidence/legacy_runtime_eeecdc98.json), Artefakt 15326167884 | Jede Strecke beendet zwei vollständige Runden mit 16 Checkpoints, 0 Rücksetzungen und 0 Wandkontakten. Keine KI-Flugrettung. |
| 16 gezielte Erfolgs-/Fehlerzustände | [Original-Zustandsbericht](evidence/reference_states_eeecdc98.json), Artefakt 15326292315 | Echte Sprung-, Hai-, Wasser-, Loop-, KI- und Hafenproben bestanden. Originalbilder und 16 kurze Clips vorhanden. Numerische Treffer-/Rettungsprüfung ersetzt keine Bewertung der sichtbaren Trefferanimation. |
| Produktionsflotte | Dasselbe Run, Driver-Artefakt 15325289495 | 648 reale Pose-/LOD-Erfassungen vorhanden; vollständige Engine-BVH-Abnahme **FAIL**. Isolierte R02-Reviewassets sind hier noch nicht aktiviert. |
| Visuelle Qualität aller Strecken | Original-PNGs samt Frame-Metadaten; [699-Sichtbericht aller 18 Bestandsstrecken](LEGACY_VISUAL_REVIEW_69911.md) | Keine vollständige Referenzfreigabe. Gegenüber den Konzepten bleiben deutliche Defizite. Die konkrete 699-Bildsichtung wird nicht als neue eeec-Bildsichtung ausgegeben. |
| Flutter-/Android-Vorprüfung | [Run 46299102265](https://github.com/Ullmann27/lumo-lernen/actions/runs/46299102265), Quellstand `8505ad23103e44896a3db0d34f7039f70e96c848` | 81 Host-/UI-/Speichertests und 151 native Export-/SDK-Verträge bestanden. Noch kein neues Kart-PCK/APK und keine neue Gerätefahrt. |

## Vollständige Fahrten des bestehenden Katalogs

Die Zahlen kommen aus dem unveränderten eeec-Originalbericht. Der Produktionscontroller erhielt deterministische Eingaben; ein Positionsskript ersetzte keine Runde. Zeitangaben sind simulierte Rennsekunden, keine gemessene Renderleistung.

| Strecken-ID | Zeit für 2 Runden [s] | Checkpoints | Rücksetzungen | Wandkontakte | KI-Flugrettungen gesamt |
| --- | ---: | ---: | ---: | ---: | ---: |
| `sonnenhafen` | 77.050 | 16 | 0 | 0 | 0 |
| `zauberwald` | 81.733 | 16 | 0 | 0 | 0 |
| `bergwelt` | 84.233 | 16 | 0 | 0 | 0 |
| `holo_city` | 80.767 | 16 | 0 | 0 | 0 |
| `crystal_canyon` | 79.467 | 16 | 0 | 0 | 0 |
| `jungle_temple` | 83.417 | 16 | 0 | 0 | 0 |
| `candy_cloud` | 79.550 | 16 | 0 | 0 | 0 |
| `volcano_night` | 81.200 | 16 | 0 | 0 | 0 |
| `winter_sprint` | 82.967 | 16 | 0 | 0 | 0 |
| `galaxy_ringway` | 81.117 | 16 | 0 | 0 | 0 |
| `desert_drift` | 82.950 | 16 | 0 | 0 | 0 |
| `learning_lab` | 80.450 | 16 | 0 | 0 | 0 |
| `jungle_emerald_3600` | 149.967 | 16 | 0 | 0 | 0 |
| `riesengarten_2400` | 105.617 | 16 | 0 | 0 | 0 |
| `windwerk_3000` | 124.950 | 16 | 0 | 0 | 0 |
| `vulkanexpress_3100` | 130.000 | 16 | 0 | 0 | 0 |
| `wolkensturm_3300` | 138.783 | 16 | 0 | 0 | 0 |
| `kristallflut_2800` | 116.950 | 16 | 0 | 0 | 0 |

Der [Streckenkatalog](TRACK_CATALOG.md) dokumentiert die 20 IDs, deren individuelle Themen, tatsächliche Änderungen und offene Prüfungen. Ein automatischer Zieleinlauf belegt weder gleichwertigen Spielspaß noch faire absichtliche Fehlerfälle jeder Themenmechanik.

## Die beiden vollständigen Referenzrennen und Videos

Apex-Lagune r2 erfasste über 9.111 Produktionsschritte **7.151,9262455 m tatsächlichen dreidimensionalen Weg**, ohne Rettungsversetzungen einzurechnen. Alle fünf Gegner hatten je zwei räumlich erkannte Absprünge und zwei gültige Landungen ohne Flugrettung. Das Zweirundenrennen nutzte die unveränderte Produktions-Rennkamera.

Tiefenrausch r2 erfasste über 12.318 normale Schritte **13.749,5813499 m tatsächlichen dreidimensionalen Weg**, einschließlich der vollständig gefahrenen zwingenden Looproute. Die Hauptkoordinate von 6.181,0063 m bildet allein nicht die ganze räumliche Loopstrecke ab. Alle fünf Gegner hatten je zwei gültige Sprunglandungen und zwei vollständige Loops ohne Flugrettung.

| Video | Unveränderte Dateigröße / SHA256 | Bildfolge |
| --- | --- | --- |
| `apex_lagune.mp4` | 128.057.770 Bytes; `884a1f891a4ad19e9a98b6aae2a6c956bb78bfea2edc177224fe25b0a64bc8f2` | 2.277 echte Frames, 1280×720, 15 Bilder je simulierter Sekunde, 151,8 s |
| `tiefenrausch.mp4` | 125.700.056 Bytes; `d2faf821c4478f784b03f2b6631b016d69b070627a52adebb0112259d507e292` | 3.079 echte Frames, 1280×720, 15 Bilder je simulierter Sekunde, 205,2667 s |

Die [vollständige Medienprovenienz](evidence/fullrace_media_eeecdc98.json) enthält beide ZIP-Digests, alle extrahierten Bild-/Frame-Hashes und die exakten Rohberichte. Die unveränderten [Apex-Encodingdaten](evidence/apex_video_encoding_eeecdc98.json) und [Mine-Encodingdaten](evidence/tiefenrausch_video_encoding_eeecdc98.json) erhalten die einzelnen Originalframe-Prüfsummen und Encoderprüfung. Die Abweichung von Videolänge und Rennzeit folgt dem festen 15-Hz-Abtastintervall. **Die Videobildrate ist keine gemessene Gerätebildrate. Beide gelieferten MP4s sind ohne Ton.** Die tatsächlichen Dateien wurden mit ffprobe geprüft: jeweils genau ein H.264-Videostream, keine Audiospur. Audiozustandsereignisse bei Dummy-Ausgabe sind deshalb kein hörbarer Klang-/Mischungsnachweis.

Apex r2 enthielt im als Küsten-S bezeichneten Abschnitt noch eine lange Gerade mit anschließendem Bogen. Der später geometrisch verbesserte r3-Kurs besitzt eine echte wechselnde S-Linie; das vollständige r2-Video wird nicht als r3-Fahrt ausgegeben.

## Faktor fünf: dieselbe tatsächliche Weg-/Zeitmessung für beide Werte

Der Messvertrag `qualified_world_path_250ms_v2` summiert echte dreidimensionale Positionswege in vollständigen 250-ms-Fenstern und dividiert durch die tatsächlich aufsummierte Simulationszeit. Vor jedem gültigen Fenster liegen mindestens 250 ms qualifizierte stabile Fahrt. Die normale Referenz verwendet dasselbe Kart/Profil und schließt Boost, Aufhol-/Item-/Sondertempo, Kontakt, Drift, Bremsen, Landungsübergang, Flug und Rettungsversetzung aus.

| Tatsächlicher Lauf | Normale Referenz m/s | Höchstfenster m/s | Quotient | Simulierte Rennzeit |
| --- | ---: | ---: | ---: | ---: |
| eeec, normale 60-Hz-Schritte | 47,9714224338532 | 239,748215913772 | 4,99772997651584 | 205,300000000042 s |
| eeec, 100 ms bei jedem 17. Schritt | 47,9702179431915 | 239,721363425255 | 4,99729569102946 | 206,983333333376 s |

Im Hitchlauf sind die konkreten gleich langen Fenster **11,9925544857979 m / 0,25 s** und **59,9303408563137 m / 0,25 s**. Er umfasst 9.597 tatsächliche Simulationsschritte, zwei vollständige Runden, 16 Checkpoints und zwei Loops ohne Rücksetzung/Wandkontakt. Beide Messsituationen bleiben getrennt.

Der alte unqualifizierte Normalpeak 49,8446559906006 m/s enthielt den tatsächlichen Gameplayfaktor 1,06351496729029. Er war daher keine unveränderte normale Referenz. Dieser rohe Momentanpunkt bleibt mit Delta, Skalar, Positionsbewegung und Multiplikatoren im Bericht erhalten. Die Messkorrektur änderte keine Fahrzeugbewegung und kappte keinen Messwert; der strikte Bereich bleibt **4,97 bis 5,03**. 29 reine Messregressionen und die echten Rennen bestanden. Dies belegt das verwendete Comet-/Flott-Profil, keine pauschale Abnahme aller Fahrzeugkonfigurationen.

Der frühere 699-Hitch-/Mine-FAIL mit dem alten Nenner bleibt historisch FAIL. Der erfolgreiche Nachfolgelauf überschreibt ihn nicht.

## Hindernisse und bewusste Fehlerfälle

Die 16 eeec-Zustandsfälle verwenden die echten Produktionszustände. Der Präzisionssprung umfasst gültige mittige und seitlich versetzte Landungen sowie bewusst zu kurze, zu lange und seitlich verfehlte Anfahrten. Die drei ungültigen Fälle lösen jeweils eine tatsächliche Rücksetzung aus. Der Looping enthält eine erfolgreiche vollständige Durchfahrt mit 100-ms-Schritt und den definierten Fehlerfall unzureichender Einfahrt.

Hai-Erfolg und Hai-Treffer liegen an derselben Passage. Der Erfolg erfasst Feuerring und räumliche Landung; der Fehlversuch erfasst echten Kontakt, Halteanimation und genau eine sichere Rücksetzung. Die neue Bilderprüfung zeigte trotzdem eine sichtbare Überschneidung von Haikörper und Kart während des Haltenachlaufs. Die Animation ist daher **noch nicht visuell freigegeben**; eine getrennte Nachkorrektur wird geprüft.

Die Hafenprobe misst bei gleicher 40-m/s-Anfahrt **6,383333 s innen** und **6,783333 s außen**, jeweils ohne Wandkontakt/Rücksetzung. Eine bewusst verspätete Spuränderung trifft die tatsächliche Insel dreimal. Der Innenweg ist fahrerisch enger; diese konkrete Probe belegt einen Vorteil von 0,4 s, keine allgemeine Balance über alle Fahrniveaus.

Alle fünf Gegner werden in beiden neuen Welten zusätzlich mit eigener realer Absprungvorbereitung, Flugbahn und gültiger Landung geprüft. Sie erhalten keine unsichtbare Brücke über die Lücke.

## Neuere, getrennte Kandidaten

Diese Änderungen sind noch nicht Teil des oben dokumentierten eeec-Vollrennstands. Der nächste zusammengeführte Prüfstand ist in [CANDIDATE_R3.md](CANDIDATE_R3.md) vor der Ausführung beschrieben; seine neuen Laufzeitergebnisse sind bis zum Abschluss offen:

| Kandidat | Tatsächlich geprüft | Weiterhin offen |
| --- | --- | --- |
| Küsten-S / Wasser / Drift `47754d83b1c731b78614357e32c1d329ff140a2b`, [Run 46303588466](https://github.com/Ullmann27/lumo-godot/actions/runs/46303588466) | Exakte 4.6.3: 3.994 allgemeine, 1.087 Kurs-, 172 Gegner-, 324 Records-/Resume- und 1.057 Hafenchecks sowie alle 20 Track-Verträge bestanden. Vier echte Wasser-/Driftfixtures und Clips bestanden. Neue S-Linie mit mindestens 53,54 m Radius und vier wechselnden Lenkrichtungen; Apex r3, Mine unverändert r2. | Vollständige r3-Runde, aktualisierte Referenzbilder und noch unzureichende Wasserform. Ein schmaler Quell-/Zustandspass ersetzt keine Ganzrundenabnahme. |
| Bay-Kamera/Feuer `b1f11e9367a0dff78e04c4644701d9cf8e40f7a4`, [Run 46302581933](https://github.com/Ullmann27/lumo-godot/actions/runs/46302581933) | Zwei echte Bay-Fixtures numerisch bestanden; die konkrete Feuer-Naht im Originalbild beseitigt. | Sichtbare Haikörper-/Kartdurchdringung im Nachlauf. Der neue ee0-Animationsstand wird auf einem eigenen Folgezweig geprüft. |
| Comet Arm-/Hüllenkandidat `e6e87b6195795b66c8ba2f0fdb6ed7d84cc2c904`, [Run 46298905840](https://github.com/Ullmann27/lumo-godot/actions/runs/46298905840) | 27 reale Pose-/LOD-Kombinationen geometrisch bestanden; konkrete Arm-/Schweif-/Hüllenkontakte behoben. | Tatsächliche Sitz-/Pedalauflagen waren dadurch noch nicht nachgewiesen; keine Flottenfreigabe. |
| Comet Sitz-/Pedalkandidat `3b896b39880c821f94159859b0b6ce9673b89e0a`, [Run 46303436522](https://github.com/Ullmann27/lumo-godot/actions/runs/46303436522) | 4.6.3-Buffer-/Morph-/LOD-Erhaltung, 108 echte Ansichten, aktuelle Pose-Erfassung und beide Prüferregressionen bestanden. | Aktuelle vollständige Engine-Clearance **FAIL**; konkrete Kontaktanalyse läuft. Kohärente LODs und alle 24 Designs sind noch nicht freigegeben. |

Die weitere Architektur-/Küstenform und gezielte Winter-/Waldmaterialkorrekturen sind als Quelle gesichert. Ihre tatsächlichen Welt- und Shaderbilder werden im nächsten gemeinsamen Kandidaten benötigt. Kein Komponentenrender gibt eine ganze Strecke frei.

## Grafik, Leistung und Android-Integration

Die eeec-Rendernachweise entstanden unter Godot 4.6.3-stable.official (`7d41c59c4`), Linux/X11, tatsächlich `gl_compatibility`/OpenGL3 und llvmpipe LLVM 20.1.2, Profil high, **1280×720**. `forward_plus` ist nur die Projektvoreinstellung. Die protokollierten manuell fortgeschrittenen CPU-Schrittzeiten sind keine Renderbildzeiten. Der Hitchlauf war headless. Es gibt keine neue native 4K-Abnahme, keine gemessene Fold7-60-fps-Aussage und keinen thermischen Langzeittest.

Der eigene Flutter-Zweig `feature/apex-tiefenrausch-android-qa-20261129` enthält die vollständige 20er-Namenszuordnung und die Originale der erfolgreichen Host-/Exportvorprüfung. Dokumentationsstand ist `b6e8dfe0abc0c47d06fa084da718307f32da1873`; der tatsächlich getestete Source ist `8505ad23103e44896a3db0d34f7039f70e96c848`. Die Analyse meldete 0 Fehler, 5 Warnungen und 306 Hinweise. Der bisherige Godot-Pin `a67345d72a5c055d56fa4447c964a02deddc564e` und Paketstand `0.15.21+2104` bleiben unverändert.

[BUILD.md](BUILD.md) enthält exakte Start-/Exportanweisungen, Engine-/AAR-/SDK-Parameter, den vorhandenen readonly Gerätebegleitlogger und dessen Grenzen. Flutter-HWUI-Werte werden nicht als Godot-3D-FPS ausgegeben. Für eine tatsächliche APK-Auslieferung fehlen noch der kohärente freigegebene Kandidat, aktualisierter Pin/Version/Assetvertrag, vollständiger Build, installierte Android-Prüfung und erneute Verifikation der ausgelieferten Datei.

## Was noch zur vollständigen Abnahme fehlt

- Referenztreue und Lesbarkeit der ganzen beiden neuen Strecken aus der Rennkamera, einschließlich vollständiger r3-Apex-Fahrt und neuer gezielter Bay-/Wasserbilder.
- Je Bestandsstrecke die thematischen Entscheidungs- und Fehleransichten; 36 neue Erstpassage-Aufnahmen und ihre echte Weltmetadatenprobe sind vorbereitet.
- Sichtbare Sitz-/Pedalauflagen, kollisionsfreie aktuelle Bewegung, kohärente LOD-Familien und tatsächliche Abnahme aller 24 verwendeten Fahrzeughüllen.
- Unveränderte verpflichtende PR-/Integrationsgates, anschließend versionierter signierter ARM64-Build und installierte Android-Tests.
- Messung von tatsächlichen 3D-Framezeiten, Speicher-/Thermalverlauf und Touchbedienung auf dem verfügbaren Zielgerät; menschliche Fahrproben für Rhythmus, Schwierigkeit und Routenbalance.

Der produktive Main und fremde Refresh-Zweige wurden nicht verändert. Historische Protokolle bleiben als Ausgangsbelege erhalten; neue Freigaben werden nur dem jeweils tatsächlich geprüften Commit zugeordnet.
