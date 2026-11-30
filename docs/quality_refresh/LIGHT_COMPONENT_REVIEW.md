# Tatsächliche Licht-Komponentenprüfung – 29. November 2026

## Geltungsbereich

Die beiden Prüfungen laufen mit Godot **4.6.3.stable.official.7d41c59c4**, OpenGL Compatibility unter Xvfb, in einem eigenen minimalen Projekt. Jeder Originalframe hat **1280 × 720 Pixel**, Render-Skalierung 1,0 und 4× MSAA. Die Szene verwendet die echten bestehenden Loop- und Steinshader, eine Fahrbahn, einfache matte Materialkörper und eine Höhlenabschattung. Die orange Kugel und der blaue Kasten sind Materialzeugen; sie sind **keine Lumo-/Kartmodelle**.

Ein erfolgreicher Job bestätigt hier den fehlerfreien Import und die sechs tatsächlich gespeicherten Rendererbilder. Er bestätigt weder Referenznähe noch eine vollständige Runde, Gerätegeschwindigkeit, Fold7-Leistung oder die Qualität der Lumo-Animation.

## Unveränderliche Quellen

| Prüfung | Commit | Run | Originalartefakt | ZIP-SHA256 |
|---|---|---|---|---|
| Höhle aufrecht/überkopf und Tageslicht | e6c548ff3a5b394fc3974aeaba57326ef6d07103 | 46296073667 | 15324062739; 3.085.239 Bytes | 5f4117849fdfffa5026002b5ee0d61aefc03a3e3784ccb6817afd33506dda91e |
| Tageslicht und isolierte Schattenparameter | 24c3de54ff8af1633d3604ff9a853267a068ccc4 | 46297702126 | 15325065242; 3.644.050 Bytes | b296b2146c16317c35fd590cf119609f2cbfc78b63f3878cdac74ca89a8edd15 |

Die historischen Vergleichseinstellungen stammen aus **69911ff332d886dc16a2db44507a83fc419296c7**. Beide ZIP-Dateien wurden vor dem Betrachten ihrer unveränderten PNGs auf den angegebenen SHA256 geprüft. Die kompletten Originale bleiben in den GitHub-Artefakten. Die daneben versionierten JSON-Berichte sind die unveränderten Rendererberichte.

## Sichtbare Befunde

1. **Überkopf im Bergwerk:** Der historische niedrige blaue Ambientanteil und zwei von oben gerichtete Lichter lassen die nach unten orientierte Fahrbahn fast schwarz erscheinen. Ein neutralerer diffuser Anteil und ein ausschließlich im Höhlenübergang zugeschaltetes Fülllicht aus der unteren Hemisphäre machen Fahrbahn und Materialzeugen auch überkopf erkennbar. Die Anpassung folgt weiterhin derselben räumlichen Licht-Übergangsregel; es kommt kein mitfahrender Scheinwerfer hinzu.
2. **Tageslicht:** Der erste Kandidat bleicht helle Oberflächen und Orange sichtbar zu stark aus. Der zweite reduzierte Kandidat erhält mehr Farbe und einen blaueren Himmel.
3. **Feine Ringe/Schraffur:** Diese Muster treten auch auf schlichten StandardMaterial-Würfeln und der Kugel auf. Bei ansonsten gleicher Szene verschwinden sie im Frame mit Shadow-Bias 0,35 und Normal-Bias 1,4. Der Vergleich mit deaktivierten Schatten isoliert die Selbstverschattung als Ursache dieser konkreten Störung. Dies ist von echten Asphalttexturdetails zu unterscheiden.
4. Der größere Schattenabstand muss in der vollständigen Szene zusätzlich auf sichtbar abgelöste Kontaktschatten geprüft werden. Die Komponentenszene deckt diese Gefahr nicht abschließend ab.

## Numerische Stichproben

Die folgenden Werte sind die mediane sRGB-Luminanz einer 7×7-Pixelprobe am festgelegten Materialzeugen. Sie sind **keine photometrischen Messungen und keine automatische Qualitätsfreigabe**.

| Echter Frame | Fahrbahn | Orange |
|---|---:|---:|
| baseline_cave_overhead.png | 0,0567043 | 0,1337741 |
| candidate_cave_overhead.png | 0,2470251 | 0,4556008 |
| candidate_daylight.png, erster Kandidat | 0,3582337 | 0,7986604 |
| candidate_daylight_balanced.png | 0,2833890 | 0,7203851 |

## Integrierter Prüfstand

Das Profil `20261129-cave-bounce-daylight-v2` kombiniert den tatsächlich verglichenen reduzierten Tageslichtsatz mit dem separat verglichenen größeren Schattenabstand:

- Tageslicht: ACES, Exposure 0,90, Ambient 0,34, Sonne 0,90, Fülllicht 0,18.
- Himmel: oben #096fdf, Horizont #83c7fc, Sky-Energie 0,95; Nebel ersetzt den Himmel nicht.
- Schatten: High mit einer vorhandenen Richtungslicht-Schattenquelle, Bias 0,35 und Normal-Bias 1,4; Low bleibt ohne dynamische Schatten.
- Höhle: Ambient #c3d0df × 0,72, Sonne 0,40, Fülllicht #adc7e7 × 0,62 aus der unteren Hemisphäre; kontinuierlicher räumlicher Übergang und unmittelbare Zielanpassung nach Rücksetzung.
- Die **exakte kombinierte finale Konfiguration** wurde noch nicht als eigener Komponentenframe dargestellt. Sie ist der Kandidat für die nächste integrierte Rennaufnahme.

Gleichzeitig werden zusammenhängende Küstenquerschnitte, gebrochene Felsformen, eigene maßstäbliche Gras-/Wassershader und die vorhandenen LUMO-Palmen sowie Blütenbüsche mit deren echten LODs integriert. Der freigegebene neue Ring-Builder ersetzt die alte Rendergeometrie an derselben Haibucht. Diese Änderungen sind noch anhand echter Rennansichten zu prüfen.

## Nächste verbindliche Sichtprüfung

Die nächste normale QA muss den tatsächlichen World-Bau einschließlich der neuen Shader fehlerfrei ausführen und unter derselben Rennkamera mindestens Loopkrone, Präzisionslandung, Haikontakt sowie Apex-Start zeigen. Zu prüfen sind Lumo-/Kartlesbarkeit, Asphalt, Felsnormalen, Schattenkontakt, Umgebungsstaffelung, Gefahrenhinweise und tatsächliche Draw-Calls. Die erfolgreiche Komponentenausführung darf keinen dieser Abnahmepunkte ersetzen.
