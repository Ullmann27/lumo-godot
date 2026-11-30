# LUMO Kart: Builds, Start und überprüfbare Nachweise

Stand: 29.11.2026. Dieses Dokument beschreibt den tatsächlichen Prüf- und Integrationsweg. Der Gesamtauftrag ist weiterhin offen: vollständige visuelle Referenzabnahme, alle Fahrzeughüllen und Animationen, die neue integrierte APK sowie reale Fold7-Messungen sind noch nicht abgeschlossen. Frühere lokale Wiederherstellungen und Prüfversuche bleiben im [historischen Dokument des Stands eeec](https://github.com/Ullmann27/lumo-godot/blob/eeecdc98c296a49179db259e8b8ec3f3ed176db4/docs/quality_refresh/BUILD.md) nachvollziehbar; dort genannte temporäre Checkouts sind keine Voraussetzung dieses Buildwegs.

## Verbindliche Versionsbezüge

| Bestandteil | Tatsächlich gelesener oder geprüfter Stand |
| --- | --- |
| Integrierter Godot-Zwischenstand | Vollrennen/21 Zustände auf `4ce5a11c18e406ce9aa830e2c1240ba230ae04e9`, [Run 46306611283](https://github.com/Ullmann27/lumo-godot/actions/runs/46306611283); gezielte Integrationskorrekturen auf `0eb7ebda7e499f4fc2d7e9f7a2783968cd25b4c6`, [Run 46309284975](https://github.com/Ullmann27/lumo-godot/actions/runs/46309284975) |
| Zugehörige Engine | Godot `4.6.3.stable.official.7d41c59c4` |
| Offizielles Linux-x86_64-Enginearchiv | SHA256 `d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3` |
| Eigener Flutter-Integrationszweig | `feature/apex-tiefenrausch-android-qa-20261129`, Paketvertragsstand `f45ed26c74d4d450b7e81dac15625f6e94750af3` |
| Tatsächlich geprüfter Flutter-Quellstand | `8505ad23103e44896a3db0d34f7039f70e96c848`; [Run 46299102265](https://github.com/Ullmann27/lumo-lernen/actions/runs/46299102265) |
| Flutter-Pin, bisher unverändert | Godot `a67345d72a5c055d56fa4447c964a02deddc564e`, Engine `4.6.3` |
| Noch unveränderte Paketversion | `0.15.21+2104`; kein neues Kart-APK aus diesem Auftrag ausgeliefert |
| Fremder Godot-Refresh, erneut nur gelesen um 20:27 UTC | `f53f28ce772521a67fe707e29136048897a696e9` |
| Fremder Flutter-Refresh, erneut nur gelesen um 20:27 UTC | `f2ced55480bf893e5422dc5fd10e303be5e67ddc` |

Der Godot-Referenzcommit `76e9da9c572ddfdb050a7e5f7da3479cf8086515` ist ein historischer Ausgangspunkt. Er wird nicht als aktueller Integrationspin oder neuer Laufzeitnachweis ausgegeben. Die aktuelle Einzelabnahme steht in [CURRENT_ACCEPTANCE.md](CURRENT_ACCEPTANCE.md); Streckenidentität und Einzelstatus stehen in [TRACK_CATALOG.md](TRACK_CATALOG.md).

## Vollständigen Godot-Stand starten

Einen vollständigen Checkout des angegebenen Git-Commits verwenden. Assets, Szenen, Skripte und Importoptionen stammen gemeinsam aus diesem Commit. Die früher für die begrenzte Arbeitsumgebung erzeugten sparsamen Quellen-Harnesses sind keine eigenständigen Spielpakete.

```bash
git clone https://github.com/Ullmann27/lumo-godot.git lumo-kart-review
cd lumo-kart-review
git checkout --detach 0eb7ebda7e499f4fc2d7e9f7a2783968cd25b4c6
godot --version
godot --headless --editor --path . --import
godot --path . --rendering-method gl_compatibility --resolution 1280x720 res://scenes/games/kart_island.tscn
```

Der verwendete Godot-Aufruf muss die oben genannte 4.6.3-Version liefern. Ein Parserlauf mit einer anderen Engine ist kein Ersatz. Im vorhandenen Kartmenü sind Apex-Lagune, Tiefenrausch und die 18 Bestandsstrecken Teil desselben Katalogs. Garage, Fahrzeugauswahl und bestehende Spielstände bleiben im vorhandenen System.

Für den reproduzierbaren Linux-CI-Weg richtet [setup_ci.sh](../../tools/quality_refresh/setup_ci.sh) die gepinnte Engine, Xvfb und die benötigten Werkzeuge ein. Der eigene [Qualitätsworkflow](../../.github/workflows/lumo-kart-reference-quality.yml) enthält vollständigen Import, die tatsächlichen Quellen-/Weltprüfungen, beide neuen Vollrennen, alle 18 Bestandsrennen, die wesentlichen Erfolgs-/Fehlerzustände und den gesonderten Flottentest. Seine Jobs sind zeitlich begrenzt; ein Fehler bleibt auch dann rot, wenn die zugehörigen Bilder und Clips erfolgreich gesichert wurden.

## Rennnachweise reproduzieren

Der Laufzeit-Harness verwendet den tatsächlichen Spielcontroller, die aufgelöste Weltgeometrie und die Produktions-Rennkamera. Ein deterministischer Testpilot liefert Eingaben. Das ist eine automatische Funktionsprobe, keine menschliche Bewertung von Spielspaß.

Beispiel für die vollständige Apex-Fahrt mit Rohbildern:

```bash
mkdir -p quality-proof/apex/captures quality-proof/apex/video
python3 tools/run_godot_probe.py --timeout 2400 --required '[ReferenceRuntime] PASS' \
  --log quality-proof/apex/race.log -- \
  xvfb-run -a -s '-screen 0 1280x720x24' godot --path . --audio-driver Dummy \
  --rendering-method gl_compatibility --single-threaded-scene --resolution 1280x720 \
  --script res://scripts/tests/kart_reference_runtime_capture.gd -- \
  --part=apex_lagune "--capture=$PWD/quality-proof/apex/captures" \
  "--video=$PWD/quality-proof/apex/video"
python3 tools/quality_refresh/encode_capture_video.py \
  --frames quality-proof/apex/video --output quality-proof/apex/apex_lagune.mp4
```

Für Tiefenrausch wird `--part=tiefenrausch` verwendet, mit eigenem Ausgabeordner. `--part=legacy` prüft alle 18 Bestandsstrecken, `--part=states` die im jeweiligen Quellstand definierten gezielten Zustände. `--part=harbor` und `--part=rivals` erlauben begrenzte Diagnosen derselben realen Systeme.

`--part=tiefenrausch_hitches` führt zwei vollständige Mine-Runden mit einem tatsächlichen 100-ms-Schritt bei jedem 17. Simulationsschritt aus. Es werden keine festen Videofps für diesen Lauf behauptet. Der eng begrenzte Fehlerfall ist Bestandteil der Prüfung von Lücken, Checkpoints, Looping und hoher Geschwindigkeit; er ersetzt keine Messung realer Gerätebildzeiten.

Der Wrapper verlangt erfolgreichen Exit, den tatsächlichen PASS-Marker und ein fehlerfreies Engineprotokoll. Fehlgeschlagene bzw. unvollständige Läufe werden nicht durch ein vorhandenes PNG oder einen erfolgreichen Encoder umgedeutet.

### Bedeutung der Videos und Messwerte

Die normalen Ganzrundenclips werden in unveränderter Rennkamera mit **15 Bildern pro simulierter Sekunde** erzeugt. Die Physik läuft dabei deterministisch mit 60 Simulationsschritten pro Sekunde. Software-Rendering kann dafür erheblich länger als Echtzeit brauchen. Die Videobildrate ist deshalb **kein Nachweis von 15 oder 60 FPS auf einem Gerät**. Beide ausgelieferten r2-MP4s sind **ohne Ton**; ffprobe bestätigt jeweils einen H.264-Videostream und keine Audiospur. Die Bildaufnahme und Dummy-Audioausgabe belegen keine hörbare Klangmischung.

Jede PNG-Aufnahme erhält ein eigenes Frame-JSON mit tatsächlichen Pixelmaßen, Renderer, Grafikprofil, Kameratransform und Renderzählern. Gestellte Referenzvergleichsansichten werden von der durchgehenden Fahrt getrennt beschriftet. Original-PNGs werden zur Sichtprüfung nicht retuschiert. Renderzähler, manuell fortgeschrittene CPU-Skriptschritte und ein Headless-Durchlauf werden nicht als GPU-Bildzeiten ausgegeben.

Die x5-Messung verwendet für normale Referenz und Sonderbeschleunigung identische, vollständig abgeschlossene **250-ms-Fenster aus tatsächlichem Weltweg und Zeit** nach mindestens 250 ms stabiler Qualifikation. Boosts, Aufholeffekte, Drift, Bremsen, Kontakte, Flug und Landungsübergänge sind für die normale Referenz ausgeschlossen. Der ältere unqualifizierte Momentanpeak bleibt als Diagnose erhalten. Bewegungswerte werden nicht auf den gewünschten Quotienten gekappt. Der aktuelle wiederholte Hitchlauf misst `239.721363425255 / 47.9702179431915 = 4.99729569102946`; der Gatebereich bleibt `4.97..5.03`.

## Vorbereiteter Flutter-/Android-Weg

Die ursprüngliche App-Paketierung wird erhalten. Maßgeblich ist [scripts/build_unified_apk.sh](https://github.com/Ullmann27/lumo-lernen/blob/b6e8dfe0abc0c47d06fa084da718307f32da1873/scripts/build_unified_apk.sh), zusammen mit [scripts/export_embedded_game.py](https://github.com/Ullmann27/lumo-lernen/blob/b6e8dfe0abc0c47d06fa084da718307f32da1873/scripts/export_embedded_game.py). Der Export erzeugt das PCK aus dem exakten Pin über `--export-pack Android`, prüft seinen Engineheader und dokumentiert seine SHA256. Der Host bindet `org.godotengine:godot:4.6.3.stable` ein.

Der eigene Flutter-Zweig ergänzt die fehlenden Anzeigenamen auf den tatsächlichen Katalog von 20 Strecken. **81 bestehende Flutter-Host-/Speicher-/UI-Tests und 151 native Export-/SDK-Vertragstests sind im angegebenen Lauf bestanden.** Die Flutter-Analyse meldet 0 Fehler, aber 5 Warnungen und 306 Hinweise; sie ist nicht warnungsfrei. Die Tests verwenden die bestehenden Grenzen für nicht fatale Hinweise/Warnungen.

Das tatsächliche Godot-4.6.3-AAR wurde heruntergeladen, gegen sein veröffentlichtes Maven-SHA1 und seine konkreten Bibliotheken geprüft. ARM64- und x86_64-ELF-Segmente erfüllen dabei 16-KB-Ausrichtung. Der installierte API-36-SDK- und Build-Tools-Weg wurde ebenfalls ausgeführt. Die vollständigen Originalberichte und deren Grenzen stehen im [Android-Vorprüfungsbericht](https://github.com/Ullmann27/lumo-lernen/blob/b6e8dfe0abc0c47d06fa084da718307f32da1873/docs/quality_refresh/ANDROID_PREFLIGHT.md).

Diese Vorprüfung baut noch kein neues PCK oder APK und startet keine neue App auf Android. Sie ändert den bisherigen Godot-Pin nicht.

### Verbindliche Paketparameter

| Parameter | Bestehende Pipeline |
| --- | --- |
| Flutter / Java | 3.44.9 / 17 |
| Android-Plattform / Build-Tools | 36 / 36.0.0 |
| NDK | 28.2.13676358 |
| Engine und Android-AAR | Godot 4.6.3 / 4.6.3.stable |
| Paketname | `dev.ullmann.lumo.lumo_lernen.coachpreview` |
| minSdk / targetSdk | 24 / 36 |
| ARM64-Nutzerpaket | `arm64-v8a` |
| Separates Tourpaket | `x86_64`, gleiche Version und gleiches PCK |
| Zertifikats-SHA256 | `a6b1ef61bf59db4e0794c742aeb3b5506d130f4d21175c9975140e6acdb80702` |

Der getrennte Godot-APK-Host mit Paketname `dev.ullmann.lumo3d` ist kein Updatepaket der integrierten Flutter-App. Für die Nutzerlieferung ist die vollständige Flutter-Pipeline maßgeblich.

### Nächster tatsächlicher APK-Bau

1. Den frischen fremden Refresh-Stand erneut nur lesen und die vollständig geprüfte eigene Kandidatenquelle auswählen. Unfreigegebene R02-GLBs und deren isolierte Reviewhooks werden nicht versehentlich aus einer Reviewbranche übernommen.
2. Ausschließlich auf dem eigenen Android-QA-Zweig den exakten Godot-Pin, `pubspec.yaml`, beide APK-Auftragsdateien und ihre Request-Zähler gemeinsam aktualisieren. Die neue Paketversion muss oberhalb des dann aktuellen Standes liegen.
3. Den eigenen Zweig im vorhandenen vollständigen Workflow zulassen. Alle bestehenden Flutter-, nativen, Godot-, PCK-, Signatur-, Speicher-, Update- und installierten Android-Tour-Gates bleiben verpflichtend.
4. Vor dem Bau die vorhandenen Quellen-/Exportprüfer ausführen. Für den eigentlichen Build bleibt `LUMO_SPLIT_PER_ABI=1 bash scripts/build_unified_apk.sh` maßgeblich.
5. Nur nach allen erfolgreichen abhängigen Prüfungen darf der bestehende Veröffentlichungsjob ein neues unveränderliches Testrelease anlegen. Die erneut heruntergeladene öffentliche APK wird gegen die tatsächlich geprüfte SHA256 verglichen.

Bei später freigegebenen neuen Meshy-/LOD-Hüllen muss zusätzlich das echte Assetmanifest mit neuen GLB-Hashes, Längen und unveränderten eingebetteten Bildbytes übernommen werden. Der Exporter bindet ausdrücklich geprüfte Manifestidentitäten; eine unbekannte Revision wird nicht pauschal freigeschaltet. Die bisherigen Flotten- und Original-Lumo-Paketprüfungen bleiben erhalten.

## Reale Geräteprüfung: vorhanden und noch offen

Im Flutter-Projekt existiert bereits der quellengebundene, nur lesende Begleitlogger [tools/android_qa/fold_device_capture.py](https://github.com/Ullmann27/lumo-lernen/blob/b6e8dfe0abc0c47d06fa084da718307f32da1873/tools/android_qa/fold_device_capture.py). Er bindet ein explizit angegebenes ARM64-APK und sein ursprüngliches Build-Provenienz-JSON an APK-SHA, Flutter-/Godot-Commit, tatsächliches PCK und das installierte Paket. Er erfasst Geräteeigenschaften, native Prozessidentität, Speicherwerte, CPU-Rohzähler, Thermalstatus sowie rohe SurfaceFlinger-/HWUI-Daten. Der erwartete Android-API-Wert muss zum tatsächlich beobachteten Gerät passen; sein Skriptdefault ist keine Annahme über Heinz' Fold7.

Dieser Logger setzt `native_fps`, `gpu_frame_time` und `touch_latency` ausdrücklich auf `NOT_MEASURED`. Seine aufeinanderfolgenden Systemabfragen sind kein Frame-Takt. Ein eventuell erfasster HWUI-`gfxinfo`-Wert wird nicht als Framerate der Godot-SurfaceView ausgegeben; rohe SurfaceFlinger-Puffer können alt oder unvollständig sein. [runtime_resource_evidence.py](https://github.com/Ullmann27/lumo-lernen/blob/b6e8dfe0abc0c47d06fa084da718307f32da1873/tools/android_qa/runtime_resource_evidence.py) besitzt dieselbe klare Grenze für native CPU-/Speicherschnappschüsse.

Für die Geräteabnahme fehlen weiterhin die tatsächlich neue APK/PCK-Identität, der beobachtete Fold7-/Android-Stand, das gewählte Profil und die tatsächliche Renderauflösung sowie zugeordnete 3D-Framezeiten und Belastungsspitzen über längere Rennsitzungen. 60 FPS sind ein Ziel und wurden in diesem Auftrag nicht auf Fold7 gemessen. Auch native 4K-Aufnahmen sind noch nicht vorhanden.

Die späteren Geräteeinträge müssen Quelle, APK-Version und SHA, PCK-SHA, Engine, Renderer, Profil, Auflösung, Strecke/Abschnitt und Messdauer zusammen nennen. Die vorhandenen `low`/`medium`/`high`/`ultra`-Profile und die Kartoption für leichte Grafik dürfen ihre Gefahrensignale und Spielregeln dabei nicht verändern. Ein Profilwechsel allein ist kein Leistungsnachweis.

## Grenzen der vorhandenen Desktop-Frameprobe

Der bestehende Prüfer `scripts/tests/kart_race_frame_sample.gd` (unveränderter Blob `8d86a91599dbc91144e5e754b9f8bb07645ddf43`) setzt `game.set_physics_process(false)`, platziert das Kart einmal und erfasst nach sieben Vorbereitungsframes 30 gezeichnete Frames. Seine Median-/p95-Zeiten und Draw-Calls gehören zur stationären Ansicht auf dem genannten Renderer. Sie belegen weder eine fahrende Rennsitzung noch native Android-/Fold7-Frameraten. Die manuell fortgeschriebenen CPU-Zeiten unserer Rennproben und die 15-fps-Videowiedergabe bleiben ebenso getrennt.

## Vorbereiteter Vertrag für kohärente Fahrzeug-LODs

Auf dem eigenen Flutter-Zweig ist unter Commit `f45ed26c74d4d450b7e81dac15625f6e94750af3` der neue `scripts/validate_driver_lod_families.py` mit 16 tatsächlichen lokalen Python-Vertragsproben gesichert. Er verlangt einen ausdrücklich geprüften SHA256 des separaten `lod_families.json`, die vollständige Menge von 14 Nahhüllen mit 28 Geometrie-LODs und konsistente tatsächliche GLB-/Bild-/Materialdaten. Ein einzelner Comet-Kandidat wird ausschließlich als Teilumfang protokolliert. Die reale 997-Comet-Dateigruppe bestand diesen Paketcheck; ihre Engine-Topologie-/LOD-Budget-/Bildabnahme ist davon unabhängig und noch offen. Der Exportpfad, Godot-Pin und die APK-Version wurden damit noch nicht geändert.
