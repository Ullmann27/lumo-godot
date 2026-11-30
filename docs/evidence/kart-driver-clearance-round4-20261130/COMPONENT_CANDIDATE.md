# Kupferpfeil: erster Komponentenprofil-Kandidat

**Status: Quellen implementiert und mathematisch geprüft; noch kein erzeugter oder abgenommener Modellkandidat.** Keine Produktionsressource und keine Fahrerpose wird mit diesem Commit ersetzt. Der bisherige V2 bleibt visuell abgelehnt.

## Implementierte Änderung

Der vorhandene `build_fleet.py` erhält einen ausdrücklich wählbaren Komponentenpfad für genau Kupferpfeil. Ohne `--component-profile` bleiben die ursprünglichen Cockpit-Authoringaufrufe einschließlich ihrer Zahlen und Materialien identisch; dies wird gegen den gepinnten ursprünglichen Generator geprüft. Alle übrigen Fahrzeug-Designfunktionen bleiben unverändert.

Der Kandidat erzeugt das vorhandene Sitzkissen und die Sitzbasis mit einer glatten, nach hinten auf 30 mm ansteigenden Absenkung. Die bisherige hohe zentrale Lehne wird als zwei geschlossene seitliche Karbon-/Polsterprofile mit unterer Verbindung konstruiert. Gurte und Ziernähte folgen diesen tatsächlichen Bauteilen. Ein geschlossenes niedrigeres Haubenprofil führt unter dem Schweif hindurch; seine Kühlrippen folgen der neuen Höhe. Die seitlichen Cockpitrohre enden weiter vorn.

Ein gerundeter, aus den tatsächlichen Schweifdreiecken berechneter Durchlass wird ausschließlich von Sitzbasis und Sitzpolster abgezogen. Es gibt keine globale Boolesche Differenz über die gesamte Karosserie. Der vollständige Originalfahrer, seine Kontakte und sämtliche Prüfgrenzen bleiben unverändert. Kosmetische Oberflächen-Montagepunkte werden wie im ursprünglichen Generator auf die tatsächliche Karosserie projiziert; sie sind nicht als unveränderte Chassis-/Fahreranker auszugeben.

## Tatsächliche Rechengrundlage

Die vollständige, gesicherte Originalaufnahme stammt aus Basis `e38f94dd00ae93eeb2323dd77e3e4c43d9d1d41e` mit ausdrücklich gebundenen Capture-Overlays, Korrektur `2c35597d8c0bf4c85ac7f78e814c4922efdf1c7d` und Rohbeleg `4083bb8492bffca150d8fce1f66bbf36fdecb7b6`. Sie wird nicht als sauberer Lauf des neuen Authoringcommits bezeichnet. Der aktuelle gemeinsame Authoring-Ausgangspunkt ist `bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf`; sein ursprünglicher Flottengenerator ist bytegleich zum Ausgangspunkt des Vergleichs.

Alle neun vollständigen Originalskin-Dateien wurden gegen die vorhandenen R03-Pins geprüft. Die Aufnahme enthält weiterhin 34.320 Originaldreiecke. Für das Authoring werden genau wie im R03-Generator alle Dreiecke verwendet, die einen auf einen Schweifbone dominierten Vertex berühren: 2.463 je Pose. Diese Auswahl beschränkt nur den Schweif-Schneidkörper; die spätere kanonische Körper-/Schweifprüfung muss sämtliche ursprünglichen Dreiecke behalten.

Die Dreiecke werden an einzelnen z-Intervallen tatsächlich geschnitten. Je Intervall werden 64 xy-Stützrichtungen berechnet. Die unveränderten 55 mm Reserve werden in z und in der projizierten Ebene konservativ berücksichtigt; benachbarte Intervalle werden an ihren gemeinsamen Stationen durch den jeweils größeren Stützwert abgedeckt. Das Ergebnis hat 36 Stationen, 2.304 Vertices und 2.242 Polygone. Es ist ein konservativer gerundeter Authoringkörper, keine behauptete exakte euklidische Offsetfläche.

## Lokal ausgeführte Prüfungen

[component-math-checks.json](component-math-checks.json) dokumentiert **12/12 bestandene kleine Prüfungen**, ohne Blender oder Godot:

- Alle neun unveränderten Originalskin-Pins und die vollständige Topologiezuordnung.
- Bindung des Profils an die tatsächlich ausgeführten Generator- und Komponentenquellen.
- Geschlossene Kantenstruktur des Authoringoperanden; keine nach Float32 und `round(7)` zusammenfallenden Operandvertices.
- 465.507 tatsächliche Schweifvertex-/Achsenreserveproben innerhalb des konservativen Operanden.
- Keine der geprüften Vertices von Seitenlehnen und Haube sowie Rippen-Begrenzungsproben innerhalb des Operanden.
- Verwerfung ungültiger Auflösung, doppelter z-Stationen und eines einzelnen veränderten Originalskin-Bytes.
- Bytegebundener ursprünglicher Generator, exakt identische Default-Cockpit-Aufrufliste und syntaktisch kompilierbare Quellen.

Die erste rechnerische Formfassung hatte zwei Haubenvertices und fünf Vertices der linken Karbonlehne im konservativen Durchlass. Haubenprofil und seitliche Lehnenparameter wurden daraufhin gezielt geändert; der gespeicherte Bericht gehört zur danach bestandenen Fassung. Ein anfänglicher Eingabetransfer fügte der R03-Datei einen Zeilenumbruch hinzu und wurde korrekt durch deren Hashprüfung abgewiesen. Vor der tatsächlichen Profilberechnung wurden die exakten ursprünglichen Bytes wiederhergestellt.

Diese Prüfungen beweisen weder die endgültige Boolesche Exporttopologie noch eine kollisionsfreie vollständige Karosserie. Die Vertexdiagnose ersetzt ausdrücklich keine Flächenprüfung. Insbesondere Blender-Export, sämtliche LODs nach Decimation, frischer tatsächlicher Godot-Import, der unveränderte 27er-BVH-Lauf, Materialbelege und Modellvergleich sind noch offen.

## Ausführung nach Freigabe des schweren Prozessslots

Zuerst das Profil reproduzieren; `original27-renderarrays` wird aus dem bereits gesicherten Roharchiv in `4083bb8` bereitgestellt:

```bash
OPENBLAS_NUM_THREADS=1 python tools/lumo_kart_art/review/derive_kupferpfeil_sections.py \
  --capture-dir /absolute/evidence/original27-renderarrays \
  --r03-spec assets/kart/production/tail_passage/r03_driver_clearance.json \
  --output /absolute/candidate/kupferpfeil_component_v1.json
```

Der erste spätere Blender-Lauf muss eine eigene Ausgabe außerhalb des Quellcheckouts verwenden:

```bash
blender -b -t 1 --python-exit-code 1 \
  --python tools/lumo_kart_art/karts/build_fleet.py -- \
  --only kupferpfeil \
  --component-profile tools/lumo_kart_art/karts/profiles/kupferpfeil_component_v1.json \
  --output-root /absolute/candidate/kupferpfeil-profile-v1 --skip-preview
```

Der Kandidatenpfad verhindert im CLI und im eigentlichen `build()` eine Ausgabe im Quellrepository und eine Flutter-Rückschreibung. Die Ausgabe wird als `AUTHORED_CANDIDATE_UNVERIFIED` gekennzeichnet. Zum Originalvergleich kann derselbe Generator ohne Komponentenprofil in eine andere getrennte Ausgabe schreiben. Die freigegebene Engine bleibt exakt Godot 4.6.3; das bisherige Problem der Importkompression muss auch am tatsächlichen Kandidatenprofil gebunden geprüft werden.

## Sitzauflage bleibt eine eigene Aufgabe

Der aktuelle Sitzadapter erreicht seine alte Auflagenmessung wegen des nicht vorhandenen `is_r02()`-Pfads nicht. Die Methode misst außerdem nur gegen `SeatAnchor.y`, nicht gegen tatsächliche Polsterdreiecke. Der unabhängig gelesene Originalrig besitzt zwar `Pelvis`, dessen tatsächliche Gewichte erfüllen aber die dort verlangte Auswahl nicht. [Der gesicherte Originalskin-Befund](https://github.com/Ullmann27/lumo-godot/blob/7cf0ed62/docs/evidence/kart-driver-clearance-round3-20261130/ORIGINAL_SEAT_SKIN_SELECTION.md) dokumentiert diese zusätzliche Anschlusslücke.

Dieser Komponentencommit öffnet das alte Gate nicht und verschiebt den Fahrer nicht. Eine neue nicht mutierende Messung muss die echten tragenden Polsterflächen gegen die tatsächliche Becken-/Oberschenkelhaut erfassen. Erst diese Prüfung zusammen mit vollständigem BVH, Hand-/Fußkontakten, Material-/LOD-Belegen und bestandenem Modellvergleich kann den Kupferpfeil-Kandidaten bestätigen. Die gesamte Flottenkorrektur und die vollständige doppelte Anbieterabnahme bleiben darüber hinaus offen.
