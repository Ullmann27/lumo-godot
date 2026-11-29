# Tiefenrausch: Außenlandschaft zur verkürzten Rückfahrt

Stand: 29. November 2026. Kandidat, keine visuelle Abnahme.

## Anlass und Zuständigkeit

Die echte Vollfahrt des Standes 4ce5a11c18e406ce9aa830e2c1240ba230ae04e9 maß für die Rückkehr 41,826 und 41,797 Sekunden je Runde. Die vorhandene Aufnahme zeigte eine nahe glatte Bergwand, leeren Himmel und Geländer. Die Kursrevision r3 verkürzt deshalb die Rückfahrt in einem getrennten, von der Fahrphysik verantworteten Änderungspaket. Dieser Landschaftsbaustein ändert keine Fahrbahn, Checkpoints, Geschwindigkeit, Kollision, Eingabe, Kamera oder Gegnerregeln.

Alle Standorte folgen den tatsächlichen section-Grenzen, Tunnelgrenzen und World-Frames. Sie enthalten keine festen Kilometerpositionen aus den alten Bildern. Der lokale Quelltest verwendete den tatsächlichen r3-Kursblob 38657c424f89cb61366f88bbe380c686b6de7fea (5262,021484375 Meter). Eine neue vollständige Fahrt dieser Revision war zum Zeitpunkt dieses Berichts noch nicht nachgewiesen.

## Gestalteter Ablauf

1. Am Ausgang öffnet sich ein durchgehendes Tal mit sichtbarem Wasserlauf und einem an die Geländeoberfläche angeschlossenen Wasserfall. Die ersten Straßenmeter bleiben durch die vorhandene Tunnelöffnung lesbar.
2. Drei kleine Hüttenplätze geben der kurzen Berg-S-Kurve unterschiedliche räumliche Bezugspunkte. Sie verwenden bestehende Holz-, Schiefer-, Fenster-, Tür- und Zierteile des Sonnenhafen-Baukastens, jedoch eine eigene niedrigere Bergbauform.
3. Ein 96 Meter langer Steinviadukt führt über eine echte 36 Meter tiefe Geländemulde. Pfeiler und Bogenzwickel verbinden die Bögen mit dem bereits vorhandenen Fahrbahndeck. Die Fahrbahn selbst wird nicht ersetzt.
4. Vor der Startanlage führen Kamm, vorhandene Nadelbäume und der letzte Hüttenplatz den Blick entlang der Straße. Vor- und Nachlauf der landschaftlichen Ereignisse entstehen aus den aktuellen Abschnittslängen.

Die vier Bildanker stehen im Weltmetadatum `reference_mountain_exterior.review_views`: `mine_daylight_reveal`, `mine_return_hamlet`, `mine_valley_viaduct`, `mine_home_ridge`. Der Capture-Harness soll diese Daten lesen und bei echten ersten Vorbeifahrten die normale Rennkamera aufnehmen.

## Geometrie und vorhandene Assets

Ein gemeinsames Höhenfeld erzeugt Kamm, Tal, Flussufer und Hüttenfundamente. Seine Kacheln teilen die gleichen Randpunkte. Projektion auf tatsächliche aufeinanderfolgende Straßenabschnitte verhindert Geländesprünge durch die Wahl des nächstgelegenen einzelnen Kontrollpunktes. Vegetation steht auf der interpolierten tatsächlich ausgegebenen Geländedreiecksfläche. Seitliche Straßenunterbauten schließen die sichtbare Lücke zum Gelände; am Viadukt bleibt der Talraum offen.

Das Gelände und der Fluss werden geometrisch um die vorhandenen Tunnelinnenräume ausgeschnitten. In der Produktion stammen diese Öffnungen aus denselben Tunnelmaßen und `World.frame` wie die vorhandene Konstruktion. Die lokale Komponentenprobe verwendet ausdrücklich nur den dokumentierten Curve-Frame und gilt deshalb nicht als vollständiger Weltbeweis. Eine große Wasserfläche quer durch unterirdische Fahrbahnen wird vermieden: Nur tatsächlich unter Wasser liegende Geländepolygone bilden den Fluss; auch daraus werden Tunnelinnenräume ausgeschnitten.

Neue zusätzliche Asset-Abhängigkeiten sind ausschließlich die bereits versionierten Dateien `assets/creative/lumo_world/sonnenhafen/kit/wall_planks.glb` und `roof_bay_slate.glb`. Sie nutzen den vorhandenen Village-Atlas, seine Normalen und die vorhandenen Herkunftsunterlagen. Es wurden keine fremden Assets heruntergeladen. Jede Hüttenvariante besteht aus einer indizierten Oberfläche mit 2464 Dreiecken und drei tatsächlich vereinfachten Detailstufen.

## Nachweis und Grenzen

Die lokale exakte Godot-4.6.3-Komponentenprüfung bestand: 50 Geländekacheln, 26826 Geländedreiecke, 2266 Flussdreiecke; keine falsch gerichteten Normalen oder Dreiecke; keine geprüften Tunnelintrusionen von Gelände oder Wasser. 1610 Straßenfreiraumproben bestanden. Die Oberkante des Geländes lag an diesen Fahrbahnproben höchstens 0,9486 Meter unter der Straßenmitte. Das ist ein Geometrienachweis unter den im Test genannten Proben, keine universelle Kollisionsgarantie.

Der vollständige Bericht steht in [mountain_exterior_r3_source_geometry.json](evidence/mountain_exterior_r3_source_geometry.json). Die dortige lokale Aufbauzeit ist keine Bildzeit, kein Leistungsziel und keine Fold7-Messung.

`kart_reference_mountain_world_survey.gd` wurde unter 4.6.3 syntaktisch geprüft, aber lokal noch nicht gegen eine vollständig importierte Welt ausgeführt. Er baut die tatsächliche Produktionswelt, verlangt genau ein WorldEnvironment und prüft neue Gelände-, Straßenunterbau- und Flussdreiecke aus der normalen Kamerageometrie entlang des gesamten Kurses, aller Tunnel sowie an 17 Positionen der tatsächlichen physischen Looping-Branch. Dieser echte World-Test ist vor Freigabe im vollständigen Runner auszuführen.

Die Engine-Bildprüfung, der visuelle Vergleich mit H01/H06 (deren Bilddateien nicht vorlagen; textlich definierte Motive), die neue vollständige r3-Fahrt und die Geräteleistungsmessung bleiben offen. Der Hilfsbaustein bezeichnet sich deshalb selbst als `RENDER_REVIEW_PENDING` und setzt `visual_acceptance=false`.
