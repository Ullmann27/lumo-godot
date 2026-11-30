# Apex-r3-/Darstellungskandidat: tatsächliches Ergebnis 4ce

Dieser Quellstand baut auf dem tatsächlich geprüften Produktcode `eeecdc98c296a49179db259e8b8ec3f3ed176db4` und dessen Dokumentationscommit `f25e8618e2ed5c3f1737eb112a6a54511012e92b` auf. Er wird auf dem eigenen QA-Zweig geprüft. Die hier aufgeführten Änderungen erben keine alte Ganzrunden-, Grafik- oder Gerätefreigabe.

## Enthaltene Änderungen

- Apex allein erhält Kursrevision r3: reale wechselnde Küsten-S-Linie, geschlossene Route und passende vorhandene Kurs-/Record-/Resumeverträge. Mine bleibt r2.
- Tatsächliche Wasser-Nachphase mit gemeinsamer Spur-/Gripdarstellung, lesbare Signaltafeln und neue einzelne Wasserstränge statt der im Originalbild beanstandeten Lichtkegelform. Zustand, Zeitquelle und Kollisions-/Gripgrenzen bleiben beim bestehenden Owner.
- Bay-Trefferkamera und Postkontakt-Animation zeigen Kart und Lumo vor dem sichtbaren Haimaul; der echte Kontakt, die vorhandene Haltezeit und sichere Rücksetzung bleiben unverändert. Der Ring-Shader berechnet seinen Winkel im Fragment, um die beobachtete Naht zu beseitigen.
- Nah- und Fern-LOD behalten sichtbare Drift-Rückmeldung. Entfernte Karts verwenden den vorhandenen reduzierten Partikelpfad; Flug und Treffer unterdrücken die Reifenfunken weiterhin.
- Ref-Küstenform, tatsächliche wiederverwendete Architektur-GLBs, Palmblatt-/Steinmaterialien; gezielte Winter-/Wald-/Labor-/Kristall-/Galaxy-/Wüstenkorrekturen. Legacy-Signalobjekte bleiben von den dekorativen Kunstbatches getrennt.
- Pro Legacy-Strecke zwei zusätzliche Erstpassageaufnahmen aus der vorhandenen Rennkamera, ausgewählt aus tatsächlich aufgebauten Weltmetadaten. Der echte 18-Welten-Survey prüft Zielanker, Materialabschluss und getrennte Kunstbatches vor den Rennen.
- Reiner Abschnittszeit-Beobachter für tatsächliche Vorher-/Nachher-Fortschritte und Rennzeit, einschließlich schneller Grenzüberquerungen, Rundenwechsel und als unvollständig markierter Rücksetzungen.
- Drei zusätzliche Präzisionssprung-Anfahrten mit tatsächlichen Richtungswinkeln. Die Produktionsflugbahn wird nicht nachträglich gestellt. Prognosefehler und laterale Startgeschwindigkeit werden gemessen.

## Prüfungen und Grenzen

Der normale Qualitätsworkflow verwendet weiterhin exakt Godot 4.6.3. Er führt 21 konkrete Quellen-/Weltprüfungen, den wiederholten Mine-Hitchlauf, beide vollständigen Referenzrennen, alle 18 Bestandsrennen und die echten Erfolgs-/Fehlerzustände aus. Der unveränderte Fahrzeug-LOD-Regressionsvertrag wurde zusätzlich aufgenommen, weil das vorherige PR-Gate eine tatsächliche entfernte Drift-Feedbackregression gefunden hat. Neue Fälle bleiben hart fehlschlagend.

Das alte Rail-Importbudget von 180 s wurde im PR-Lauf bei noch laufendem vollständigem Assetimport überschritten (Exit 124). Nur dieses Importbudget wird auf 900 s und das gesamte Jobbudget auf 30 min erweitert. Sämtliche Rail-, Physik- und Bildassertionen sowie deren Fehlerauswertung bleiben unverändert. Dieser Infrastrukturfehler wird nicht als bestandene Spielprüfung umgedeutet.

Die R02-Sitz-/Pedal-/Hüllen-/LOD-Kandidaten sind **nicht** in diesen Produktstand übernommen. Der Serienflotten-BVH-Status bleibt offen/fehlgeschlagen, solange kein eigener tatsächlicher Nachweis ihn ersetzt. Der weitere Mine-Außenlandschaftspass ist ein nachfolgender eigener Kandidat.

Der tatsächliche Run 46306611283 auf 4ce5a11c ist inzwischen abgeschlossen. Vollimport und 21 Quellen-/Weltverträge,21 gezielte Zustände, beide neuen Vollrennen und alle 18 Bestandsrennen sind bestanden; die unveränderte Serienflotte ist im eigenen BVH-Job weiterhin fehlgeschlagen. Die aktuellen Originalberichte und Grenzen stehen in [CURRENT_ACCEPTANCE.md](CURRENT_ACCEPTANCE.md). Neue Shader wurden im echten Renderer geladen; ihre bloße Kompilierung ergibt keine grafische Referenzfreigabe. Die konkret bestandenen Vorläufe stehen als unveränderte Originale in [Wasser/Drift47754d83](evidence/water_drift_runtime_47754d83.json) und [Bay9e964b3](evidence/bay_runtime_9e964b3.json). Sie geben ausschließlich ihren jeweiligen Quellstand und Umfang frei.

Die gelieferten r2-Videos und das neue tatsächlich gefahrene 4ce-Apex-r3-Video sind ohne Ton. Keine dieser automatischen Software-Renderproben belegt reale Fold7-FPS, Audioqualität oder menschlichen Spielspaß.
