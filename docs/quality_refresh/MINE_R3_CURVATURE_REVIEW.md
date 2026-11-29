# Tiefenrausch r3 – geometrische Prüfung des Bremsbogens

## Anlass und Grenzen

Im vollständigen r2-Fahrversuch mit wiederholten 100-ms-Schritten auf 4ce5a11c dauerte die Rückfahrt nach dem Höhlenausgang rund 42 Sekunden je Runde. Der Kandidat 38657c424f89cb61366f88bbe380c686b6de7fea führt den Bremsbogen früher zurück Richtung Start. Die befahrene Referenzfahrt der neuen r3-Geometrie ist bei Erstellung dieses Dokuments noch ausstehend. Die folgenden Werte sind ausdrücklich geometrische Engine-Messungen, keine Fahrzeit-, Bildqualitäts- oder Gerätefreigabe.

Die Gesamtmittellinie wird von 6181,006348 m auf 5262,021484 m verkürzt. Der Bremsabschnitt wächst dabei von 700,035 m auf 1121,589 m, die spätere Rückfahrt schrumpft von 2098,818 m auf 861,886 m. Einfahrt, Spiralabfahrt, Präzisionssprung, Hochgeschwindigkeitsbogen und Looping bleiben geometrisch erhalten. Die ersten 60 m nach dem Looping bleiben höhenmäßig eben; der Grundriss lenkt dort bereits sanft in den neuen weiten Bremsbogen ein.

## Der erste strengere Vertrag stoppte die Fahrprobe

Run 46310237391 auf 9bbd2c2c74825d40f4ed8c9dd2091ce73097d442 stoppte vor den Fahrversuchen am neuen Radiusvertrag. Die Mindestforderung war 410 m. Eine Messung über zwei jeweils 2 m lange, kubisch interpolierte Abschnitte ergab stellenweise 400,266 m.

Dieser Fehler wurde weder übergangen noch durch eine höhere Fahrzeughaftung oder eine kleinere Mindestforderung verdeckt. Zunächst wurden dieselben Godot-Kurvenpunkte mit mehreren Abständen untersucht.

## Originalmessungen unter Godot 4.6.3

Diagnose 83d5626578934f21a3c6ffe8d5ff52ed04eb333a, Run 46311151946; unveränderte stdout-JSON-Nutzlast: Blob 544017614b719ba9386220cef5a47ce75a711524.

| Abstand je Teilstück | Lineare Abtastung | Kubische Abtastung |
| --- | ---: | ---: |
| 2 m | 425,796 m | 400,266 m |
| 4 m | 445,564 m | 437,051 m |
| 8 m | 449,203 m | 447,943 m |
| 16 m | 449,776 m | 449,604 m |

Diese Reihe zeigt, dass die sehr kurze Abtastung keine stabile Schätzung des großen Kurvenradius liefert. Daraus allein wurde keine Freigabe abgeleitet.

Ein zusätzlicher unabhängiger Formtest verglich alle 2 m-Zwischenpunkte mit einer lokalen Quadratik durch die tatsächlichen 0/8/16-m-Punkte. Gemessener größter horizontaler Unterschied: **0,001521983 m, also 1,522 mm**. Der aus den tatsächlichen horizontalen 8-m-Sehnen berechnete kleinste Radius beträgt **447,141579 m**. Die Abweichung gegenüber 447,943 m in der Tabelle entsteht dadurch, dass dort der nominelle 8-m-Weg statt der horizontalen Sehnenlänge verwendet wurde.

Diese zweite Originalmessung stammt von 1c682d59b268ad5b360b7e86b72d8b387ce33bee, Run 46312146917 / Job 141500723560; stdout-JSON-Blob 2c476bc9e79e87c82e0d34b7768a1ab740692d6b.

## Vertrag für den nächsten Fahrversuch

Der Mindestwert bleibt 410 m. Der Vertrag verwendet nun den stabileren 8-m-Abstand und verlangt zusätzlich, dass die lokalen 2-m-Zwischenpunkte um höchstens 1 cm vom gemessenen Verlauf abweichen. Damit kann eine kurze starke Unregelmäßigkeit nicht durch längeres Mitteln verborgen werden. Das ursprüngliche 2-m-Minimum bleibt als Rohwert im Ergebnisbericht sichtbar.

Der gleiche Vertrag prüft außerdem originale r2-Basispunkte, Rundenschluss, Abschnittslängen, Höhengradienten, den ebenen Looping-Auslauf und den Abstand der neuen Straße zur tatsächlich erzeugten dreidimensionalen Looping-Fahrbahn. Letzteres benutzt die produktiven World- und PhysicalLoop-Funktionen.

Der nächste Schritt ist die vollständige Fahrt mit gewöhnlichen Eingaben und wiederholten 100-ms-Schritten. Erst diese darf Aussagen über Rücksetzfreiheit, Kontrollpunkte, Looping-Durchfahrt, tatsächlichen Geschwindigkeitsfaktor und neue Abschnittszeiten liefern.
