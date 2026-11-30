# LUMO Kart: Quellstand, Start und Abnahme

Stand dieser Integrationsprüfung: 29. November 2026. Dieses Dokument beschreibt
die reproduzierbare Prüfkette. Es ist keine visuelle Freigabe und kein Nachweis
von 60 Bildern pro Sekunde auf einem Fold7.

## Verwendete Quellen und parallele Arbeiten

Die Qualitätsänderungen entstehen auf dem isolierten Zweig
`feature/apex-tiefenrausch-20261129`. Die vorhandenen fremden Arbeitsverzeichnisse
wurden ausschließlich gelesen. Lern-App, Schreibtrainer, Journal, Signierung und
Produktionszweig wurden durch die Infrastrukturarbeit nicht verändert.

| Quelle | Beobachteter Stand | Bedeutung |
| --- | --- | --- |
| Historischer geprüfter Godot-Ausgangspunkt | `76e9da9c572ddfdb050a7e5f7da3479cf8086515` | Ausgangsinformation aus dem Auftrag; alte Belege gelten nicht als Test des neuen Kandidaten. |
| Baseline des isolierten Arbeitszweigs | `1f99f7c5fd15ae80ade3bc31cdffda7ec5e14060`, Tree `d59c577ea07f01e4262d95202ef5efaa4be29a13` | Fester Ausgangspunkt der Änderungen und aller Asset-Hashvergleiche. |
| Sauberer Remote-Clone zur Asset-Wiederherstellung | `c8c1ed222f73496290fbb4e0a3a24e13689586a4`, Tree `a1636a88bb5da07312c04785f6181c8ac6bbf8e3` | Lieferte fehlende Blobs; übernommen wurden ausschließlich Dateien mit dem von der festen Baseline erwarteten Git-Hash. |
| Remote-Basis vor Veröffentlichung | `53b3b16af11e4f109c01c5b434c01f1d5408f042` auf `refresh/lumo-nextgen-20261129` | Die elf bereits bearbeiteten Gameplay-Dateien sind gegenüber der Ausgangsbasis bytegleich; neue Änderungen können darauf übernommen werden, ohne spätere Fremdänderungen anderer Dateien zurückzusetzen. |
| Parallel bearbeitetes Godot-Repository, 15:31 UTC | `6ea6be19da6595efbf3aa991e2e1233d17aceee9` auf `refresh/lumo-nextgen-20261129` | Beweglicher Fremdstand; vor einer späteren Integration erneut vergleichen. |
| Parallel bearbeitetes Flutter-Repository, 15:31 UTC | `a2ca9fe09ecb345f7c0722c98819fb21af4d5b01` auf `refresh/lumo-nextgen-20261129` | `0.15.20+2103`; `config/godot-source.json` nennt `c8c1ed222f73496290fbb4e0a3a24e13689586a4` und Engine `4.6.3`. |

Die aktuelle Baseline-Commitdatei wurde zusätzlich mit dem Git-Objekt-Header
erneut SHA-1-gehasht. Der berechnete Hash stimmt mit der genannten Commit-ID
überein. Der isolierte Arbeitsstand enthält vor der Veröffentlichung weitere
Quelländerungen; deshalb gehören Commit-ID und Quellhashliste in jeden neuen
Prüfbericht. `run_acceptance.py` erledigt dies für seine Prüfläufe.

`OPUS_NEXT.md` aus dem sauberen Remote-Clone enthält historische Oktoberstände,
einschließlich ausdrücklich als nicht fertig gekennzeichneter visueller Arbeit.
Diese Angaben ersetzen weder den aktuellen Flutter-Pin noch aktuelle Laufproben.

## Verbindliche Engine und Renderer

Verwendet wird **Godot `4.6.3.stable.official.7d41c59c4`**. Das entspricht der
vorhandenen Exportpipeline und dem nativen Flutter-Host
`org.godotengine:godot:4.6.3.stable`. Das Linux-Archiv ist:

```text
https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_linux.x86_64.zip
SHA-256: d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3
```

Ein anderswo installiertes `godot` kann eine andere Version haben. Der
Prüf-Wrapper lehnt deshalb jede andere vollständige Versionskennung ab. Auf dem
untersuchten Arbeitsplatz meldete `/usr/local/bin/godot` Version 4.7.2 und wurde
für diesen Auftrag nicht verwendet.

Die Projektkonfiguration unterscheidet Forward Plus für Desktop, Mobile für
Mobilgeräte und OpenGL Compatibility für Web. Die neue Rendererprüfung verwendet
auf Ubuntu 24.04 ausdrücklich OpenGL Compatibility mit Mesa-Software-Rendering
und **1280 × 720**. Dies prüft die tatsächliche Szene dieses Rendererpfads. Es
misst weder den Android-Mobile-Renderer noch native 4K-Qualität oder Fold7-FPS.
Godot `--headless` liefert einen Dummy-Renderer und keine Bildabnahme.

## Assets exakt wiederherstellen

Ein vollständiger normaler Git-Checkout benötigt diesen Reparaturschritt nicht.
Er ist für den untersuchten, unvollständigen Cloud-Checkout gedacht. Das Werkzeug
vergleicht Dateien mit `git ls-tree` der festen Referenz und dem vollständigen
Git-Blob-Hash einschließlich Objektheader. Vorhandene abweichende Dateien werden
gemeldet und niemals überschrieben. Gameplay-Quellen werden nicht kopiert.

```bash
python3 tools/quality_refresh/restore_runtime_assets.py \
  --source /pfad/zu/einem/vollstaendigen/lumo-godot-checkout \
  --prefix assets/kart/ \
  --prefix assets/characters/ \
  --prefix assets/fonts/ \
  --prefix assets/audio/ \
  --prefix scenes/ \
  --prefix icon.svg \
  --report /tmp/lumo-asset-restore.json
```

Die Berichte `evidence/production_asset_restore.json` und
`evidence/kart_scene_asset_restore.json` dokumentieren erfolgreiche, bytegenaue
Wiederherstellungen. Die vorherigen `asset_restore.json` und
`font_restore.json` sind ausdrücklich unvollständige Zwischenstände. Alle
24 vorhandenen Fleet-Fahrzeughüllen sowie Original-Lumo, Aurora-Modelle,
vorhandene Meshy-Hüllen, Fahrzeugteile, Szenen und Nunito-Schriften wurden aus
vorhandenen Projektquellen hergestellt. Es wurden keine Ersatzmodelle erzeugt
oder neue Fremdasset-Lizenzen behauptet. Die vorhandenen Herkunftsdateien bleiben
maßgeblich.

## Lokal starten und mathematische Prüfungen ausführen

Auf einem Rechner mit funktionierendem Renderer und ausreichend Speicher:

```bash
export LUMO_GODOT_BIN=/pfad/zu/Godot_v4.6.3-stable_linux.x86_64
"$LUMO_GODOT_BIN" --version

python3 tools/quality_refresh/run_acceptance.py \
  --godot "$LUMO_GODOT_BIN" \
  --output /tmp/lumo-reference-check \
  --import-project \
  --case 'kart_reference_quality_regression.gd:[ReferenceQuality] PASS' \
  --timeout 900

"$LUMO_GODOT_BIN" --path .
```

Der normale Start verwendet die bestehende Boot-Szene und die bestehende
Spieleauswahl. Der Wrapper setzt für Tests einen separaten `XDG_DATA_HOME` und
verändert keine vorhandenen Spielstände. Er führt den bereits vorhandenen
strengen `tools/run_godot_probe.py` aus: Fehlerausgaben, nicht erfolgreiche
Prozessenden, Zeitüberschreitungen oder fehlende Erfolgsmarker sind Fehler.
Veränderte Gameplay-Quellen während eines Prüflaufs machen den Bericht ungültig.

Für reine Skriptprüfungen ohne Anwendungs-Autoloads kann ein separater kleiner
Prüfkontext erstellt werden. Dabei behalten Quellpfade ihre `res://`-Adresse;
Quelldateien werden verlinkt, Importoptionen kopiert und Abhängigkeiten erfasst.

```bash
python3 tools/quality_refresh/prepare_minimal_harness.py \
  --output /tmp/lumo-reference-minimal \
  --entry scripts/tests/kart_reference_quality_regression.gd

"$LUMO_GODOT_BIN" --headless --path /tmp/lumo-reference-minimal \
  --script res://scripts/tests/kart_reference_quality_regression.gd
```

Diese reduzierte Ausführung ersetzt keine echte Runde, Fahrzeugoberflächenprüfung
oder Integration mit Autoloads. Ein unvollständiger Ressourcenimport kann auch
einen kleinen Prüfkontext blockieren.

## Rennaufnahmen und Herausforderungen

`scripts/tests/kart_reference_runtime_capture.gd` ist der vereinbarte Eintritt
in die reale Spielszene. Der Workflow erwartet den Marker
`[ReferenceRuntime] PASS`, einzelne PNG-Aufnahmen und die zum Lauf gehörenden
Messdateien. Die Teile werden getrennt gestartet:

| `--part` | Gegenstand |
| --- | --- |
| `apex_lagune` | Vollständige Runde der neuen Küstenstrecke. |
| `tiefenrausch` | Vollständige Runde mit Spirale, Sprung, Beschleunigung und Looping. |
| `states` | Gezielte Erfolgs- und Fehlerzustände der Herausforderungen. |
| `legacy` | Einzelprüfungen des tatsächlichen übrigen Streckenkatalogs. |

Beispiel auf einem Linux-Rechner, auf dem ein Xvfb-Display zulässig ist:

```bash
mkdir -p /tmp/lumo-apex-capture /tmp/lumo-apex-video
LIBGL_ALWAYS_SOFTWARE=1 \
xvfb-run -a -s '-screen 0 1280x720x24' \
  "$LUMO_GODOT_BIN" --path . --audio-driver Dummy \
  --rendering-method gl_compatibility --single-threaded-scene \
  --resolution 1280x720 \
  --script res://scripts/tests/kart_reference_runtime_capture.gd -- \
  --part=apex_lagune --capture=/tmp/lumo-apex-capture \
  --video=/tmp/lumo-apex-video
```

Eine vorhandene Testdatei oder ein erfolgreiches mathematisches Modell gilt
nicht als vollständiges Fahrvideo. Dateien, Vollrundenstatus, Erfolgs- und
Fehlerzustände müssen am tatsächlichen Lauf überprüft werden. Ein aus Bildern
erstelltes Video muss seine wirkliche Aufnahmefrequenz ausweisen; Software-GL
ist kein Beleg für die Bildrate des Zielgeräts.

Der vereinbarte Video-Capture speichert bei 60 Physikschritten je simulierter
Sekunde jeden vierten Schritt: 15 JPEG-Bilder je simulierter Sekunde,
`frame_000001.jpg` fortlaufend, dazu `video.json`. Die Bildrate wird nicht aus der
benötigten realen Rechenzeit abgeleitet. Nach dem Lauf erzeugt der Workflow mit
`encode_capture_video.py` eine MP4-Datei. Das Werkzeug verlangt eine lückenlose
Bildfolge und passende Metadaten, prüft mit FFprobe Bildzahl, Auflösung,
Zeitbasis und Dauer, protokolliert SHA-256 für die Bilder und das Video und
entfernt Einzelbilder nur nach erfolgreicher Videoprüfung.

```bash
python3 tools/quality_refresh/encode_capture_video.py \
  --frames /tmp/lumo-apex-video --output /tmp/lumo-apex.mp4
```

## Lumo, Fahrzeugoberflächen und Schweif

Die Capture-Prüfung erzeugt pro tatsächlicher Fahrzeughülle neun Zustände mit
jeweils drei Detailstufen. Ohne `--designs` untersucht sie alle 24 Hüllen aus dem
tatsächlichen Fahrzeugkatalog. Sie exportiert ausgewertete Lumo-Geometrie und
sichtbare Fahrzeugoberflächen sowie ihre Transformationen. Für die Abnahme
folgt eine gesonderte Prüfung dieser Oberflächen mit Blender-BVH.

```bash
"$LUMO_GODOT_BIN" --headless --single-threaded-scene --path . \
  --script res://scripts/tests/kart_tail_fleet_capture.gd -- \
  --output=/tmp/lumo-tail-fleet

blender -b -t 1 --python-exit-code 1 \
  --python tools/lumo_kart_art/review/test_tail_fleet_geometry.py

blender -b -t 1 --python-exit-code 1 \
  --python tools/lumo_kart_art/review/verify_tail_fleet.py -- \
  --samples /tmp/lumo-tail-fleet \
  --output /tmp/lumo-tail-fleet/report.json
```

Für eine begrenzte Diagnose kann der erste Befehl
`--designs=comet,glider,turbo` oder eine einzige Hülle verwenden. Das muss im
Ergebnis stehen. `captures.json` belegt Erfassung und Kontaktprüfungen;
`report.json` enthält die tatsächliche BVH-Auswertung. Ein erfolgreicher Capture
ist keine bestandene Durchdringungsprüfung. Die BVH-Selbstprüfung mit bekannten
Testkörpern prüft das Werkzeug, nicht den Lumo-Kandidaten.

## Automatisierte Rendererprüfung

`.github/workflows/lumo-kart-reference-quality.yml` startet ausschließlich bei
Push auf `feature/apex-tiefenrausch-20261129`,
`feature/apex-tiefenrausch-qa-20261129` oder durch `workflow_dispatch`.
Die vier Jobgruppen sind Mechanik/Zustände, die beiden neuen Strecken als Matrix,
übriger Katalog und Fahrer/Fahrzeug. Jede Gruppe hat ein Zeitlimit von höchstens
60 Minuten. Fehler eines Kurses brechen die anderen nicht ab. Belege werden auch
bei Fehlern hochgeladen. Es gibt nur Leseberechtigungen für Repository-Inhalte;
dieser Workflow veröffentlicht keine APK und verändert keine Pins.

Der zusätzliche QA-Zweig ist keinem Pull Request zugeordnet. Er ermöglicht
gezielte Iterationen der fünf eigenen Jobs, ohne bei jedem Zwischenstand erneut
alle bestehenden PR-Gates zu starten. Ein konsolidierter Kandidat muss vor der
Integration weiterhin sämtliche ursprünglichen PR-Gates bestehen. Läufe
verschiedener Commit-SHAs können parallel laufen; vorhandene Belege werden
nicht durch Abbruch eines Vorgängers verworfen.

`setup_ci.sh` verwendet dieselbe gepinnte Engine und die offiziellen signierten
Ubuntu-Paketquellen wie die bestehende Garagenprüfung. Es läuft ausschließlich
auf einem autorisierten GitHub-Actions-Runner und installiert dort die benötigte
Software. Es darf nicht verwendet werden, um lokale Anzeige- oder
Installationsbeschränkungen zu umgehen.

Die Job-Artefakte tragen die Run-ID und enthalten unter anderem
`SOURCE-COMMIT.txt`, `ENGINE.txt`, `HOST.txt`, Logs und die jeweiligen Ergebnisse.
Eine erfolgreiche Workflow-YAML-Prüfung bedeutet nur, dass diese Konfiguration
statisch konsistent ist. Ein tatsächlicher Run muss separat nachgewiesen werden.

### Beobachtete Ergebnisse der ersten echten Serverläufe

| Kandidat / Lauf | Tatsächlich geprüft | Ergebnis und Grenze |
| --- | --- | --- |
| `08e2799d393363fda63786c1c430251e698f114f`, Run `46280289667` | Vollständiger Godot-Import; Referenzmathematik 3.926; Kursvertrag 1.070; Gegner 133; Schweifbewegungsmodell 7 | Import und diese Quell-/Geometriesuiten bestanden. Rennstart brach anschließend an einem fehlenden `kind` in einer neuen Item-Gefahrenzone ab. |
| `40f370c43177765c317f13e2a62093428bdf0520`, Run `46281277601` | Tatsächliche Szene mit normaler Rennkamera, 32 Zustandsbilder, gültige und ungültige Präzisionssprünge, Wasserfenster sowie Erfolg und Treffer an derselben Haibucht | Diese Zustandsprüfungen liefen ohne Scriptfehler. Der vollständige Looping scheiterte: `loop_count=0`, 22 Rücksetzungen. Der Zustandsjob ist deshalb insgesamt **nicht bestanden**. |
| `08e2799d393363fda63786c1c430251e698f114f`, Driver-Artefakt `15318241364` | 24 tatsächliche Hüllen × 9 Zustände × 3 Detailstufen, insgesamt 648 erfasste Posen | Erfassung bestanden; BVH-Auswertung meldete 1.201 Befunde. Keine Freigabe der sichtbaren Schweifabstände. |

Die Beobachtungen beziehen sich ausschließlich auf die genannten Kandidaten.
Nachfolgende Fehlerkorrekturen benötigen neue Läufe. Die ursprünglichen
Artefakte sind unter den jeweiligen GitHub-Actions-Läufen abgelegt; JSON-Belege
und Herkunftszuordnung liegen zusätzlich unter `evidence/`. Die Zustandsbilder
wurden mit OpenGL Compatibility / `opengl3` / Mesa llvmpipe in 1280 × 720
aufgenommen. Der erste Capture-Bericht las beim Feld `rendering_method` den
Projektstandard `forward_plus`; dieses Feld beschreibt dort den CLI-Override
nicht korrekt. Treiberkennung, Runnerbefehl und Herkunftsnotiz gehen dieser
unkorrekten Einzelangabe vor.

## Flutter-Integration und signierte Android-APK

Die ausgelieferte App ist das Flutter-Projekt `Ullmann27/lumo-lernen`. Sein
`config/godot-source.json` pinnt einen konkreten Godot-Commit; die aktuelle
Integration nutzt Flutter 3.44.9 und Godot 4.6.3. Der alleinige Godot-Android-Export
mit Paket `dev.ullmann.lumo3d` ist eine getrennte Anwendung und kein Update der
Flutter-App `dev.ullmann.lumo.lumo_lernen.coachpreview`.

Nach bestandenen Quell- und Laufzeitprüfungen erfolgt die Integration auf einem
eigenen Flutter-Zweig: aktuellen Parallelstand vergleichen, exakten neuen
Godot-Commit pinnen, Version und vorhandene Buildaufträge konsistent erhöhen und
die bestehende Kette `.github/workflows/lumo-intelligence-2-0.yml` beibehalten.
Die vollständigen Flutter-Tests, nativen Verträge, Godot-Gates,
APK/PCK-Provenienz, Paketidentität, Signatur, ARM64-/16-KB-Prüfungen,
Datensicherung, Updateprüfung und echte Android-Tour bleiben verbindlich.
Ein einzelner Kart-Rendererlauf ersetzt diese Kette nicht.

Die geltenden Flutter-Projektanweisungen verlangen danach eine neue signierte
ARM64-Test-APK mit überprüftem direktem Download, Version, Commit, Godot-Revision,
Signaturfingerprint und SHA-256. In dieser Infrastrukturarbeit wurde noch keine
solche APK gebaut oder veröffentlicht. Ein alter Build darf nicht als neuer
Kandidat ausgegeben werden. Der Produktionszweig bleibt geschützt.

## Tatsächlich beobachtete lokale Grenzen

Die dokumentierten lokalen Importversuche sind **nicht bestanden**. Der letzte
gezielte Versuch enthielt nur `fleet/comet.glb` mit ungefähr 491 KB, keine
Gameplay-Skripte und keine Autoloads. Auch dieser Prozess endete nach 2,233 s mit
Rückgabecode `-9` (`SIGKILL`). Der auslösende Systemgrund wurde nicht verifiziert;
Speichermangel ist damit nicht als bewiesene Ursache zu bezeichnen. Vollimport
und kleinere Fahrzeugprüfkontexte wurden ebenfalls beendet. Nach diesem Befund
wurden keine weiteren unveränderten Importversuche gestartet.

Der vorhandene lokale Xvfb konnte keine lokalen Listening-Sockets anlegen. Es
existiert aus diesem Arbeitsplatz keine erfolgreiche Rendereraufnahme. Der
Systemzustand und die unveränderten Diagnose-Logs stehen unter
`evidence/environment_snapshot.json` und
`evidence/local_import_diagnostics/`. Sie sind Umgebungsdiagnosen, keine
Kandidatenfreigabe. Verfügbar sind Godot 4.6.3, Blender 4.3.2 und FFmpeg 7.1.5;
ein Fold7 und ein ausführbarer Android-Emulator wurden hier nicht festgestellt.

Offen bleiben bis zu positiven tatsächlichen Ergebnissen: beide Rennvideos,
vollständige Runden und der Looping im Spiel, sichtbare
Fahrzeugabstände über den gesamten Katalog, native Android-Bedienung,
Dauerlauf-/Speicher-/Bildzeitmessungen auf dem Zielgerät und die signierte
integrierte APK. Desktop- und Headless-Berichte dürfen nicht als Fold7-Messung
beschriftet werden.
# Isolierter Flutter-/Android-Buildpfad, erneut geprüft am 29.11.2026

Die aktuelle Integration wurde an den tatsächlich gelesenen Quellen geprüft:

| Quelle | Festgestellter Stand |
| --- | --- |
| Flutter `refresh/lumo-nextgen-20261129` | `89d7a4fa3b95845325698e02bbca79c10a597c13` |
| Flutter `main` | `b24474875fe6eb02d4de01030eab9fa4a4aa6007` |
| Godot-Pin des aktuellen Flutter-Refresh | `a67345d72a5c055d56fa4447c964a02deddc564e`, Engine `4.6.3` |
| Godot-Pin des älteren Flutter-Main | `268c9b327a8f81ba08c55e1b4bccd3664ce12f88`, Engine `4.6.3` |
| Flutter-Version am Refresh | `0.15.21+2104` |
| Isolierter vorbereiteter Checkout | `/tmp/lumo-kart-quality-flutter`, lokaler Zweig `feature/apex-tiefenrausch-android-qa-20261129`, unveränderte Basis `89d7a4f` |

Der fremde lokale Flutter-Checkout ist weiter auf `c44773cd65726b3493e71205dbbaac2cb5d2f695` mit eigenen Dokumentations-/Paketierungsänderungen. Er wurde nur gelesen. Kein Flutter-Pin wurde durch diesen Kart-Auftrag geändert. Vor dem späteren Kandidaten muss der Refresh-Head erneut gelesen und zwischenzeitliche Arbeit berücksichtigt werden.

## Tatsächliche Paketierung

Die vollständige integrierte App verwendet `scripts/build_unified_apk.sh`. Dieser Weg erzeugt aus dem exakten Godot-Pin mit `scripts/export_embedded_game.py` ein PCK über `--export-pack Android`. Er prüft den Paketheader auf Godot `4.6.3`, dokumentiert dessen SHA-256 und bindet die Datei als unkomprimierte Android-Ressource ein. `scripts/prepare_embedded_games.py` bindet ausdrücklich `org.godotengine:godot:4.6.3.stable` ein. Der Flutter-Host benötigt für diesen PCK-Weg keinen separat gebauten Godot-APK-Host.

Die bestehende vollständige Pipeline `.github/workflows/lumo-intelligence-2-0.yml` verwendet Flutter `3.44.9`, Java `17`, Android-Plattform `36`, Build-Tools `36.0.0`, NDK `28.2.13676358` sowie die SHA-geprüfte Godot-Engine `4.6.3.stable.official.7d41c59c4`. Mit `LUMO_SPLIT_PER_ABI=1` baut sie getrennte ARM64- und x86_64-Pakete; die ARM64-Datei ist das Nutzerpaket, x86_64 dient der installierten Emulator-Tour. Der überprüfte Paketname bleibt `dev.ullmann.lumo.lumo_lernen.coachpreview`, minSdk `24`, targetSdk `36`; der vorhandene Testsignaturschlüssel und die installierten Daten bleiben erhalten. Der in der Pipeline geprüfte Zertifikatsfingerabdruck ist `a6b1ef61bf59db4e0794c742aeb3b5506d130f4d21175c9975140e6acdb80702`.

Die separate Godot-Pipeline `.github/workflows/build.yml` pinnt ebenfalls Engine und offizielle Exporttemplates auf `4.6.3-stable` und installiert sie unter `~/.local/share/godot/export_templates/4.6.3.stable`. Deren eigenständige Android-Konfiguration `dev.ullmann.lumo3d`, Version `0.1.0`, Code `1` ist kein Updatepaket der integrierten Flutter-App. Für die angeforderte Auslieferung ist die vollständige Flutter-Pipeline maßgeblich.

## Nächster konkreter Buildschritt nach erfolgreicher Kart-Abnahme

1. Den frischen Flutter-Refresh-Head in dem eigenen Android-QA-Zweig übernehmen und den tatsächlich vollständig geprüften Godot-Commit feststellen. `609ba1b` ist zum Zeitpunkt dieser Notiz ein laufender Prüfstand, kein freigegebener Pin.
2. Nur auf dem eigenen Android-QA-Zweig `config/godot-source.json` und das Feld `godot_revision` in `config/intelligence-2-0-apk-request.json` auf diesen exakten 40-stelligen Commit setzen. `pubspec.yaml`, beide APK-Auftragsdateien und die Request-Zähler gemeinsam auf eine gegenüber dem dann aktuellen Stand höhere Version aktualisieren.
3. In der Kopie des bestehenden Workflows auf diesem eigenen Zweig den zusätzlichen Push-Zweig und gegebenenfalls dessen vollständige Veröffentlichung nach allen Gates zulassen. Alle vorhandenen Jobs, `needs`-Abhängigkeiten und Prüfungen bleiben bestehen. Der Workflow wird ausschließlich durch eine Änderung von `config/intelligence-2-0-apk-request.json` ausgelöst; ein alleiniger Pin- oder Workflow-Push startet keinen APK-Bau.
4. Vor dem Commit `scripts/verify_test_apk_candidate.py source` und die vorhandenen Export-/Host-Vertragstests ausführen. Für den eigentlichen CI-Bau bleibt der vorhandene Aufruf `LUMO_SPLIT_PER_ABI=1 bash scripts/build_unified_apk.sh` maßgeblich. Die Quelle muss sauber und identisch mit dem Kandidatencommit sein.
5. Vollständige Flutter-Prüfung, native Vertragsprüfung, alle vier Godot-Gruppen, ARM64-/Emulator-Paketidentität einschließlich gleichem PCK, Signatur/16-KB-Prüfung, echte installierte Android-Tour sowie Sicherungs-/Updateprüfungen aus demselben Lauf abwarten. Ein fertiges Paket bei noch laufender oder fehlgeschlagener Tour ist keine Auslieferungsfreigabe.
6. Erst der bestehende Veröffentlichungsjob darf nach allen erfolgreichen Abhängigkeiten ein neues unveränderliches Testrelease erzeugen. Er lädt die öffentliche APK erneut und vergleicht ihre SHA-256. Keine bestehende APK oder fremde Branch-Referenz ersetzen.

Zusätzlicher kleiner Host-Abgleich: `lib/features/kart_friends/kart_friend_ghost.dart` hat derzeit nur 14 benannte Strecken und für andere IDs eine generische Anzeige. Die neuen Kursnamen und die vier bislang nicht benannten Bestandskurse sollten beim eigenen Integrationskandidaten ergänzt werden. Die Dateivalidierung prüft gültige IDs unabhängig von dieser Anzeigetabelle; der Befund ist kein Nachweis einer blockierten nativen Streckenauswahl.

## Abgrenzung bereits vorhandener Android-Belege

Der fremde [2104-Lauf 46280581741](https://github.com/Ullmann27/lumo-lernen/actions/runs/46280581741) hatte beim erneuten Audit die vollständige Flutter-Suite, alle vier Godot-Gruppen, native Verträge und den signierten APK-Bau bestanden. Seine Android-Tour lief noch. Er verwendet Godot `a67345d` und enthält die hier entwickelten Kart-Änderungen nicht. Dieser Lauf belegt den verfügbaren Buildweg, nicht den neuen Spielstand. Ein physisches Fold7 bleibt ungemessen.
