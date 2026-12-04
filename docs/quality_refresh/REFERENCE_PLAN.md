# Apex-Lagune und Tiefenrausch – räumlicher Entwurf und Quellenstatus

Stand: 29.11.2026. Zuständige Quellen sind `kart_reference_courses.gd` für den Kurs und `kart_reference_environment.gd` für seine sichtbare Geometrie. Die Meterwerte unten wurden mit **Godot 4.6.3.stable.official.7d41c59c4** aus diesen Dateien erzeugt. Die automatische Prüfung ist in [course_contract.json](evidence/course_contract.json) nachvollziehbar.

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

`kart_reference_courses.gd` ist unabhängig von Catalog, World, Action und Powertrain. Dadurch entsteht beim Laden des Katalogs kein Preload-Kreis. Die beiden IDs sind `apex_lagune` und `tiefenrausch`; Revision `20261129-r1`.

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

Wasserfenster und Haibucht liegen auf 5 m Welt-Höhe, der Meeresspiegel auf −2,5 m. Die Panoramabrücke behält 28 m Höhe; der folgende weiche Abstieg erreicht maximal rund 14,8 % Gefälle. Die Referenzpositionsprüfung verhindert damit einen über dem Meer schwebenden ruhenden Hai. Das Laufzeitmodell setzt den Hai relativ zum tatsächlichen Meeresspiegel an.

Wasserfenster: Warnbeginn 1.135,60 m; Passage 1.215,60–1.269,60 m; gemeinsames Tor bei 1.239,60 m; drei Spurmitten −4,5 / 0 / +4,5 m. Der Zyklus beträgt 7,2 s, mit 1,5 s Vorwarnung, 1,7 s aktivem Fenster und 1 s Erholung. Das eigentliche freie Fenster wird vom gemeinsamen Zustandsmodell bestimmt.

Haibucht: Rampenbeginn 1.373,62 m; Lippe 1.391,62 m; 18 m Rampe, 4 m Höhe, Schwerkraft 18 m/s². Die Straßenlücke endet bei 1.421,62 m. Der Ringmittelpunkt liegt bei 1.413,62 m und 7,2 m über der Straßenbasis, sein **freier Innenradius** beträgt 5 m. Gültiger Landeweg: 30–62 m nach der Lippe, halbe Breite 6 m. Die sichere Rücksetzung liegt bei 1.471,62 m. Es gibt genau eine Passage für 06 und 07.

Der Hafen trennt 1.952,83–2.202,83 m. Deckbreite 22 m, Teiler-Halbbreite 0,8 m, Spurmitten −5,2 / +5,2 m; die Insel wird über 20 m ein-/ausgefädelt. Die Galerie beginnt bei 2.272,83 m und endet bei 2.804,43 m. Ihre Fahrbahn und physische Höhen-/Kurvenlage kommen aus derselben Kurve.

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

## 6. Aktuelle Prüfgrenzen und nächste Abnahme

`kart_reference_course_contract.gd` prüft mit Engine 4.6.3 aktuell 1.080 Bedingungen ohne Fehler: geschlossener Kurs und Tangente, vollständige Abschnittsfolge, fahrbare Breiten, Sprungdaten, gerade Loopanschlussspanne, 700-m-Auslauf, getrennte Spiralebenen, 18 unterschiedliche Altstreckenprofile und nicht benachbarte Straßenabstände. Die Abstandsprüfung tastet alle 6 m ab, betrachtet Ebenen unter 8 m Höhendifferenz und nimmt 64 m benachbarte Routenstrecke aus. **Die separate physische Loopgeometrie ist in dieser Prüfung ausdrücklich nicht enthalten.**

Der volle World-Bautest liegt als `kart_reference_environment_smoke.gd` vor. Nach Wiederherstellung des fehlenden Terrainmaterials liefen beide Builder: Apex erzeugte 48 Kollisionsformen und 4.784 Dekoinstanzen, Tiefenrausch 79 und 4.405. Der Lauf meldete aber weiterhin Import-/Kompilierfehler bestehender Hafenpavillon- und Höhlen-GLBs. Sein Ergebnis in `environment_build.json` ist deshalb ausdrücklich `NOT_ACCEPTED_DUE_TO_IMPORT_ERRORS`. Die Builderzahlen sind belegt; ein fehlerfreier Gesamtaufbau und ein Rendernachweis sind es noch nicht. Künftige Läufe werden erst durch den strikten externen Fehler-Scan zur Abnahme freigegeben.

Noch einzeln zu bestätigen sind: komplette Runden, alle Erfolgs-/Fehlerzustände, Treffer-/Warnungsabgleich, sichere wiederholte Rücksetzung, Präzisionsprognose über mehrere Geschwindigkeiten und Seitenwinkel, gemessener ×5-Faktor, voller Loop und sein Langsamfehler, Rivalenfahrten, Kameraschnittfreiheit und sichtbare Lumo-/Kartfreiheit. Der Hafenteiler ist derzeit keine eigenständige verzweigte Straßenführung. Die lange Mine-Rückkehr benötigt Fahrspaßprüfung. Die Flammen-, Spritz- und Wasserfalldarstellung sowie die gesamte Bildnähe müssen aus echten Aufnahmen beurteilt werden.

Für Fold7/Android werden Hardware, Betriebssystem, Engine, Renderer, Profil, Renderauflösung, Framezeiten, Speichermenge und längere Sitzungen separat protokolliert. Ein headless Desktoptest ist weder ein Renderbenchmark noch ein Fold7-Nachweis.

## 7. Reproduzierbare Prüfaufrufe

Im Projektverzeichnis, mit der tatsächlich verwendeten Godot-4.6.3-Binärdatei:

```bash
godot --headless --path . --script res://scripts/tests/kart_reference_course_contract.gd
godot --headless --path . --script res://scripts/tests/kart_reference_environment_smoke.gd
```

Diese Aufrufe erzeugen Daten-/Bautests. Normale Spielstarts und Exportanweisungen stehen im Integrationsbericht. Sie ersetzen nicht die angeforderten vollständigen Fahrvideos.

Der native Touch-Rennweg wird separat mit frischen Testprofilen ausgeführt:

```bash
godot --headless --path . --editor --import
for course in apex_lagune tiefenrausch; do
  XDG_DATA_HOME="$(mktemp -d)" LUMO_CAPTURE_DIR="/tmp/lumo-touch-$course" \
    python3 tools/run_godot_probe.py --timeout 360 --required '[ReferenceTouchRoute] PASS' \
    --log "/tmp/lumo-touch-$course.log" -- godot --headless --path . --audio-driver Dummy \
    --script res://scripts/tests/kart_reference_touch_route_regression.gd -- "--course=$course"
done
```

Die Probe startet an der nativen Kart-Landing, nicht am Flutter-App-Start.
Sie tippt Streckenauswahl, Start, Gas und Ergebnisaktionen an; während der Fahrt
lenkt der vorhandene Referenz-Testfahrer. Beide Rennen verwenden Seed `20261129`.
Geprüft werden unter anderem die zwei getrennten Streckenbilder, die Bodenfreiheit
aller vier sichtbaren Reifen vor dem Countdown, zwei Runden mit 16 Checkpoints und
die Rückkehr in die Kart-Landing. In Tiefenrausch wird die Position des Karts im
Kameraausschnitt während beider Loopings erfasst. Der Bericht `prisms` enthält
die Zahl der chronologisch geprüften Ziehungen aller Fahrer sowie die
Spielerziehungen und ihre Auflösung im Renn-HUD.

Mit `--use-first-item` zusätzlich hinter `--course=…` tippt der Test mit einem
zweiten Finger auf das erste fertige Item, hält dabei weiter Gas und erwartet
eine weitere normale Prisma-Auflösung. Für vergleichbare Runden- und Ladezeiten
den Aufruf ohne diese Option verwenden.
Der Lauf ohne Rettung bleibt auch im Zweifinger-Szenario Pflicht: In Apex wurden
bei diesem Seed beide Items angezeigt, das Kart brauchte aber eine Rettung.
Tiefenrausch absolvierte dasselbe Szenario ohne Rettung.

Für gerenderte Bilder den `godot`-Aufruf nach `--` mit
`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s '-screen 0 1600x900x24'` starten und
`--headless` durch `--rendering-method gl_compatibility --disable-vsync` ersetzen.
`load_ms` misst den Start getrennt von `race_step_cpu`. `opening_frame_wall`
misst nur die ersten 180 aufeinanderfolgenden gerenderten Fahrschritte und ist
weder GPU-Timing noch ein Android-Benchmark. Headless bleibt dieses Feld leer.

Der Donnerstern-Zieltest läuft mit den vorhandenen Effektprüfungen auf beiden
Referenzstrecken, ohne ein normales Profil zu öffnen:

```bash
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --audio-driver Dummy \
  --script res://scripts/tests/kart_item_ext_regression.gd -- \
  tracks=apex_lagune,tiefenrausch items=thunder_star
```

Die beiden Vorschaubilder für Bühne und Karten stammen aus derselben
Streckengeometrie. Apex zeigt den Feuerring vor der Haibucht, Tiefenrausch den
Anlauf zum Bergwerks-Looping. Die separaten Minikarten werden aus den
Referenz-Mittellinien aufgebaut, ohne die 3D-Rennwelt im Menü zu laden.
Erzeugung der WebP-Dateien (640 × 360, Godot 4.6.3, Software-GL):

```bash
out="$(mktemp -d)"
for spec in apex_lagune:0.386 tiefenrausch:0.388; do
  XDG_DATA_HOME="$(mktemp -d)" LIBGL_ALWAYS_SOFTWARE=1 \
    xvfb-run -a -s '-screen 0 1600x900x24' \
    godot --path . --rendering-method gl_compatibility --audio-driver Dummy \
    --script res://scripts/tests/kart_track_preview_capture.gd -- \
    "--out=$out" "--track=${spec%:*}" "--spots=${spec#*:}" --webp
done
```

Die ausgewählten `<id>_0.webp` sind als `assets/kart/neon_previews/<id>.webp`
eingebunden; die Aufnahmen sind keine neuen Strecken.
