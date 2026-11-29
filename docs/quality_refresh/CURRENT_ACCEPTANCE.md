# Aktueller Prüfstand LUMO Kart

Stand: 29.11.2026. Der aktuelle integrierte Zwischenstand besteht aus dem vollständig gefahrenen **4ce5a11c18e406ce9aa830e2c1240ba230ae04e9** und den gezielt bestandenen Integrationskorrekturen **0eb7ebda7e499f4fc2d7e9f7a2783968cd25b4c6**. Apex-Lagune besitzt die tatsächlich gefahrene Küsten-S-Linie in Kursrevision r3; Tiefenrausch bleibt in diesem Stand r2. Beide neuen Strecken und alle 18 Bestandsstrecken haben vollständige automatische Zweirundenrennen bestanden. 21 gezielte Erfolgs-/Fehlerzustände, die aktualisierten Quellen-/Weltverträge und die getrennten Integrationsregressionen sind bestanden.

**Der Auftrag ist weiterhin nicht vollständig abgenommen.** Die unveränderte Produktionsflotte besteht die Fahrer-/Hüllenprüfung nicht; der gesamte 4ce-Workflow ist dadurch rot. Die visuelle Referenzqualität aller Strecken, die kohärente gesamte Fahrzeugfamilie, die neue Android-APK und die Fold7-Leistung sind noch offen. Der PR bleibt ein Draft, Main und fremde Refresh-Zweige bleiben unverändert.

## Welche Quelle welcher Nachweis prüft

| Quelle | Tatsächlicher Lauf | Geltungsbereich |
| --- | --- | --- |
| `4ce5a11c18e406ce9aa830e2c1240ba230ae04e9` | [Run 46306611283, Versuch 1](https://github.com/Ullmann27/lumo-godot/actions/runs/46306611283) | Ganze Rennen auf allen 20 IDs, 21 Zustandsfälle, 21 Quellen-/Weltprüfer nach Vollimport, neue Abschnittszeiten und aktuelle Originalbilder. Produktionsflotten-BVH FAIL. |
| `0eb7ebda7e499f4fc2d7e9f7a2783968cd25b4c6` | [Run 46309284975, Versuch 1](https://github.com/Ullmann27/lumo-godot/actions/runs/46309284975) | Acht eng begrenzte Integrationskorrekturen auf 4ce; Materialbesitz, Materialbatch-Lifecycle, Original-PBR-Vertrag, tatsächlicher Eingabepilot der zwei neuen Strecken, Null-Delta-Synchronisierung, Pickup-Verbrauch und deklarierte Grafikprofile. Alle gezielten Schritte PASS. |
| Draft-PR-Konsolidierung | [PR 234](https://github.com/Ullmann27/lumo-godot/pull/234) | Übernimmt diese geprüften Quellen und die zugehörigen Originalberichte. Die verpflichtenden PR-Gates müssen den tatsächlichen Konsolidierungscommit erneut prüfen; ältere PASS-Marker ersetzen sie nicht. |

Die folgenden Kandidaten sind **nicht** in diesen Produktstand übernommen: verkürzter Mine-r3-Rückweg, neue Mine-Außenlandschaft/Höhlenboden, feinere Wassertröpfchen, verkleinertes Auspuffpilotlicht und R02/R03-Fahrer-/LOD-Assets. Ihre eigenen Quell- und Teilergebnisse dürfen die oben genannten Rennen nicht rückwirkend verändern.

## Aktuelle Ergebnisse im Spiel

| Bereich | Originalbeleg | Ergebnis und Grenze |
| --- | --- | --- |
| Vollimport und 21 Quellen-/Weltprüfer | [Originalbericht 4ce](evidence/mechanics_acceptance_4ce5a11c.json) | Alle 22 berichteten Schritte PASS, darunter tatsächliche World-, Kurs-, Hafen-, Sichtbarkeits-, Warnplan-, HUD-, Fahrzeug-LOD- und Recordsverträge. Kein Grafik-/Gerätepass. |
| Apex-Lagune r3 | [Originalrennen](evidence/apex_runtime_4ce5a11c.json), Artefakt 15328879529 | Zwei Runden, **150,900 s**, 16 Checkpoints, 0 Rücksetzungen, 0 Wandkontakte. Alle fünf Gegner je zwei räumliche Absprünge und zwei gültige Landungen, keine Flugrettung. |
| Tiefenrausch r2, gewöhnliche 60-Hz-Schritte | [Originalrennen 4ce](evidence/mine_runtime_4ce5a11c.json), Artefakt 15328864578 | Zwei Runden, **205,300 s**, 16 Checkpoints, zwei Loops, 0 Rücksetzungen und 0 Wandkontakte. Alle fünf Gegner je zwei tatsächliche Absprünge, gültige Landungen und Loops, keine Flugrettung. Gemessener Faktor **4,99772997651584**. |
| Tiefenrausch r2, 100 ms bei jedem 17. Schritt | [Original-Hitchbericht](evidence/mine_hitches_4ce5a11c.json), Artefakt 15328111959 | Zwei Runden, **206,983333 s**, 16 Checkpoints, zwei Loops, 0 Rücksetzungen und 0 Wandkontakte. Tatsächlicher Faktor **4,99729569102946**. Headless-Fahrnachweis, keine Bild-/Gerätemessung. |
| Alle 18 vorhandenen Strecken | [Original-Katalogrennen](evidence/legacy_runtime_4ce5a11c.json), Artefakt 15329171822 | Jede Strecke beendet zwei Runden mit 16 Checkpoints, 0 Rücksetzungen, 0 Wandkontakten und ohne KI-Flugrettung. Zwei tatsächliche Erstpassage-Ansichten pro Strecke kommen zu Start/Ziel hinzu. |
| 21 Erfolgs-/Fehlerzustände | [Original-Zustandsbericht](evidence/runtime_states_4ce5a11c.json), Artefakt 15328594328 | Alle gezielten Produktionszustände PASS; 21 kurze echte Clips erzeugt. Die numerische Prüfung und das bloße Vorhandensein von Bildern ergeben keine pauschale visuelle Abnahme. |
| Produktionsflotte | Driver-Artefakt 15328019052 desselben Runs | Alte Serienhüllen weiterhin BVH FAIL. Die isoliert bearbeiteten Comet-/LOD-Kandidaten sind hier nicht aktiviert. |
| Visueller Katalog | 72 Original-PNGs und jeweilige Frame-JSONs aus 4ce | Je Strecke Start/Ziel sowie echte Mechanik-/Landmarken-Erstpassage vorhanden. Einzelbildsichtung läuft; kein behaupteter Gesamt-Grafikpass. |
| Android-Vorprüfung | [Run 46299102265](https://github.com/Ullmann27/lumo-lernen/actions/runs/46299102265), Source `8505ad23103e44896a3db0d34f7039f70e96c848` | 81 Host-/UI-/Speichertests und 151 native Export-/SDK-Verträge PASS. Kein neues Kart-PCK/APK und keine Gerätefahrt. |

## Vollständige Fahrten des bestehenden Katalogs

Die Zahlen stammen aus dem unveränderten 4ce-Originalbericht, nicht aus dem älteren eeec-Bericht. Der Produktionscontroller erhält deterministische Eingaben. Zeitangaben sind simulierte Rennsekunden, keine Renderleistung oder menschlichen Fahrzeiten.

| Strecken-ID | Zeit für 2 Runden [s] | Checkpoints | Rücksetzungen | Wandkontakte | KI-Flugrettungen |
| --- | ---: | ---: | ---: | ---: | ---: |
| `sonnenhafen` | 77.050 | 16 | 0 | 0 | 0 |
| `zauberwald` | 82.283 | 16 | 0 | 0 | 0 |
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

Der [Streckenkatalog](TRACK_CATALOG.md) enthält individuelle Themen, tatsächlich überarbeitete Bereiche und verbleibende Aufgaben. Eine automatische vollständige Runde belegt nicht die Ausgewogenheit jeder bewusst falschen Entscheidung. Die neue Schneespur-/Eisentscheidung, Themen-Tore, Wind-/Zug-/Gezeitenereignisse benötigen ihre eigenen Erfolgs-/Fehlversuche und die entsprechende Bildbewertung.

## Neues Apex-r3-Video und Abschnittszeiten

Das 4ce-Apex-Rennen hat **9.054 Produktionsschritte**, 7.151,6321274 m tatsächlichen dreidimensionalen Weg ohne Rettungsversetzungen und zwei abgeschlossene Runden. Die neue Küsten-S-Linie ist in diesem Video enthalten. Die Aufnahme verwendet die unveränderte Produktions-Rennkamera.

| Aktuelle Datei | Bytes / SHA256 | Tatsächliche Medienparameter |
| --- | --- | --- |
| Apex r3, `apex_lagune.mp4`, Quelle 4ce | 138.303.579 Bytes; `483fa4eca8213986f6c7cf8f40e945966e15e65ecf50b0f8e20945a34a1020e9` | 2.263 Frames, H.264, 1280×720, 15 Bilder pro simulierter Sekunde, 150,866667 s, **ohne Ton**. |
| Apex-Originalbericht | 56.056 Bytes; `88ee5bd8e3e39e265cf4cdd4f95801bd81ee4d510b356d4878e54bebfd7483f9` | Unverändertes JSON mit vollständigen Renn-/Gegner-/Abschnittsdaten. |
| Apex-Encodingbericht | 348.047 Bytes; `a66e4903041ff74bc551efaa6bf468c6079fba8233e104cb58fa3b4603213a0f` | [Originalframe- und Encoderprüfungen](evidence/apex_video_encoding_4ce5a11c.json). |

Der ursprüngliche ZIP-Digest des 4ce-Apex-Artefakts ist `cac66f1cb525f507239ba533024cc26af77315f0596f67ff85406ebad08ea23a`. Das vollständig geprüfte MP4 wurde dauerhaft bereitgestellt. Die fehlgeschlagene spätere lokale Metadatenmarkierung während des Executor-Ausfalls ändert dessen bereits bestätigte Speicherung nicht.

Der passive Abschnittsbeobachter liest ausschließlich tatsächliche Fortschritte und die Spieluhr. Er setzt keine Position und verändert keine Steuerung. Er erfasst beide Runden einschließlich mehrerer Grenzübertritte in einem schnellen Schritt; eine Rücksetzung kennzeichnet einen Durchgang als unterbrochen.

| Apex-Abschnitt | Runde 1 [s] | Runde 2 [s] |
| --- | ---: | ---: |
| Start / erste Haarnadel | 5,887 | 4,878 |
| Doppelkehre | 8,661 | 8,255 |
| Küsten-S | 4,647 | 4,624 |
| Brückenkurve | 7,684 | 7,662 |
| Wasserfenster | 3,256 | 3,391 |
| Haibucht | 5,034 | 4,846 |
| Hafen | 13,958 | 14,394 |
| Wasserfall-Tunnel | 12,050 | 12,146 |
| Stadion | 11,716 | 11,727 |
| Zielpassage | 3,039 | 3,039 |

Alle 20 Abschnittsdurchgänge sind vollständig, ohne Unterbrechung. Der Mine-r2-Hitchlauf zeigte dagegen für die Heimkehr **41,82576 / 41,79722 s**; das sind rund 40 % der jeweiligen Runde. Dieser konkrete Rhythmusbefund begründet den getrennten Mine-r3-Entwurf. Dessen neue Geometrie und Fahrzeiten sind noch nicht als Produktabnahme übernommen.

Der aktuelle normale 4ce-Minebericht wurde nach dem Executor-Ausfall über einen ausschließlich lesenden Originaldatei-Relay übertragen: 44.547 Bytes, SHA256 `71f07338ddbeba5bee624fc9974e9241199e74f33f2608f90082b8e5fcab77d8`. ZIP-Digest `692bd7a2cec0e7f34e6be25f25bda105e876a30d18ae82563824ac8ea9737d32`, Quellrun/Attempt/Commit und jeder Byteblock wurden geprüft. Die normale Fahrt erfasste 13.749,5813499 m tatsächlichen Weg; ihre Heimkehr dauerte 41,8929274 / 41,7939552 s. Diese gewöhnlichen 60-Hz-Zeiten bleiben von den daneben dokumentierten 100-ms-Fahrten getrennt. Das neue Mine-MP4 wird ohne tatsächlich gelesenen Dateihash noch nicht als erneut ausgelieferte Datei angegeben.

## Historische r2-Videos bleiben eigene Belege

Die bereits bereitgestellten eeec-Videos gehören weiter zum exakten Source `eeecdc98c296a49179db259e8b8ec3f3ed176db4`, [Run 46299415541](https://github.com/Ullmann27/lumo-godot/actions/runs/46299415541).

| Historische Datei | Bytes / SHA256 | Rennzeit / Videobildfolge |
| --- | --- | --- |
| Apex r2 | 128.057.770; `884a1f891a4ad19e9a98b6aae2a6c956bb78bfea2edc177224fe25b0a64bc8f2` | 151,850 s Rennzeit; 2.277 Frames / 151,8 s Video. Die spätere echte Küsten-S-Linie fehlt hier noch. |
| Mine r2 | 125.700.056; `d2faf821c4478f784b03f2b6631b016d69b070627a52adebb0112259d507e292` | 205,300 s Rennzeit; 3.079 Frames / 205,2667 s Video; zwei vollständige Loops. |

Beide sind H.264, 1280×720, 15 simulierte Bilder/s und **ohne Audiospur**. Die [historische Originalprovenienz](evidence/fullrace_media_eeecdc98.json) bleibt unverändert. Das neue Apex-r3-Video wird nicht mit einem älteren r2-Video oder einem noch ungeprüften Mine-r3-Kandidaten vermischt.

## Faktor fünf: tatsächliche Weg-/Zeitfenster

Der Messvertrag `qualified_world_path_250ms_v2` summiert echte dreidimensionale Positionswege in vollständigen 250-ms-Fenstern und dividiert durch die tatsächlich aufsummierte Simulationszeit. Vor einem gültigen Fenster liegen mindestens 250 ms qualifizierte stabile Fahrt. Die normale Referenz verwendet dasselbe Kart/Profil und schließt Boost, Aufhol-/Item-/Sondertempo, Kontakt, Drift, Bremsen, Landungsübergang, Flug und Rettungsversetzung aus.

| Version und Messsituation | Normale Referenz [m/s] | Höchstfenster [m/s] | Tatsächlicher Quotient |
| --- | ---: | ---: | ---: |
| eeec r2, normale 60-Hz-Schritte | 47,9714224338532 | 239,748215913772 | 4,99772997651584 |
| eeec r2, wiederkehrende 100-ms-Schritte | 47,9702179431915 | 239,721363425255 | 4,99729569102946 |
| 4ce r2, normale 60-Hz-Schritte | 47,9714224338532 | 239,748215913772 | 4,99772997651584 |
| 4ce r2, wiederkehrende 100-ms-Schritte | 47,9702179431915 | 239,721363425255 | 4,99729569102946 |

Im aktuellen Hitchbericht sind die beiden konkreten gleich langen Fenster **11,9925544857979 m / 0,25 s** und **59,9303408563137 m / 0,25 s**. Der strikte Bereich bleibt **4,97 bis 5,03**.

Der frühere unqualifizierte Normalpeak von 49,8446559906006 m/s enthielt den tatsächlichen Gameplayfaktor 1,06351496729029. Er war keine unveränderte normale Referenz. Der rohe Momentanpunkt bleibt mit Zeitdelta, Bewegung und Multiplikatoren als Diagnose erhalten. Die Messkorrektur änderte keine Fahrzeugbewegung und kappte keinen Messwert. 29 konkrete Messregressionen und die tatsächlichen Fahrten bestanden. Dies ist ein Nachweis für das verwendete Comet-/Flott-Profil, keine pauschale Abnahme aller Fahrzeugkonfigurationen. Der frühere 699-FAIL bleibt historisch FAIL.

## Herausforderungen: belegte Zustände und Grenzen

Die 21 aktuellen Fälle umfassen fünf Präzisionsanfahrten nach Tempo/Spur, drei zusätzliche echte Anfahrtrichtungen, zwei Loopzustände, drei Wasserzustände, Driftladen/-lösen, zwei Haizustände, fünf Gegneranfahrten je neuer Welt und drei Hafenfälle. Gegenüber den 16 eeec-Fällen sind Wasser-Nachphase, echte Driftfahrt und die drei Anfahrtrichtungen neu.

Die beiden geeigneten Richtungsvarianten −3°/+3° übernehmen tatsächlich laterale Startgeschwindigkeiten von etwa ±2,13344 m/s. Beide landen im Ziel ohne Rücksetzung; die Prognoseabweichung beträgt rund 0,000294 m. Die 12°-Variante verfehlt die Öffnung seitlich, hat etwa −11,67546 m laterale Abweichung und löst genau eine Rücksetzung aus; Prognoseabweichung rund 0,000391 m. Das sind tatsächliche Produktionsflüge nach der Anfahrt, keine während des Flugs gesetzten Posen.

Die Wasser-Nachphase zeigt sichtbare Nässe ohne aktiven Strahl und ohne Jet-Treffer; der Grip wechselt von 0,74 auf 1,0. Der echte Küsten-Drift wird über die S-Bögen geladen und per realem Driftknopf gelöst. Der vorausgehende gezielte Originalnachweis maß Ladung 1,3300443976, Schub 0→1 und keine Wandkontakte/Rücksetzungen; der 4ce-Zustandslauf bestätigt die kombinierte aktuelle Fassung.

Hai-Erfolg und Fehlversuch verwenden dieselbe Passage. Die tatsächliche Kontakt-/Rettungslogik bleibt unverändert; die neue Halteanimation hält das Kart vor der sichtbaren Maulöffnung. Die konkrete Verdeckungskorrektur wurde im getrennten [Bay-Nachweis](evidence/bay_runtime_9e964b3.json) aus echten Bildern geprüft: Erfolg ohne Rücksetzung, Fehlversuch genau ein Kontakt bei 3,288333 s und eine sichere Rücksetzung bei 4,005 s. Die Feuer-Naht ist im tatsächlichen Bild beseitigt. Diese Teilfreigabe ist kein pauschaler Grafikpass der Haibucht oder des ganzen Kurses.

Die Hafenprobe misst bei gleicher 40-m/s-Anfahrt 6,383333 s innen und 6,783333 s außen ohne Wandkontakt/Rücksetzung. Der bewusst verspätete Spurwechsel trifft die echte Insel. Der konkrete 0,4-s-Vorteil ist kein allgemeiner Balancebeleg für alle Fahrniveaus. Alle fünf Gegner werden an den beiden neuen Lücken mit realer Absprungvorbereitung, Flug und gültiger Landung geprüft; keine unsichtbare Brücke ersetzt ihren Flug.

## Bestätigte Integrationskorrekturen auf 0eb

Der [gezielte Integrationslauf](https://github.com/Ullmann27/lumo-godot/actions/runs/46309284975) hat nach vollständigem Import diese bestehenden Pflichten tatsächlich erfüllt:

- Materialbatch ohne Kurve darf keinen Streckendekopass starten; der spätere echte Weltbau bleibt aktiv.
- Alle 14 importierten Nahhüllen behalten Originalmaterial, Originaltextur, UV-Transformationen und relevante PBR-Parameter. Nur der tatsächlich unterstützte eigene Paint-Shader ist zusätzlich zum StandardMaterial erlaubt; Materialidentität bei high/low/high bleibt verpflichtend.
- Der Elternknoten besitzt die ShaderMaterial-Ressourcen bis zum tatsächlichen Fahrzeugabbau. Der konkrete Null-Material-Teardownfehler wird nicht durch eine ignorierte Fehlerzeile verborgen.
- Die zwei neuen Strecken bestehen den gewöhnlichen Eingabepilot-Test mit Finish, 16 Checkpoints und 0 Rücksetzungen; der 300-s-Rahmen berücksichtigt die zuvor gemessene 205-s-Minefahrt. Die 18 alten Testpiloten sind unverändert. Die eigenen Testrennen von 152,03 / 206,72 s haben einen anderen Seed und ersetzen keine 4ce-Videolaufzeit.
- Der echte Pickup-Verbrauch blendet sein Objekt sofort aus. Ein Null-Delta-Aufruf gleicht nur Grafik ab und bewegt keine Physik, Ereignisse oder Timer. Der unveränderte Kontinuitäts-/Speicher-/Belohnungstest besteht, einschließlich 104 Runden- und 10 Übergabechecks.
- Der bestehende Videoprofiltest prüft das deklarierte finale Material-/Lichtprofil jedes Kurses; Kamera, Boost-FOV, Framing und Reduced-Motion-Anforderungen bleiben erhalten.

Die [gezielte Laufbeschreibung](TARGETED_GATE_REVIEW.md) und der [quellenklare Ergebnisindex](evidence/integration_gate_summary_0eb7ebda.json) nennen den Originaljob und seine Grenzen. Kein ursprüngliches verpflichtendes PR-Gate wird durch die Diagnose ersetzt.

## Grafik, Leistung, Android und noch offene Abnahme

Die aktuellen Rendernachweise verwenden Godot 4.6.3-stable.official (`7d41c59c4`), Linux/X11, tatsächlich `gl_compatibility`/OpenGL3 und llvmpipe LLVM 20.1.2, Profil high, **1280×720**. `forward_plus` ist nur die Projektvoreinstellung. Manuell fortgeschrittene CPU-Schrittzeiten sind keine Renderbildzeiten, 15-fps-Videowiedergabe ist keine Geräteframerate und eine headless Fahrt ist kein Bildnachweis.

Die aktuelle 72-Bilder-Katalogserie wird über unveränderte Original-PNGs mit SHA-/Frameprüfung gesichtet. Die [ältere vollständige 699-Start-/Zielsichtung](LEGACY_VISUAL_REVIEW_69911.md) und die [echte eeec-Referenzsichtung](REFERENCE_VISUAL_REVIEW_EEECDC98.md) bleiben historische Vergleichsquellen. Es gibt weiterhin deutliche Form-, Material-, räumliche und visuelle Lesbarkeitsmängel; kein Bericht behauptet die gewünschte Referenzqualität schon als erreicht.

Der eigene Flutter-Zweig hat unter `f45ed26c74d4d450b7e81dac15625f6e94750af3` zusätzlich einen expliziten GLB-/LOD-Paketvertrag. 16 Python-Vertragsproben und der tatsächliche isolierte 997-Comet-Dateisatz bestanden diesen statischen Paketcheck. Die vollständige Flotte, tatsächliche Engine-Topologie, LOD-Formqualität und Fahrzeugbilder bleiben gesondert offen. Der Godot-Pin `a67345d72a5c055d56fa4447c964a02deddc564e` und Paketstand `0.15.21+2104` wurden dadurch noch nicht verändert. Der früher tatsächlich geprüfte Flutter-Source `8505ad23103e44896a3db0d34f7039f70e96c848` hatte 0 Analysefehler, 5 Warnungen und 306 Hinweise; dies ist keine Warnungsfreiheit.

[BUILD.md](BUILD.md) nennt Start-/Exportanweisungen, genaue Engine-/AAR-/SDK-Parameter, vorhandene Gerätemesspfade und deren Grenzen. Noch erforderlich sind:

- tatsächliche grafische Referenzabnahme aus normaler Rennkamera und gezielte Erfolgs-/Fehlerbilder aller eigenständigen Bestandsmechaniken;
- kollisionsfreie Sitz-/Hand-/Fuß-/Schweifbewegung sowie kohärente geprüfte LODs für alle verwendeten Fahrzeugvarianten;
- vollständige verpflichtende PR-Gates auf dem Konsolidierungscommit, anschließend neuer ausdrücklich gepinnter, signierter ARM64-Build und installierte Android-Prüfung;
- tatsächliche Fold7-Framezeiten, Speicher-/Thermalverlauf, Touchbedienung und längere Rennsitzungen.

Es liegen keine neue native 4K-Abnahme, keine gemessene Fold7-60-fps-Aussage und keine hörbare Audioabnahme der stummen Rennvideos vor. Die vorhandene stationäre 30-Frame-Desktopprobe und Flutter-HWUI-Daten werden nicht als fahrende native Godot-Leistung ausgegeben.
