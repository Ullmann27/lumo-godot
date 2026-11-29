# Apex-Lagune und Tiefenrausch – räumlicher Entwurf und Quellenstatus

Stand: 29.11.2026. Zuständige Quellen sind `kart_reference_courses.gd` für den Kurs und `kart_reference_environment.gd` für seine sichtbare Geometrie. Die Meterwerte unten wurden mit **Godot 4.6.3.stable.official.7d41c59c4** aus diesen Dateien erzeugt. Die automatische Prüfung ist in [course_contract_r2.json](evidence/course_contract_r2.json) nachvollziehbar.

**Diese Datei ist keine spielerische oder grafische Abnahme.** Ein erfolgreicher Daten-/Geometrietest belegt weder eine gefahrene Runde noch Bildqualität, Android-Leistung oder Spaß. Laufzeitnachweise werden getrennt erfasst; historische Aufnahmen ersetzen sie nicht.

## 1. Tatsächlich vorliegende Bildvorlagen

Die zehn Anhänge wurden einzeln betrachtet. Sie zeigen acht unterschiedliche Motive. Zwei Varianten von 02 und zwei Varianten von 04 sind vorhanden. Dateinamen beziehen sich auf die Originalanhänge; die Bilder sind Gestaltungsvorgaben und werden nicht als vorgerenderte Spielansicht eingesetzt.

| Datei | Motiv | Eindruck tragende Elemente | Räumliche Übersetzung / Widerspruch |
|---|---|---|---|
| `75038.png` | 01 Start und Haarnadel | Naher Startbogen; Boxen und gestaffelte Zuschauer links; frühe enge Kehre; dunkler Asphalt, rotweiße Kerbs, Cyanführung; Türkiswasser, warme Klippen, heller Himmel | 110 m Anfahrt zur Kehre; Boxen als seitlicher Raum, kein Gebäude über der Fahrlinie; Bremshinweise vor dem Scheitel; Lumo bleibt in normaler Rennsicht sichtbar. |
| `75040.png` | 02 Doppelkehre A | Zwei Kurveninseln; Bremstafeln; sichtbare zweite Aufgabe; Motorsportanlage links; offene Meerseite rechts | Zusammenhängende Kurven mit unterschiedlichen Höhen und Radien; die perspektivisch scheinbar unmittelbar nebeneinanderliegenden Ebenen bekommen reale Fahrstrecke dazwischen. |
| `75042.png` | 02 Doppelkehre B | Terrassierte Steinwände; Blumenkaskaden; obere und untere Kurve gleichzeitig sichtbar; Lumo und Kart als klare dunkle Silhouette | Ergänzende Gestaltungsvariante derselben Doppelkehrenfamilie, keine zweite Kopie des gesamten Abschnitts. Abstände müssen Fahrbahn und Geländer tatsächlich aufnehmen. |
| `75039.png` | 04 Brücke A | Tragende Pfeiler; obere Fahrbahn über einer tieferen Strecke; Boxen als Orientierung; Ausblick auf den Leuchtturm | Die Brückenkurve erhält durchgehende Deckunterseite und Pfeiler. Anfahrt/Kuppe werden weich verbunden; Geländer zeichnen den kommenden Kurvenverlauf. |
| `75043.png` | 04 Brücke B | Klarer Außenradius; Hafenkran als Hintergrundziel; Cyanoberkante der Leitplanke; Meeresbucht unter dem Deck | Derselbe Brückenabschnitt, mit Hafen als nächstem räumlichen Ziel. Keine frei schwebende Straße und keine nur dekorative Überhöhung. |
| `75047.png` | 05 Wasserfenster | Drei sichtbare Spuren; X/Pfeil/Warnsymbol; große Rohre und Pumpenanlage; deutlich nasser Asphalt; Wasserrad | Ein Tor mit drei steuerbaren Wasserfenstern. Grafik und Trefferzustand kommen aus demselben Laufzeitzustand. Die statische Umgebung baut keine konkurrierenden Jet-Animationen. |
| `75046.png` | 06 Feuerring/Haibucht, Erfolg | Absprung links vorn; großes freies Ringinnere; Hai unterhalb; Landedeck gegenüber; Zuschauer und Warnboje | Eine einzige Passage mit Rampenlippe, freiem Ringradius und gemeinsamer Landefläche. Das Kart muss die Öffnung in Weltkoordinaten passieren. |
| `75045.png` | 07 Haibucht, Fehler | Tatsächlicher Kontakt am Kart; familienfreundlicher überraschter Ausdruck; sichere Rückkehrplattform sichtbar | Ein Fehlzustand derselben Passage. Die gegenüber 06 verschobene Ringperspektive wird nicht als zweites Hindernis übernommen. Hai-/Kartkontakt und Rücksetzung sind Aufgabe des gemeinsamen Laufzeitcontrollers. |
| `75054.png` | H04 Tempo ×5 | Langer einsehbarer Gefällekorridor; Holz/Stahl-Konstruktion; warmes Licht gegen kühle Kristalle; Loop als Fernziel | Breiter Bogen mit Radius 450 m; Beschleunigungs- und Haltebereich; reale fahrzeugbezogene Geschwindigkeit; die Effekte ersetzen keine Bewegungsmessung. |
| `75056.png` | H05 Bergwerksloop | Ein vollständiger Loop; Holztragwerk und Stahlbänder; teilweise Tunnelkonstruktion; große vertikale Höhle; darunter weitere Bergwerkswege | Verbindliche echte 360°-Fahrbahn. Ein-/Ausfahrt werden seitlich getrennt, um eine geometrische Selbstkreuzung des Konzeptbildes zu vermeiden. Nur die physische Looproute verbindet den ausgesparten Abschnitt. |

**Nicht als Bild beigefügt:** 03, 08, 09, 10, H01, H02, H03, H06. Diese Abschnitte werden aus den textlichen Anforderungen gestaltet. Eine spätere bildgenaue Abnahme dieser Motive benötigt deren tatsächliche Bilder. Das blockiert weder ihre Geometrie noch ihre Mechanik.

Gemeinsame visuelle Vorgaben: dunkler, klar lesbarer Asphalt; maßvolle Cyanführung; saubere rotweiße Kerbs; warme Stein-/Holztöne; unverwechselbarer orangefarbener Lumo im dunkelblauen Kart; sichtbare räumliche Staffelung. Kleine Leuchtelemente bleiben Ergänzung der Form. Sie dürfen Warnungen, Kurvenränder und Figuren nicht überstrahlen.

## 2. Gemeinsame Zuständigkeiten und Koordinaten

`kart_reference_courses.gd` ist unabhängig von Catalog, World, Action und Powertrain. Dadurch entsteht beim Laden des Katalogs kein Preload-Kreis. Die beiden IDs sind `apex_lagune` und `tiefenrausch`; Revision `20261129-r2`.

| Aufgabe | Maßgebliche Quelle |
|---|---|
| Geschlossene Route, Höhe, Breite, Abschnitte, Checkpoints, Gefahrenmeter, Kameraanker | `kart_reference_courses.gd` |
| Deck, Kerbs, Leitplanken und deren Kollisionsflächen | `kart_reference_environment.gd`, aus derselben Kurve und denselben Breiten |
| Fahrzeuggeschwindigkeit, Lenken, Flug und Rennfortschritt | bestehender Fahrzeug-/Powertrain-/Island-Verbund mit Referenz-Hooks |
| Wasser-/Haizustand, räumliche Trefferprüfung, Zielhilfe und ×5-Regeln | `kart_reference_rules.gd` und `kart_reference_runtime.gd` |
| Vollständiger Loopweg, Haftung und Fehlerfall | `kart_physical_loop.gd`, konfiguriert durch `data.loop` |
| Lumo-Sitz, Schweif, Animation und Fahrzeughülle | Produktions-Driver-/Vehicle-Systeme; gesonderte Nachweise |

Die Straßenstücke sind in 160-m-Gruppen unterteilt und mit höchstens 2 m Abstand abgetastet. Exakte Sprung-/Loopgrenzen werden zusätzlich eingefügt. Asphalt und Kollisionsdeck verwenden dieselben Dreiecke; durchgehende Schienen besitzen eigene Kollisionsflächen. Die Fahrbahn bleibt in den niedrigen Grafikprofilen vollständig vorhanden.

Die Grundgeometrie verwendet vorhandene Kurvenprimitive mit weichen Krümmungsübergängen. Eine gemeinsame Bankfunktion hebt die Außenkante der Referenzbrücke bis 20° an; die Spiralabfahrt variiert weich zwischen 8° und 12°. Das gleiche Straßen-Frame wird für Darstellung, Kollisionsflächen und Fahrzeugkontakt verwendet. Lange vom Rundenschluss erzeugte Geraden wurden im Galerie-, Stadion- und Bergkammabschnitt um echte S-Verläufe ergänzt. Ihre Ein-/Ausgänge sind positions-, tangenten- und krümmungsstetig; die kritischen Stuntanker bleiben unverändert. Die ursprüngliche reine Rückkehrgerade ist damit keine bloße Kamerainszenierung.

## 3. Apex-Lagune

Die Hauptkurve ist **3.559,43 m** lang. Aufeinanderfolgende Abschnitte decken die gesamte Runde ohne Lücke ab. Die folgenden Zeiten sind **Entwurfswerte** für ruhige / geübte / schnelle Durchfahrt, aus Abschnittsweg und angenommener mittlerer Geschwindigkeit. Startbeschleunigung, Fehler, Verkehr und Warten auf Gefahren sind nicht gemessen und können die tatsächlichen Zeiten verändern.

| Reihenfolge / Meter | Abschnitt | Entwurfszeit s, ruhig / geübt / schnell | Aufgabe, sichtbare Information und Entscheidung | Erfolg, Fehler und Übergang |
|---|---|---|---|---|
| 0–201 | Start/Haarnadel | 9,5 / 6,7 / 5,1 | Vor der bepflanzten Kehre bremsen; Startbogen, Bremstafeln und freier Ausgang; früher enger oder später weiter Scheitel | Guter Ausgang eröffnet die kurze Überholzone. Wandkontakt kostet Tempo. |
| 201–570 | Terrassen-Doppelkehre | 16,8 / 11,9 / 9,2 | Zwei Linien verbinden; zweite Terrasse voraus erkennbar; erster Scheitel zugunsten der zweiten Kurve wählen | Sauberer Drift erhält Schwung; frühes Einlenken verschlechtert die nächste Kehre. |
| 570–799 | Küsten-S | 7,9 / 5,9 / 4,8 | Ruhiger Richtungswechsel mit vorausweisenden Cyanpfeilen; Drift innen oder stabile Außenlinie | Kurvenausgang bereitet die Brücke vor; Wandkontakt kostet Schwung. |
| 799–1.186 | Panorama-Viadukt | 12,8 / 9,6 / 7,7 | Höhe und Kurvenausgang lesen; durchgehende Leitplanken und sichtbares Gegenstück | Gute Linie bereitet die Spurwahl am Wasserwerk vor. Zu schneller Ausgang verlangt zusätzliches Bremsen. |
| 1.186–1.346 | Wasserfenster | 6,4 / 4,4 / 3,5 | Drei angekündigte Spuren; X/Pfeil/Warnsignal; früh die freie Spur wählen | Freie Spur bewahrt Tempo. Aktiver Wasserstoß hat eine eigene, sichtbare Konsequenz. Kurzer freier Abschnitt zur Sprungvorbereitung. |
| 1.346–1.546 | Feuerring und Haibucht | 8,0 / 5,6 / 4,5 | Geschwindigkeit, seitliche Ausrichtung und Haizyklus verbinden; Flosse/Bewegung, Ring und Landedeck | Richtiger Flug trifft Ringöffnung und Landefläche. Fehlzustand mit tatsächlichem Haikontakt und sicherer Rücksetzung hinter der Bucht. |
| 1.546–2.233 | Hafen | 24,5 / 17,6 / 14,3 | Vorbereitende Hafenkurven und geteiltes Fahrband; gemeinsame Ausfahrt sichtbar | Engere Direktspur gegen breitere sichere Spur. Der aktuelle Trenner erzeugt zwei Fahrspuren auf gemeinsamem Deck; eine eigenständige verzweigte Straßentopologie wird damit nicht behauptet. |
| 2.233–2.834 | Wasserfall-Galerie | 18,8 / 14,3 / 11,8 | Echte weiche S-Kurven, nasse Innenbereiche, beleuchteter Rand und Ausgang | Ruhige Lenkung erhält Traktion; übermäßiges Einlenken vergrößert den Drift. Das helle Stadion folgt als Orientierung. |
| 2.834–3.406 | Stadion und Schikane | 19,7 / 14,3 / 11,7 | Abschließender echter S-Rhythmus; breite Aussicht und Tribünen; riskantere oder stabile Linie | Gute Ausführung erlaubt den Endspurt, Fehler kosten Zeit. Kein überraschender letzter beweglicher Angriff. |
| 3.406–3.559 | Zielpassage | 5,5 / 3,8 / 3,1 | Aus der letzten Kurve öffnen und beschleunigen; Ziellinie gut auffindbar | Rundenabschluss mit Checkpointkontrolle; keine weitere Gefahr auf der Ziellinie. |

### Verbindliche Stuntdaten

Wasserfenster und Haibucht liegen auf 5 m Welt-Höhe, der Meeresspiegel auf −2,5 m. Die Panoramabrücke behält 28 m Höhe; der folgende weiche Abstieg erreicht maximal rund 14,7 % Gefälle. Die Referenzpositionsprüfung verhindert damit einen über dem Meer schwebenden ruhenden Hai. Das Laufzeitmodell setzt den Hai relativ zum tatsächlichen Meeresspiegel an.

Wasserfenster: Warnbeginn 1.135,60 m; Passage 1.215,60–1.269,60 m; gemeinsames Tor bei 1.239,60 m; drei Spurmitten −4,5 / 0 / +4,5 m. Der Zyklus beträgt 7,2 s, mit 1,5 s Vorwarnung, 1,7 s aktivem Fenster und 1 s Erholung. Das eigentliche freie Fenster wird vom gemeinsamen Zustandsmodell bestimmt.

Haibucht: Rampenbeginn 1.373,62 m; Lippe 1.391,62 m; 18 m Rampe, 4 m Höhe, Schwerkraft 18 m/s². Die Straßenlücke endet bei 1.421,62 m. Der Ringmittelpunkt liegt bei 1.413,62 m und 7,2 m über der Straßenbasis, sein **freier Innenradius** beträgt 5 m. Gültiger Landeweg: 30–62 m nach der Lippe, halbe Breite 6 m. Die sichere Rücksetzung liegt bei 1.471,62 m. Es gibt genau eine Passage für 06 und 07.

Der Hafen der Revision r2 trennt **1.804,15–2.062,83 m** und umfasst jetzt den vollständigen 80°-Bogen mit Radius 85 m. Die bisherige Trennung lag überwiegend auf der anschließenden Geraden und verdiente ihren behaupteten Routenvorteil dadurch nicht. Das Deck erweitert sich vor dem Eingang auf 22 m. Die gemeinsame Funktion `fork_island()` beschreibt die Insel mit Mittelpunkt −2,4 m, Halbbreite 2,6 m und 25-m-Ein-/Ausfädelung. Innen verbleiben 6,0 m Fahrbahnbreite mit Zielspur −8,0 m, außen 10,8 m mit Zielspur +5,6 m. Rendering, physische Begrenzung und Gegnerwahl verwenden dieselben Inselgrenzen. Der innere Boost liegt auf dieser wirklichen Innenroute.

Die vorausgehende Messung [harbor_geometry_before_r2.json](evidence/harbor_geometry_before_r2.json) erklärt die Entscheidung: Bei ±5,2 m Spurabstand brachte der alte überwiegend gerade Abschnitt nur 1,201 m Wegunterschied; der neue Bogenbereich 14,512 m. Diese Werte beziehen sich auf die damaligen ±5,2-m-Messspuren, nicht auf die späteren r2-Spurmitten. Ein konkreter Zeitgewinn und die Eignung im Mehrfahrzeugverkehr benötigen die gesonderten aktuellen Routenfahrten. Die Galerie bleibt bei 2.272,83–2.804,43 m; ihre linke Nassfläche und Gripregel sind räumlich deckungsgleich.

## 4. Tiefenrausch

Die Hauptkurvenkoordinate ist **6.181,01 m** lang. Sie bildet den Loopanschluss als 360,00-m-Spanne ab; der vollständig zu fahrende Loopweg ist länger. Die tatsächliche Fahrzeugstrecke muss daher über Bewegung in Weltkoordinaten bzw. Loopbogenlänge gemessen werden, nicht allein durch Subtraktion der Rundenkoordinate.

| Reihenfolge / Hauptkurvenmeter | Abschnitt | Entwurfszeit s, ruhig / geübt / schnell | Aufgabe und Übergang |
|---|---|---|---|
| 0–435 | Bergwerkseinfahrt | 15,6 / 10,9 / 9,1 | Berglandschaft, Portal und Lampenstaffelung führen schrittweise in die erste unterirdische Kurve. |
| 435–1.282 | Kristall-Spiralabfahrt | 31,4 / 22,3 / 18,0 | Zwei volle Umläufe mit real getrennten Ebenen; konstante Driftlinie oder breite sichere Linie; mindestens rund 50 m Höhenabstand zwischen den Umläufen. |
| 1.282–1.462 | Präzisionssprung | 7,5 / 5,3 / 4,2 | Aktuelle Flugprognose auf die gegenüberliegende Stollenöffnung ausrichten; Bremsen, Gas und Seitenkorrektur beeinflussen den tatsächlichen Flug. |
| 1.462–2.481 | Tempo ×5 | 11,3 / 6,4 / 4,6 | Großer Radius, breites Deck und durchgehende Führung; hohe reale Geschwindigkeit nach derselben Fahrzeugreferenz. |
| 2.481–2.841 | Physischer Loop | 9,3 / 6,0 / 4,7 | Voller Anstieg, Überkopfposition und Abstieg. Zeiten aus etwa 1.028 m angenähertem tatsächlichem Weg, keine gemessenen Rundenzeiten. |
| 2.841–3.541 | Auslauf | 11,7 / 7,8 / 5,8 | 700 m Brems-/Auslaufraum vor der engeren Ausfahrtskurve. Drei sichtbare Hinweise gliedern die Verzögerung. |
| 3.541–4.082 | Wasserfall-Ausfahrt | 18,0 / 12,9 / 10,8 | Schrittweise Rückkehr ins Tageslicht; Straße und Ausgang bleiben vor der hellen Landschaft erkennbar. |
| 4.082–6.181 | Bergkamm/Heimkehr | 67,7 / 48,8 / 41,2 | Mehrere echte weite S-Wechsel, Überholen und Kurvenausgänge; Startanlage dient als Fernziel. Dieser noch lange Abschnitt braucht besonders sorgfältige Fahrprobe auf Ereignisdichte und mögliche Kürzung. |

Präzisionssprung: 20 m Rampe ab 1.318,06 m, Lippe bei 1.338,06 m, Höhe 4,5 m, Schwerkraft 18 m/s². Die Öffnung ist 36–67 m nach der Lippe und 10,8 m breit erreichbar. Seitliche Fehlanfahrten müssen genauso geprüft werden wie zu kurze/weite Flüge. `spatial_jump=true` verhindert eine rein eindimensionale Prognose.

×5: Beginn 1.480,07 m; Volltempobeginn 1.752,07 m. Das reguläre Volltempofenster reicht bis 2.455,75 m; die Geschwindigkeit wird durch den Loop bis zum Auslaufbeginn 2.840,75 m weitergeführt. Auslaufende ist 3.540,79 m. Bezugsgröße ist die normale Höchstgeschwindigkeit **desselben** Karts mit aktuellem Leistungsprofil, ohne Sonderabschnitt. Eine pauschale 240-m/s-Grenze wäre für andere Fahrzeuge falsch.

Loop: Radius 100 m; 120 m Anfahrt, 12 m axialer Ringvorschub, 228 m Rückführung; seitlicher Versatz 85 m und 24 m zusätzlicher Ringversatz trennen die Fahrbahnen. Deck-Halbbreite 9 m, steuerbare seitliche Grenze 7,5 m, Mindesttempo 70 m/s. Die unter dem Loop liegende Basisstraße wird vollständig ausgespart. Eine unzureichende Einfahrt setzt vor den Boost-Anlauf zurück. Dies ist ein definierter Arcade-Haftungsabschnitt und kein nur gedrehtes Fahrzeug auf einer unsichtbaren Gerade.

## 5. Darstellung und Kameravergleich

Die Umsetzung baut Asphalt, rote/weiße Kerbs, Cyanverge, durchgehende Geländer, Deckunterseite, reale Lücken, Rampen, Tunnelhaut und Kollisionsformen. Apex ergänzt Meer, warme Klippen, Palmen, Blumengruppen, Villen, Boxen, Tribünen, Leuchtturm, Wasserwerk, Ringhalter, Hafenbauten/Kran und Wasserfälle. Tiefenrausch ergänzt Höhlenhülle, Holzstützen, warme Laternen, Kristalle, Bergwerksbauten, Looptragwerk, Berglandschaft und Tageslichtausgang.

Alle neuen geometrischen Modelle werden im Projekt prozedural erzeugt; es wurden für diese Module keine Fremdmodelle oder fremden Texturen hinzugefügt. Bestehende World-Meshes, Rampen- und Wasser-/Asphaltshader werden wiederverwendet. Materialien und Farbwerte stammen aus den bereitgestellten Referenzen und eigener Umsetzung. Die Herkunft restaurierter Produktionsassets ist separat dokumentiert.

Die Daten enthalten Kameraanker `camera_motifs` für alle tatsächlich vorliegenden Motive. 06 und 07 haben verschiedene Beobachtungsanker **an derselben Passage**. Für die Abnahme sind pro Motiv eine reproduzierbare Vergleichskamera und zusätzlich die normale Verfolgerkamera erforderlich. Eine Aufnahme aus der Übersicht zählt nicht als Nachweis der Lesbarkeit während der Fahrt.

## 6. Aktueller Nachweisstand und konkrete Bildkorrekturen

### Tatsächlich gefahrene Fassungen

| Fassung / Strecke | Belegt | Geltungsgrenze |
|---|---|---|
| 40f370c / Apex-Lagune r1 | Zwei Runden, 16 Checkpoints, 151,989 s simulierte Zeit, 7.144,167 m tatsächliche Bewegung, 0 Rücksetzungen, 0 Wandkontakte, zwei erfolgreiche Haibucht-Durchfahrten | Automatischer Eingabefahrer; noch keine r2-Hafenfahrt, menschliche Spielspaßprüfung oder Bildabnahme. [Originalbericht](evidence/apex_fullrace_40f370c.json) |
| 40f370c / Tiefenrausch | Historischer Fehlbefund: 0 vollständige Loops und 162 Rücksetzungen trotz Zieleinlauf | Diese Fassung war ausdrücklich kein erfolgreicher Nachweis der Strecke. |
| 609ba1b / Tiefenrausch | Zwei Runden, 16 Checkpoints, zwei vollständige physische Loops, 212,25 s, 13.747,029 m Weltbewegung, 0 Rücksetzungen und 0 Wandkontakte | Automatischer Eingabefahrer. Fünf Rivalen haben je zwei räumliche Absprünge, Landungen und Loops sowie 0 Flugrücksetzungen aufgezeichnet; ihr eigener kompletter Zieleinlauf war damit noch nicht belegt. [Originalbericht](evidence/tiefenrausch_fullrace_609ba1b.json), [Herkunft und Berechnung](evidence/tiefenrausch_fullrace_609ba1b_provenance.json) |

Für ×5 gilt die überprüfbare Rohrechnung **239,801545143127 / 47,9772520065308 = 4,998234269659391**. Das ist rund 5× mit einer Abweichung von etwa 0,0353 %. Das ältere JSON-Feld 4,99860239992414 verwendete ein früheres Normalmaximum als Nenner und stimmt deshalb nicht mit den endgültigen beiden Rohwerten überein. Beide Originalwerte bleiben dokumentiert; die aktuelle Telemetrie wird mit dem endgültigen gemessenen Bezug berechnet. Es wird kein exakt gemessener Faktor 5,000 behauptet.

Die Nachweise entstanden auf Linux mit llvmpipe, OpenGL3/Compatibility und 1280×720. Die aufgezeichnete simulierte Zeit ist keine reale Gerätebildrate. `script_step_ms` misst den manuell fortgeschriebenen Physik-/Animationscode, weder GPU-Framezeiten noch vollständige Anwendungs-Latenz. Die Speicherzahl ist ebenfalls keine Messung des gesamten Prozesses oder des GPU-Speichers. Es liegen keine Fold7-, Android-Dauertest- oder nativen 4K-Nachweise vor.

### Echter Bildbefund 01810e2 und daraus entstandene Änderungen

Die normalen Laufzeitbilder bleiben deutlich unter der gestalterischen Referenz. Im Loopbild `loop_complete_with_100ms_hitch_loop_04.png` schnitt die große Höhlenhülle den rechten Fahrbahn-/Kamerabereich. Im Haikontaktbild `shark_hit_and_safe_recovery_event_002_shark_contact.png` waren der Himmel fast einfarbig türkis, Asphalt fast schwarz und Küstenterrassen deutlich zylindrisch. Diese Bilder sind keine Grafikfreigabe.

Der folgende Quellpass behandelt die konkreten Ursachen:

- **Straßenvorderseite:** Der bisherige Referenz-Quad hatte im echten Godot-4.6.3-Gegencheck Kreuzprodukt·Normale = +1; das eingebaute PlaneMesh hat −1. Godot verlangt clockwise Vorderseiten. Straßen-, Höhlen- und Loop-Meshquads werden jetzt zur maßgeblichen Normale orientiert. Fahrbahnposition und Loop-Solver ändern sich dabei nicht. [Godot SurfaceTool](https://docs.godotengine.org/en/4.6/classes/class_surfacetool.html)
- **Himmel:** Der Referenz-Build kehrt vor der alten `World._lighting()` zurück; ein späterer VISUAL_GRADE-Ersatz war nicht die Ursache. `fog_sky_affect` stand auf dem Standardwert 1 und konnte den Himmel vollständig mit Nebelfarbe füllen. Jetzt beträgt er 0,08. Eine statische Wolken-Batch ergänzt die Tiefe, während die Low-Einstellung weiterhin keine dynamischen Sonnenschatten aktiviert. [Godot Environment](https://docs.godotengine.org/en/4.6/classes/class_environment.html#class-environment-property-fog-sky-affect)
- **Loopkammer:** Der alte elliptische Querschnitt mit 190 m Halbbreite und 280 m Höhe lag am seitlich versetzten Loop-Scheitel nur wenige Meter über der Mitte und schnitt bereits dessen Außenkante. Die neue Hülle wird aus den wirklichen Loopkanten und Rennkamera-Punkten mit zusätzlichem Freiraum bemessen und weich an die Nachbarabschnitte angeschlossen. Render- und Kollisionshülle verwenden dieselben Dreiecke. Gemeinsame Winkel-/Längskoordinaten verhindern offene Nähte zwischen benachbarten Streifen.
- **Materialmaßstab:** Ein eigener matter Loopshader begrenzt die Pfeile auf 3,6 m Breite bei 22 m Abstand; sie zeigen in Fahrtrichtung und überstrahlen nicht das ganze Deck. Steinfarbvariation ersetzt die stark wiederholten großen Konturrillen. Unregelmäßige, facettierte Felskörper mit passender ebener Vegetationskappe ersetzen die vorherigen Terrassenzylinder.

Diese Änderungen sind implementierte Quellen. Ihre neue sichtbare Wirkung muss durch den zugehörigen Engine-Renderlauf beurteilt werden; der alte 018-Bildbefund wird dadurch nicht nachträglich zum PASS.

### Automatische Quellen- und Geometrieprüfungen

Der aktuelle isolierte Abhängigkeits-Harness mit unveränderten Spielquellen und Godot 4.6.3 bestand den strikten externen Fehler-Scan: **1.086 Kurs-/Geometriechecks**, **60 Gripchecks** und **36 Lichtübergangschecks**, jeweils 0 Fehler. [Übertragene aktuelle Prüfergebnisse und Herkunft](evidence/local_gate_summary_20261129.json). Das sind keine gefahrenen Runden.

Der tatsächliche World-Lauf von `kart_reference_visibility_regression.gd` bestand **53 Prüfungen ohne Fehler**. Alle 3.532 Apex- und 6.606 Mine-Straßendreiecke besitzen die richtige Vorderseite. Die 3.024 Dreiecke der neuen Loopkammer stimmen mit ihrer Kollisionshülle überein. Alle 39 geprüften Loop-Rennkameralagen – alle 45° sowie Ein-/Ausfahrt, jeweils mittig und an beiden erlaubten Lenkgrenzen – hatten freie Mesh-Sicht zum Kart und zu den getesteten Fahrbahnpunkten. Das prüft konkrete Geometrie, nicht Bildästhetik, jede mögliche Kamerapose oder GPU-Shaderkompilierung.

`kart_catalog_warning_regression.gd` bestand mit allen 18 tatsächlichen World-Aufbauten **484 Prüfungen ohne Fehler**. Der kontrollierte Layoutvergleich baute jede Strecke zweimal: mit identischer aktueller Welt und identischen Assets, einmal mit exakt den beiden Warnplaner-Dateien aus `01810e2`, einmal mit deren neuer Fassung. 16 Altstrecken ändern dadurch tatsächlich Zusatzsprünge, Boostpositionen oder Engstellen; nur Zauberwald und Riesengarten bleiben in diesem Vergleich unverändert. Alle eigenen Themenaufgaben und Passagen bleiben erhalten. Die genaue Zuordnung steht im [Katalog](TRACK_CATALOG.md). Diese Ergebnisse sind noch keine aktuellen vollständigen Fahrten.

Der nachfolgende vollständige Referenz-Environment-Bau bestand ebenfalls den strikten Fehlerscan: Apex 48 Kollisionskörper / 6.363 Dekorinstanzen / 679 Instanzgruppen / 255 Meshinstanzen, Mine 80 / 6.993 / 549 / 279. Die einzelnen CPU-Bauzeiten von 853 bzw. 587 ms sind keine Framezeit- oder Geräteleistungsmessung.

**Sicherungshinweis:** Nach diesen sauberen Läufen wurde die Arbeitsumgebung erneut getrennt, bevor alle lokalen Rohdateien in Git gesichert werden konnten. Die [Ergebnissicherung](evidence/local_gate_summary_20261129.json) ist ausdrücklich eine Übertragung der beobachteten Tool-Ausgaben mit den zugehörigen Quellblobs; sie ist kein erfundener oder als bytegleich ausgegebener Ersatz der Original-JSON-Dateien. Ein vollständig archivierter Folgelauf bleibt für die endgültige Übergabe nötig.

Der erste lokale Environment-Versuch hatte noch Importfehler und bleibt in `environment_build.json` historisch als `NOT_ACCEPTED_DUE_TO_IMPORT_ERRORS` gekennzeichnet. Ein bloß gedruckter Builderzähler ist kein sauberer Import- oder Rendererbeleg. Weitere Läufe müssen vollständig durch `tools/run_godot_probe.py` geprüft werden.

Die Mine-Rückkehr, die vollständige Bildnähe, Feuer-/Wasser-/Landeeffekte, Lumo-/Kartfreiheit aller Varianten und die menschliche Spielerbeurteilung bleiben gesonderte Abnahmepunkte. Referenz-Licht wechselt über 180–305 m in den Berg und über 3.744,32–3.924,32 m zurück ins Tageslicht; die kontinuierliche Übergangsregel verwendet dieselbe Rundenkoordinate, berücksichtigt Runde zwei und springt nach einer echten Rücksetzung unmittelbar zur Zielbeleuchtung.

## 7. Reproduzierbare Prüfaufrufe

Im Projektverzeichnis, mit der tatsächlich verwendeten Godot-4.6.3-Binärdatei:

```bash
godot --headless --path . --script res://scripts/tests/kart_reference_course_contract.gd
python3 tools/run_godot_probe.py --log /tmp/reference-environment.log --timeout 120 --required REFERENCE_ENVIRONMENT -- godot --headless --path . --script res://scripts/tests/kart_reference_environment_smoke.gd
python3 tools/run_godot_probe.py --log /tmp/reference-visibility.log --timeout 120 --required REFERENCE_VISIBILITY_REGRESSION -- godot --headless --path . --script res://scripts/tests/kart_reference_visibility_regression.gd
```

Diese Aufrufe erzeugen Daten-/Bautests. Normale Spielstarts und Exportanweisungen stehen im Integrationsbericht. Sie ersetzen nicht die angeforderten vollständigen Fahrvideos.
