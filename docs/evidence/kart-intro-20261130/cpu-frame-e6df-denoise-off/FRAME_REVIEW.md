# Ein tatsächlicher CPU-Probe-Frame, keine Filmfreigabe

## Identitäten und ausgeführter Umfang

Am 30.11.2026 wurde genau ein zweiter, begrenzter Blender-CPU-Frame aus dem bereits erfolgreich aufgenommenen, unveränderten Original-Szenensnapshot gerendert. Die Ausführung endete um 13:55:51 UTC mit Exit 0. Das unveränderte Bild liegt als `frame.png` neben diesem Bericht.

| Bestandteil | Tatsächlicher Stand |
| --- | --- |
| Native Produktquellen / PCK | `9616e292c468cea6022351d0eae527248b30d3bf` |
| PCK SHA-256 | `4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db` |
| Snapshot-Werkzeuge | `e6dfc3ee34820e87455e0c09e6931263af199ad3` |
| Renderer mit ausdrücklicher Denoising-Option | `994d8660b73b1077a9c6472404d457dbc45d3b56` |
| Snapshot-GLB SHA-256 | `705c52222c4d0d74e215635ab7f18879d1ca54a6b3871121672c65785eb1c0e6` |
| Original-Blender | 4.3.2, CPU, ausführbare Datei SHA-256 `0dfe9af0f3e67643ecf15327fa5e14e7315f61d1a81afdcafe76a71b1918e2b4` |
| Bild | 640 × 360 Pixel, 8 Samples, 2 Threads, `--denoise off` |
| Bilddatei | 458.966 Bytes; SHA-256 `5ce8cbcd24db038a9a22440741a8325be146771e411a8b1f0e234a42de4e4090` |

Die drei Quellidentitäten sind getrennt: Die Produktquellen wurden für diesen Probe-Frame nicht geändert. Der Snapshot enthält die tatsächlichen aus dem 9616-PCK geladenen Originalressourcen; die externen Werkzeuge gehören zu den genannten späteren Autorenständen. Die vollständigen Snapshot- und Quellenbelege liegen im Vorgängerbeleg `../text-snapshot-e6df/`.

## Fehlgeschlagener erster Versuch bleibt erhalten

Der erste Versuch endete mit Exit 1, weil der vorhandene Blender-Build kein OpenImageDenoise enthält. Sein vollständiger Original-Log, die Ausführung, Ressourcenmessungen und das damals verwendete Aufrufskript sind unter `../cpu-frame-e6df-denoiser-red/` erhalten. Der Fehler wurde weder herausgefiltert noch in einen erfolgreichen Versuch umgedeutet.

Die gezielte Korrektur ergänzt ausschließlich eine ausdrückliche Option `--denoise on|off`; der bisherige Standard bleibt `on`. Die zweite Probe verlangte ausdrücklich `off`. Es gab keine Installation und keinen stillen Qualitätswechsel. Ein verrauschter Probe-Frame ersetzt keinen Produktionsrender mit geprüfter Qualität.

## Tatsächlicher Ausführungsnachweis

Der äußere überwachte Lauf dauerte 16,408234203 s. Die innere Renderquittung nennt 14,925335349 s. Der gemessene Höchstwert betrug 1.275.540 KiB RSS; der kleinste währenddessen erfasste verfügbare Systemspeicher betrug 1.660.358.656 Bytes. Exit 0, kein Timeout, keine protokollierte Schrankenverletzung und keine Fehler in der abschließenden strengen Auswertung.

Vor dem Start waren 2.951.970.816 Bytes Systemspeicher verfügbar. Reserviert wurden weiterhin 2 GiB für den Prozess, 128 MiB möglichen zusätzlichen Ausgabespeicher und 512 MiB freie globale Reserve. Der Zeitdeckel blieb 120 s. Keine dieser Schranken wurde für den grünen Versuch abgesenkt. Die drei verwendeten Python-Quellen, der Blender-Binary und alle gebundenen Snapshot-Dateien wurden vor und nach dem Lauf unverändert gehasht.

Die tatsächliche Renderquittung nennt 5.099 Meshobjekte, 142 Blender-Materialien und 18 übertragene TextServer-Textflächen. Das sind Zähler dieser Übertragung, keine Abnahme sämtlicher nativer Materialien. Die Ausgangserfassung nennt 140 Ausgangsmaterialien; der Renderer zählt seine tatsächlich vorhandenen Blender-Materialien getrennt.

`execution.json`, `frame.json`, `resources.json` und `preflight.json` sind die unveränderten ursprünglichen Dateien. Ihr damals noch fehlender Sichtprüfungsstatus `not_supplied` bleibt erhalten. Die nachträgliche tatsächliche Bildprüfung steht separat in `visual-review.json`; sie schreibt die ursprüngliche Ausführungsquittung nicht um. `blender.log.gz` enthält den gesamten ursprünglichen Log verlustfrei; `ARCHIVED_FILES.json` bindet Original- und Archivbytes.

## Tatsächliche Sichtprüfung

Das unveränderte PNG wurde nach Abschluss geöffnet und angesehen. Sichtbar sind drei unterschiedliche eigene Fahrzeuge in Grün, Blau und Orange auf dem Brückenabschnitt der Windwerk-Szene. Fahrbahn, seitliche Träger und das darüberliegende Stahlgerüst bilden eine nachvollziehbare räumliche Komposition. Dieser Frame belegt, dass aus den übertragenen Originalressourcen tatsächlich ein Bild entstanden ist.

Für einen hochwertigen Vorspann genügt dieses Bild nicht: Fahrbahn und Fahrzeuge erscheinen sehr dunkel; das Rauschen der acht Samples ist deutlich sichtbar und verdeckt feine Oberflächen- und Fahrerdetails. Das blaue und orange Fahrzeug liegen im Bild auffällig nah beieinander. Aus dieser kleinen Einzelaufnahme lassen sich weder tatsächliche Kollisionsfreiheit noch korrekte Fahrer-/Fahrzeugorientierung oder Sitz-/Handkontakt verbindlich ableiten. Dafür bleiben die unveränderten geometrischen Prüfungen und geeignete zusätzliche, gesondert freigegebene Ansichten erforderlich.

Ein Einzelbild beweist keine Drift-, Überhol- oder Kamerabewegung. Die Originalshader-Gleichungen wurden innerhalb des dokumentierten Übertragungsumfangs übernommen; Cycles, seine Beleuchtung/Farbabbildung sowie die ausdrücklich dokumentierten Unterschiede bei Rasterung, `fwidth` und transparentem Mischen sind keine native Godot-Pixelreferenz. `native_raster_equivalent` und `full_movie_accepted` bleiben deshalb ausdrücklich `false`.

## Verbleibende Arbeit

Vor einer Filmfreigabe müssen unter anderem Belichtung und endgültige Bildqualität, orientierte Fahrer und Fahrzeuge, sichere Fahrzeugabstände, mehrere echte Streckenabschnitte, zeitlich zusammenhängende Drift-/Überholabläufe, individuelle Motorsounds mit Gangwechseln und Musik sowie Offline-Dekodierung, Skip-Zeitpunkt und Bild-/Tonübergang im tatsächlichen Hoststart geprüft werden. Keine dieser Freigaben wird aus diesem einzelnen Bild abgeleitet. Es wurde anschließend kein weiterer Frame gestartet.
