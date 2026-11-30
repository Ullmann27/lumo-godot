# Vollständiger gepackter Flottenvergleich: 9616 und PR 248

Dieser isolierte Diagnosecheckpoint bewahrt den unveränderten vollständigen Capture und den unveränderten strengen Blender-BVH-Prüfer. Er aktiviert weder neue Geometrie noch den Adapter in der Produktion.

## Gebundener Umfang

- Basis: 9616e292c468cea6022351d0eae527248b30d3bf, Tree 52cad126b397c48ee0cba916d00aaa2f2acaf3e0.
- Einzige Produktcodevariante: PR 248 / 0281237fa0a025ab855e4ccf6c465c582f9727ee, Animationsadapter.
- Vorhandenes PCK: 479107220 Byte, SHA-256 4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db.
- 118 aktuelle Originalressourcen; 117 bytegeprüfte lokale Gitblobs und der separat aus genau 9616 gelesene Kupferpfeil. Kein Modell wird neu erzeugt.
- 24 Designs × 9 Originalposen × 3 LODs = 648 eindeutige Samples. Alle 34320 Originaldreiecke bleiben im vollständigen Fahrer-/Karosserietest.
- Godot 4.6.3, Binary-SHA-256 f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3.
- Unveränderter BVH-SHA-256 2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c.

## Aufruf und Nachweise

Die kleine äußere Vorbereitung mountet die unveränderten Rawressourcen und Probequellen über das vorhandene PCK. Der separate Node-Installer prüft Rohbytes UND die tatsächlich geladenen Scriptquellen. Anschließend delegiert er einmalig an das unveränderte originale SceneTree-_run. Reduzierende Design-/Posen-/LOD-Argumente sind ausgeschlossen. Die Original-Importremaps werden mitgesichert.

Die sequenziellen Befehle lauten:

```bash
python3 fleet_runner.py prepare
python3 fleet_runner.py binding --case baseline
python3 fleet_runner.py capture --case baseline
python3 fleet_runner.py bvh-selftest --case baseline
python3 fleet_runner.py bvh --case baseline
python3 fleet_runner.py binding --case root-bound
python3 fleet_runner.py capture --case root-bound
python3 fleet_runner.py bvh-selftest --case root-bound
python3 fleet_runner.py bvh --case root-bound
```

Der Runner ist eine ausdrücklich lokale, quellgebundene Diagnose für die protokollierten vorhandenen Pfade. Die Quellkopien unter root-binding-review-20261130 und die ursprünglichen Gitobjekte sind Voraussetzungen. Ein vorbereiteter Pfad wird nicht überschrieben. Jeder Versuch, jede zulässige Starterkorrektur und jeder Originalexit bleiben gesondert erhalten.

Vor und nach jedem Lauf werden PCK, Engine, Blender, Overlay, Originaltools, Matrixvertrag und Starter gehasht. Die vollständige Matrixprüfung bindet zusätzlich sämtliche ausgegebenen Skindateien und sichtbaren Meshpositionen; sie ersetzt den BVH nicht. Ein BVH-FAIL bleibt auch als äußerer Nichtnull-Exit erhalten.

## Ressourcen und tatsächlicher Status dieses Zwischencheckpoints

Die ausdrücklich strengere Prozesskappe beträgt 1536 MiB PSS. Zusätzlich bleiben 512 MiB neue Capture-Ausgaben und ein echter globaler RAMboden von 1 GiB reserviert. Zulassung verlangt deshalb mindestens 3 GiB beobachtetes MemAvailable; aktuelle PSS, konservativ anrechenbarer privater Speicher, Ausgaben und freier Platz werden alle 0,5 Sekunden beobachtet. Diese Abtastung schließt kürzere unbeobachtete Spitzen nicht aus. Ein Ressourcenstopp ist ein Infrastrukturblock und kein Geometrie-PASS.

17 tatsächliche kleine Budget-/Prozesszustandsprüfungen bestanden. Die erste kurze Starterprobe erkannte einen String-Typinferenzfehler im neuen Bootstrap; dieser Versuch und die alte Vorbereitung sind erhalten. Die zweite begrenzte Engineprobe bestätigte alle 118 Ressourcen und die geladenen Originalquellen ohne Enginefehler. Der vollständige Basiscapture läuft zum Zeitpunkt dieses Zwischencheckpoints. Ein vollständiger BVH-Bericht liegt zu diesem Zeitpunkt noch nicht vor.

## Historischer Befund bleibt getrennt

Die frühere Aufnahme mit 648 betroffenen Samples / 2457 Fehlerkategorien verwendete den älteren get_faces-Capture und einen früheren Kupferpfeilstand. Dieser historische Nachweis wird nicht überschrieben und ist keine neue 9616-Messung. Der aktuelle Vergleich verwendet in beiden Varianten denselben surface_get_arrays-Capture und dieselben 118 aktuellen Ressourcen. Eine Änderung zwischen diesen beiden neuen Varianten kann deshalb gezielt untersucht werden.

Dies ist keine neue frische Providerabnahme, keine Android-/Rasterabnahme und keine Gesamtfreigabe. Das PCK wird nicht erneut exportiert; Pin, Signatur, Produktionsressourcen und APK bleiben unverändert.
