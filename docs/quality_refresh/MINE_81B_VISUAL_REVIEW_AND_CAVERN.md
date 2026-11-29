# Tiefenrausch: tatsächliche Bildsichtung 81b und Höhlenkandidat

**Grafische Abnahme offen.** Zwölf unveränderte Originalbilder des [Mine-Laufs 46313698864](https://github.com/Ullmann27/lumo-godot/actions/runs/46313698864) wurden tatsächlich betrachtet. Quelle ist `81b2e07b358907cdc49e6b7c10e982d9545bcc76`, Artefakt `15331602917`, Originalarchiv-SHA256 `275d0f0eeba8e3581fc97a44a84356a06012da08b3828ecf94438d1a3ba7f863`. Das erfolgreiche Rennen ist ein technischer Fahrbeleg und keine Freigabe dieser Gestaltung.

Die Bilder stammen aus Godot 4.6.3, Compatibility, Profil High, 1280 × 720. Die folgenden Draw-Call-/Primitivzahlen sind ursprüngliche Szenenzähler des Software-Renderlaufs, keine gemessenen Bildzeiten und keine Fold7-Leistung. Vollständige Originalmetadaten und individuelle SHA256 stehen im [Bildindex](evidence/mine_visual_review_81b.json).

## Tatsächlich betrachtete Ansichten

| Originalmotiv | Streckenmeter / Simulationszeit | Draw Calls / Primitive | Sichtbefund und nächster eigener Schritt |
|---|---:|---:|---|
| `tiefenrausch_entry` | 56.29 m / 2.000 s | 513 / 560001 | Der Bergwerkseingang ist durch Balken und dunkle Einfahrt erkennbar, wirkt jedoch räumlich vom glatten Bergkörper getrennt. Links liegt eine einfache grüne Fläche, rechts ein weitgehend leerer Horizont; ein dünner äußerer Bogen fällt als Konstruktionsrest auf. **Nächster Schritt:** Portal und tatsächlich vorhandenen Berghang zusammenführen; Fahrkorridor als echte Öffnung in einem gemeinsamen Felskörper erhalten. |
| `tiefenrausch_spiral` | 439.96 m / 10.000 s | 757 / 700838 | Die Kurve und Fahrbahnkanten sind klar. Kristalle sind sehr groß und hellcyan; Felsen und kleine Bergwerkshäuser bestehen aus einfachen, flächigen Formen. Die dunkle Wand besitzt wenig räumliche Gliederung. **Nächster Schritt:** Begrenzte größere Felsformen und glaubwürdige Bergwerksstützen; vorhandene dekorative Kristalle in Größe und Material überprüfen, Warnfarben erhalten. |
| `tiefenrausch_precision` | 1323.11 m / 30.000 s | 849 / 780869 | Rampe, Tunnelziel und Fahrbahn sind erkennbar. Hinter dem Portal bleibt ein großer hellblauer Hintergrundbereich; Wand und Rampenmaterial zeigen starke flächige Wiederholung. **Nächster Schritt:** Echten Höhlenabschluss prüfen; Zielöffnung und Flugraum freihalten. Erst danach den nahen Gesteins- und Rampenmaßstab in der Rennkamera beurteilen. |
| `tiefenrausch_speed` | 1499.98 m / 34.000 s | 657 / 616380 | Ein großer blauer Horizont liegt zwischen der vorderen Galerie und dem entfernten Fels. Die offenen Deckenränder widersprechen einer unterirdischen Fahrt. **Nächster Schritt:** Begrenzte echte Felsabschlüsse innerhalb der Sichtweite, mit ausgeschnittenem Fahrkorridor; keine Nebelmaske. |
| `reference_H04_race_camera` | 1562.07 m / 0.600 s | 499 / 643481 | Der normale Kamerawinkel zeigt denselben offenen blauen Hintergrund. Einzelne Hütten und leuchtende Kristalle ersetzen keine zusammenhängende Höhle. **Nächster Schritt:** Den neuen Abschluss aus dieser festen Vergleichskamera und zusätzlich bei tatsächlicher Durchfahrt prüfen. |
| `reference_H05_race_camera` | 2445.75 m / 0.600 s | 377 / 487071 | Die Loopeinfahrt liegt vor einem deutlich sichtbaren blauen Horizont. Die Loopform ist vorhanden, der Raum wirkt jedoch nicht als Bergwerk. **Nächster Schritt:** Räumlich begrenzte hintere Felsrippen und Fahröffnungen. Sämtliche 39 bestehenden Loopblickprüfungen beibehalten. |
| `tiefenrausch_loop` | 2606.18 m / 42.000 s | 359 / 591585 | Im tatsächlich gefahrenen Überkopfzustand füllt der neue Boden den Hintergrund. Die Fahrbahn ist lesbar. Dieser bessere Einzelblick behebt die offenen Ein- und Ausfahrtsansichten nicht. **Nächster Schritt:** Den Boden erhalten; alle Loophaltungen und Übergänge zusammen beurteilen. Fahrzeughelligkeit liegt bei Root/Driver. |
| `tiefenrausch_runout` | 3177.60 m / 46.000 s | 623 / 491271 | Links erscheint erneut eine große hellblaue Öffnung; die rechte Wand endet als große glatte Fläche. Geschwindigkeitsstreifen dominieren den Bildrand. **Nächster Schritt:** Den Auslauf in denselben echten Felsabschluss einbeziehen. VFX separat durch Root prüfen. |
| `mine_daylight_reveal` | 4181.90 m / 59.150 s | 861 / 750606 | Die neue Talstaffelung ist vorhanden, aber große Bergflächen bleiben glatt. Sehr dünne Nadelbaumformen und helle kleine Blattflächen wirken unruhig; der Himmel ist weitgehend leer. **Nächster Schritt:** Wenige klarere nahe Vegetationsformen und stimmigere Felsstaffelung; konkrete Materialien/LOD anhand Szeneninventar prüfen. |
| `mine_return_hamlet` | 4498.06 m / 65.433 s | 1027 / 960673 | Ein texturiertes Haus steht sichtbar fahrnah und stärkt den Ort. Sein großer glatter Fundamentblock dominiert jedoch die Basis; weitere Gebäude liegen weiter entfernt. **Nächster Schritt:** Fundament an den realen Hang anschließen und in wenige konstruktive Stufen auflösen; vorhandene Hausressourcen erhalten. |
| `mine_valley_viaduct` | 4731.41 m / 70.183 s | 665 / 606756 | Die Kurve ist klar, ein Haus führt den Blick. Der große glatte Geländeschnitt dominiert; der Viadukt ist aus diesem Anfahrtsbild als eigenes Bauwerk kaum erkennbar. **Nächster Schritt:** Brückenauflager und Talstaffelung aus tatsächlicher Anfahrt sichtbar machen, ohne zusätzliche entfernte Objektmengen. |
| `mine_home_ridge` | 5058.32 m / 76.717 s | 667 / 607312 | Ein größeres texturiertes Haus ist links gut sichtbar. Glatter Sockel, runde Hintergrundberge und leerer Horizont schwächen die räumliche Tiefe. **Nächster Schritt:** Sockel/Hang-Verbindung und wenige getrennte Bergsilhouetten verbessern; Abschlusssicht auf die Startanlage im Rennen prüfen. |

## Belegte Ursache des blauen Höhlenhintergrunds

Eine untere Bodenfläche allein genügte nicht. Die ursprüngliche große Hülle lag für viele Blickrichtungen hinter der tatsächlichen Kamera-Sichtweite: High 450 m, Medium 340 m, Low 260 m. Die sechs aufgezeichneten Kameras wurden mit jeweils 527 Strahlen aus ihren Originaltransformationen untersucht. Die Untersuchung verwendet die tatsächlichen Kurs-/Rahmenfunktionen sowie den originalen Straßen- und Rampenbau in einem kleinen Geometrie-Harness; sie baut ausdrücklich noch nicht die gesamte Produktionswelt.

Rampen und Asphalt müssen bei der Prüfung berücksichtigt werden. Vier zunächst als Restöffnung gemeldete Strahlen der Präzisionsanfahrt trafen die ansteigende Rampe, bevor der ferne Fels sichtbar werden könnte. Eine probeweise kleinere Öffnung wurde verworfen, weil sie diese Ursache nicht betraf. Das sichtbare Ergebnis wird nicht aus der reinen Hüllenstatistik abgeleitet.

## Enger Kandidat auf dem gefahrenen Environment

Basis bleibt `aba27cf06ef953889b86855bc922bafe476f62fc`. Neuer Environment-Blob: `cc65b0fee636b5631574ebe2014a3a77b2764f7d`; neuer Helper: `714bd47d43b89f86b07d97be9c870d2e186d7759`. Die getrennten See-/Siedlungs-/Legacy-Kandidaten sind nicht enthalten.

Der normale Stollen wird enger gefasst; die aus der tatsächlichen Loopbahn berechnete große Loopkammer bleibt erhalten. Zwei Endflächen und drei zwölf Meter starke Felsrippen begrenzen den Raum. Reale dreidimensionale Straßen- und Loopkorridore werden aus diesen Felsen ausgeschnitten. Render- und Kollisionsflächen werden in dasselbe bereits vorhandene Hüllenmesh geschrieben. Die Hüttenplattformen und Dächer werden innerhalb der lokalen Hüllengröße platziert; die vorhandenen Stützpfosten reichen auf das bestehende Bergwerksniveau. Es entstehen keine zusätzlichen Mesh-Nodes oder dynamischen Lichter.

Die Polygonzerlegung prüft zuerst, ob ein Polygon überhaupt in das abzuziehende Volumen eintreten kann. Dadurch entfallen unnötige Schnitte in fern liegenden Felsflächen. Die vollständige untersuchte Felsgeometrie umfasst 10.547 statt 6.790 Dreiecke, also 3.757 zusätzliche Dreiecke. Der verworfene unoptimierte Entwurf erzeugte rund 180.000 unnötige zusätzliche Dreiecke.

## Lokaler geometrischer Befund, noch keine neue Aufnahme

| Originalkamerapose | Alte Strahlen hinter High-Far | Neuer Low / Medium / High-Befund |
|---|---:|---:|
| `tiefenrausch_speed` | 105 | 16 / 7 / 0 |
| `reference_H04_race_camera` | 92 | 19 / 7 / 0 |
| `reference_H05_race_camera` | 115 | 2 / 0 / 0 |
| `tiefenrausch_loop` | 3 | 0 / 0 / 0 |
| `tiefenrausch_precision` | 28 | 7 / 4 / 0 |
| `tiefenrausch_runout` | 70 | 11 / 5 / 0 |

High ergibt in dieser begrenzten Geometrieprobe **0 von 3.162** hinter dem Farclip liegende Ersttreffer, zuvor 413. Die 39 vorhandenen Loopblickachsen bleiben im Komponentenmodell frei. Zusätzlich wurden 19 nahe Höhlenhütten mit jeweils acht vollständigen Umrissecken gegen die Felsflächen geprüft; es wurde keine Verdeckung dieser Eckstrahlen gefunden. Die originale 4.6.3-Ausgabe und alle reproduzierbaren Harnessquellen stehen im [Komponentenbeleg](evidence/cavern_enclosure_component_81b.json). Das ist kein ausgeführter vollständiger World-Vertrag und keine neue grafische Abnahme.

### Verbleibendes Risiko in Low und Medium

Es bleiben **55 Low- und 23 Medium-Strahlen** über die sechs Posen außerhalb der jeweiligen Sichtweite. Die früher genannten 54/18 waren eine Zwischenmessung über vier Posen und ausschließlich Felsflächen; beide Messungen werden im Beleg ausdrücklich getrennt. Diese Anzahlen sind keine Prozentangabe sichtbarer Bildfläche und keine Leistungszahl.

Die Reststrahlen konzentrieren sich auf den weiten Beschleunigungsbogen, den Blick durch die Sprunggalerie und den Auslauf. Der nächste begrenzte Geometrieschritt ist eine örtliche Felsrippe beziehungsweise kurze gekrümmte Galerie im Beschleunigungsbogen, etwa aus dem gemeinsamen Anker `speed_zone.full_start` abgeleitet. Deren Öffnung muss aus denselben 3D-Fahrkorridoren ausgeschnitten werden. Vor einer Übernahme sind freie Straßenränder, tatsächliche Sprung-/Kamerahöhen, Beschilderung und die 39 Loopblicke erneut zu prüfen. Eine globale Erhöhung der Sichtweite, zusätzliche Fernobjekte oder eine Nebelmaske lösen diesen Befund nicht fachgerecht.

## Noch notwendige Prüfungen

Der neue `kart_reference_cavern_enclosure_regression.gd` baut die tatsächliche Produktionswelt einmal und liest die echten aktuellen Profil-Sichtweiten aus `LumoQuality`. Er prüft das identische Hüllenmesh für Darstellung/Kollision, den begrenzten Geometrieumfang und die sechs originalen Kameraposen einschließlich echter Asphalt-, Rampen- und Loopdeck-Verdeckung. Dieser neue World-Test ist zum Zeitpunkt dieser Akte **noch nicht ausgeführt**. Der bisherige tatsächliche World-/Intrusionsvertrag und die 39 Loopblicke bleiben ebenfalls verpflichtend.

Anschließend sind neue normale Rennaufnahmen von Präzisionsanfahrt, H04, Loopeinfahrt/-scheitel und Auslauf erforderlich. Insbesondere muss bestätigt werden, dass die neue Hülle als zusammenhängendes Bergwerk wirkt, keine großen flachen Wandflächen vor den Fahrer stellt und das nächste Fahrziel frei lässt. Low und Medium sowie native Geräteleistung bleiben getrennt offen.
