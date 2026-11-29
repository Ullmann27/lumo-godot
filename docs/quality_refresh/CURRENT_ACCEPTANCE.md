# Aktueller Prüfstand LUMO Kart

Stand: 29.11.2026. Diese Übersicht trennt tatsächliche Laufzeitnachweise, einzelne Komponentenprüfungen und noch offene Abnahme. Der Gesamtauftrag ist weiterhin in Arbeit. Insbesondere die visuelle Qualität der vollständigen Strecken, alle Fahrzeugvarianten, der neue Android-Build und die Fold7-Messung sind noch nicht abgenommen.

## Versionsgebundene Ergebnisse

| Bereich | Exakter Stand und Originalbeleg | Ergebnis und Grenze |
| --- | --- | --- |
| Apex-Lagune | Godot `69911ff332d886dc16a2db44507a83fc419296c7`, [Run 46291671552](https://github.com/Ullmann27/lumo-godot/actions/runs/46291671552), [Original-JSON](evidence/apex_runtime_69911ff.json) | Automatisiertes vollständiges Zweirundenrennen bestanden. Original-Rennkamera und 1280×720-Aufnahmen vorhanden; keine visuelle Gesamtfreigabe. |
| Alle 18 bestehenden Strecken | Derselbe Stand/Run, [Original-JSON](evidence/legacy_runtime_69911ff.json) | Alle 18 Zweirundenrennen beendet, je 16 Checkpoints, keine Rücksetzung und kein Wandkontakt. Ein Testfahrer ersetzt keinen menschlichen Fahrspaßtest. |
| Tiefenrausch mit wiederkehrenden 100 ms-Schritten | Diagnosezweig `91fc5c5697309158212daceda85c8969fed6edc4`, [Run 46295047634](https://github.com/Ullmann27/lumo-godot/actions/runs/46295047634), [Original-JSON](evidence/tiefenrausch_hitches_91fc5c5.json) | Zwei Runden, 16 Checkpoints, zwei vollständige Loopings, keine Rücksetzung, kein Wandkontakt und gemessener Faktor 4,997295691. Headless: kein Bild-/Gerätebeleg. |
| Tiefenrausch ursprünglicher 69911-Renderlauf | [Run 46291671552](https://github.com/Ullmann27/lumo-godot/actions/runs/46291671552), Job 141436442581 | Fehlgeschlagen am alten Geschwindigkeitsquotienten. Dieser ursprüngliche FAIL wird durch den späteren Diagnoseerfolg nicht rückwirkend geändert. |
| Gezielte Hinderniszustände | Derselbe 69911-Run, Mechanics-Artefakt 15322732626 | Renderzustände einschließlich Hai-Treffer/Rettung, Präzisionssprung, Looping, Hafenrouten und fünf KI-Fahrern bestanden; der zugehörige Gesamtjob blieb wegen des alten Hitch-Geschwindigkeitsquotienten rot. |
| Lumo-/Fahrzeugabstand | Comet-Review `5d6fe47c37384b9d94e53a24055f66df329520f6`, [Run 46295614929](https://github.com/Ullmann27/lumo-godot/actions/runs/46295614929) | Aktueller vollständiger Engine-BVH-Test weiterhin FAIL. Echte Ansichten und Pose-Erfassung vorhanden. Unterarm–Lenkrad-Kontakte werden behoben; kein freigegebener Flottenstand. |
| Licht und neue Bay-/Funkengeometrie | Eigene minimale Komponenten-Rigzweige | Die Prüfungen untersuchen konkrete Bildmängel und Shader. Produkt-Hooks bleiben bis zur Bildprüfung ausstehend. Komponentenbilder geben keine vollständige Strecke frei. |

## Tatsächliche Rennen des bestehenden Katalogs

Alle folgenden Zahlen kommen aus demselben unveränderten Originalbericht, nicht aus älteren 40f-/609-Läufen. Der Produktionscontroller erhielt deterministische Eingaben; kein Positionsskript ersetzte die Rundendurchfahrt. Zeitangaben sind simulierte Rennsekunden, keine gemessene Renderleistung.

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

Die 18 ID-spezifischen Themen, Änderungen und verbleibenden Bildprüfungen stehen separat im [Streckenkatalog](TRACK_CATALOG.md). Erfolgreiche Rundendurchfahrt allein beweist weder gleichwertigen Spielspaß noch Referenzgrafik.

## Apex-Lagune: aktueller Fahrnachweis

Das Rennen dauerte 151.850 simulierte Sekunden über 9111 Produktionsschritte. Es erfasste 7151.926m tatsächlichen dreidimensionalen Weg ohne Rettungsversetzungen, 16 Checkpoints, 0 Rücksetzungen und 0 Wandkontakte. Alle fünf Gegner absolvierten je zwei räumlich erfasste Absprünge und zwei gültige Landungen ohne Flugrettung. Die zwei Spieler-Sprünge durch den Feuerring gelangen am selben Hindernis.

Das zugehörige Video enthält 2277 Originalbilder mit 15 Bildern je simulierter Sekunde, 1280×720, 151,8 s. Das ist eine deterministische Rennwiedergabe aus der normalen Kamera. Die 15 fps sind das Aufnahmeintervall, keine Behauptung zur Gerätebildrate. Aktuelle Bildsichtungen zeigen weiterhin deutliche Abweichungen gegenüber den Referenzmotiven; Grafikabnahme bleibt offen.

## Faktor fünf: Messmethode und konkrete Fehlerursache

Der aktuelle Messvertrag `qualified_world_path_250ms_v2` misst Zähler und Nenner nach derselben Methode: Summe der echten dreidimensionalen Positionswege in vollständigen 250 ms-Zeitfenstern geteilt durch die tatsächlich aufsummierten Simulationssekunden. Vor jedem gültigen Fenster liegen mindestens 250 ms qualifizierte stabile Fahrt. Die normale Referenz verwendet dasselbe Kart/Profil und schließt Boost, Aufhol-/Item-/Sondertempo, Kontakt, Drift, Bremsen, Landungsübergang, Flug und Rettungsversetzung aus. Die Fahrbewegung wurde für diese Messkorrektur nicht verändert; der Abnahmebereich bleibt 4,97 bis 5,03.

- Normale Referenz: 11.9925544857979m / 0.25s = 47.9702179431915m/s.
- Höchstfenster im dafür gebauten Abschnitt: 59.9303408563137m / 0.25s = 239.721363425255m/s.
- Quotient: 4.99729569102946; 7 vollständige normale und 28 vollständige Spitzenfenster.
- Wiederkehrende ungünstige Schritte: 0,1 s bei jedem 17. Physikschritt, 9597 Schritte, 206.983333 simulierte Sekunden,16 Checkpoints,2 vollständige Loopings,0 Rücksetzungen,0 Wandkontakte.

Der alte Nenner 49,8446559906006 m/s enthielt einen tatsächlichen spielbedingten Geschwindigkeitsfaktor 1,06351496729029. Der vollständige rohe Einzelmesspunkt bleibt im neuen Bericht erhalten. Er war deshalb keine unmodifizierte normale Referenzgeschwindigkeit. Die neue Methode kappt weder diesen Messwert noch die Fahrzeugbewegung; sie trennt qualifizierte Referenzfenster von solchen Übergangs-/Sonderzuständen.29 reine Messregressionen und der tatsächliche Zweirunden-Hitchlauf bestanden im Diagnosejob. Das belegt diesen Messvertrag und diesen Lauf, nicht jedes Fahrzeugprofil oder Zielgerät.

## Grafik- und Leistungsbedingungen

Die 69911-Rendernachweise entstanden unter Godot 4.6.3-stable.official (`7d41c59c4`), Linux/X11, tatsächlich `gl_compatibility`/OpenGL3 und llvmpipe LLVM 20.1.2, Grafikprofil high, 1280×720. Das Projektstandardfeld `forward_plus` beschreibt nur die Projektvoreinstellung; es wird nicht als tatsächlich verwendeter Renderer ausgegeben. Erfasste CPU-Schrittzeiten stammen aus manuell fortgeschrittener Produktionsphysik/Animation und sind ausdrücklich keine Bildzeiten des Renderers.

Der 91fc5c5-Hitchnachweis lief headless; `image_capture_available=false` und `device_performance_measured=false`. Es gibt keine neue native 4K-Abnahme, keine gemessene Fold7-60-fps-Aussage, keinen thermischen Langzeittest und keine Touch-Abnahme auf einem echten Fold7. Original-Renderzähler und Bildmaße sind in den Frame-Metadaten erhalten.

## Integration und noch ausstehende Schritte

Der eigene Flutter-Zweig `feature/apex-tiefenrausch-android-qa-20261129` ist auf `5464d2ed85b1ac918a2e453d29a64da25a2b0963` vorbereitet. Die sechs fehlenden Streckennamen im Freundeduell wurden ergänzt. Der bisherige Godot-Pin `a67345d72a5c055d56fa4447c964a02deddc564e` bleibt bis zu einem kohärenten geprüften Grafik-/Fahrzeugstand erhalten. Es wurde noch keine neue APK dieses Auftrags als fertig ausgegeben.

Offen bleiben die Bildprüfung und Integration des neuen Licht-/Küsten-/Hai-/Ring-/Funkenstands, kollisionsfreie aktuelle Armkinematik, kohärente Fahrzeug-LODs und die gesamte 24er-Flotte; danach konsolidierte vollständige Rennen/Videos, unveränderte verpflichtende PR-Gates, signierter ARM64-Build, echter Emulatorablauf und öffentlich verifizierter neuer APK-Link. Zielgerätemessungen bleiben gesondert ausstehend.

Die Haupt- und fremden Entwicklungszweige wurden nicht verändert. Der Draft-PR 234 liegt bewusst noch auf 40f370c; spätere Prüfzweige und Recovery-Commits sind getrennt. Historische Nachweise bleiben historische Ausgangsinformation.

## Provenienz der dauerhaft gesicherten Rohdaten

Die drei aktuellen Original-JSONs wurden unverändert aus ihren SHA256-geprüften Artefaktarchiven übernommen und vor dem Git-Checkpoint nochmals byteweise über Länge/SHA256 verifiziert. [Provenienzmanifest](evidence/current_runtime_provenance.json) nennt Quellcommit, Run, Artefakt-ID, Archivhash, Dateipfad und Dateihash. Die Berichte sind keine aus sichtbaren Logzeilen rekonstruierte Zusammenfassung.
