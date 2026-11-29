# LUMO Kart – Übergabe Motorgeräusche und Rennmusik

**Stand:** 29. November 2026  
**Arbeitsbranch:** `fix/kart-distinct-engine-audio-20261129`  
**Integrationsziel:** `refresh/lumo-nextgen-20261129`  
**Pull Request:** [#235](https://github.com/Ullmann27/lumo-godot/pull/235)  
**Geprüfter nativer Laufzeitpin:** [`43b0bd36abb80928d12a45c4042250af324e6c53`](https://github.com/Ullmann27/lumo-godot/commit/43b0bd36abb80928d12a45c4042250af324e6c53)

## Ergebnis und Umfang

Alle 24 auswählbaren Karts besitzen eigene, aus Aufnahmen gestaltete Motorstimmen mit getrenntem Grundklang (`*_body.wav`) und Lastklang (`*_load.wav`). Dazu kommen zwei kurze mechanische Schaltgeräusche. Die **50 WAV-Dateien belegen 5.552.440 Bytes, rund 5,55 MB**. Fünf vollständige Rennmusik-Loops von MintoDog ergänzen Menü, 18 Rennstrecken und drei Parcours; die **fünf Ogg-Dateien belegen 8.842.089 Bytes, rund 8,84 MB**.

Die externe CI hat den **sauberen Import des Audio-Prüfprojekts ohne Änderung seiner Eingabedateien**, native Audiotests und den Export sowie Test eines PCK-Pakets erfolgreich abgeschlossen. **302 Motorprüfungen, 228 Musikprüfungen sowie acht Motor- und acht Auspuffvarianten bestehen jeweils im Prüfprojekt und aus dem exportierten PCK**; zusätzlich bestehen **7/7 Python-Tests**. Das Prüfprojekt verwendet 151 per SHA-256 an den angegebenen Commit gebundene Originaldateien. Die Prüfung umfasst die produktiven Audioskripte und Samples; ein vollständiger Welt-/Android-Projektimport und ein physischer Hörtest sind damit nicht nachgewiesen. Der separate Test-APK-Kandidat **0.15.22+2105** befindet sich im Build; ein erfolgreicher APK-Bau oder Gerätetest wird hier noch nicht behauptet.

## Motorstimmen und Synchronisation

Die Laufzeitanbindung liegt in [kart_motor_voice.gd](../scripts/games/kart_fx/kart_motor_voice.gd) und [kart_audio.gd](../scripts/games/kart_audio.gd). Geschwindigkeit, Gas, Bremse, Boost und freies Hochdrehen steuern Tonhöhe und Lastanteil. Das vierstufige Audio-Getriebemodell senkt beim Hochschalten die Motordrehzahl dauerhaft entsprechend der neuen Übersetzung; die kurze Lastunterbrechung ergänzt diesen Übergang. Herunterschalten, Hysterese und Mindesthaltezeit verhindern unruhiges Hin-und-her-Schalten an einer Schwelle. Die elektrischen Chassis nutzen einen durchgehenden Drehzahlverlauf.

Die Fahrzeugstimmen unterscheiden sich durch Quellmischung, Klangfilter und Lasttextur. Es handelt sich um 24 individuell gestaltete Stimmen aus mehreren Grundaufnahmen; nicht um 24 separat aufgenommene Autos. Die drei Elektroprofile `zuri_volt`, `phantom` und `mondsprint` sind zusätzlich leiser abgestimmt. Spieler und nahe Gegner verwenden dieselben Chassisprofile; räumliche Pegel und die bestehende Begrenzung hörbarer Gegner halten die Mischung übersichtlich. Musik-/Effektregler, Pause, Stummschaltung, Fokusverlust und Android-Hintergrundzustand bleiben angebunden.

Die gelieferten Loops sind **mono PCM16 mit 24 kHz**, jeweils **2,15–2,65 Sekunden** lang. Die Verarbeitung verwendet ruhige Aufnahmeabschnitte, 100-ms-Überlappung, zirkuläre Filter, begrenzte Höhen, entfernten Gleichspannungsanteil und Pegelreserve. Messwerte der 48 Loops: **−24 bis −19 dBFS RMS**, höchster Peak **−7,22 dBFS**, maximaler Nahtsprung **ein PCM-LSB**. Zwei Offline-Builds erzeugten identische WAV-Dateien und identisches Manifest.

**Importvertrag:** Die 50 mitgelieferten `.wav.import`-Dateien erzwingen `compress/mode=0`, 16-Bit-PCM, unveränderte Abtastrate, keine Normalisierung und kein Trimmen. Motorloops erhalten Vorwärtsschleifen mit exakter Framegrenze; Schaltdateien bleiben Einzelereignisse. Die Android-Exportprüfung machte zusätzlich fehlende Ressourcen-UIDs sichtbar. Der finale Pin ergänzt deshalb 50 deterministische, eindeutige UIDs; sämtliche Audiodateien bleiben byteidentisch. Der zusätzliche Python-Test prüft diesen Importvertrag, und die CI bestätigt `imported_inputs_unchanged: true`. Die Laufzeit-Klangbearbeitung liest PCM16-Daten. Deshalb müssen diese Sidecars trotz des allgemeinen `*.import`-Ignore-Eintrags mit versioniert werden.

## Musik und Streckenzuordnung

Alle fünf Stücke stammen von **[MintoDog](https://opengameart.org/users/mintodog)** und werden auf den jeweiligen Originalseiten unter **[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)** veröffentlicht. Das Originaltempo und die vollständigen Loopgrenzen bleiben erhalten. Die BPM-Angaben stammen aus den Originaldateinamen; sie wurden nicht unabhängig per Beat-Analyse ermittelt.

| Slot / Datei | Originaltitel und Quelle | Tempo | Dauer |
| --- | --- | ---: | ---: |
| `menu.ogg` | [Sunny City](https://opengameart.org/content/sunny-city) | 120 BPM | 80,00 s |
| `coast.ogg` | [Cool Highway [Remake]](https://opengameart.org/content/cool-highway-remake) | 140 BPM | 89,14 s |
| `forest.ogg` | [Joyful Jungle](https://opengameart.org/content/joyful-jungle) | 140 BPM | 85,71 s |
| `mountain.ogg` | [Hot Roadway [Remake]](https://opengameart.org/content/hot-roadway-remake) | 160 BPM | 120,00 s |
| `neon.ogg` | [Pure Raceway](https://opengameart.org/content/pure-raceway) | 160 BPM | 96,00 s |

Die Verarbeitung ändert ausschließlich linearen Pegel und Vorbis-Kodierung: Stereo, 44,1 kHz, Vorbis quality 5. Ziel sind −16,5 LUFS integrated bei maximal −2 dBTP. Tatsächlich gemessen wurden **−16,53 bis −16,59 LUFS** und **−6,00 bis −5,10 dBTP**. Es wurden keine neuen Pausen oder Abschnitte eingefügt und keine Dynamikkompression, Tempoänderung oder neuen Loop-Schnitte vorgenommen. Messwerte und Verarbeitung stehen im [Musikmanifest](../assets/audio/kart/music_refresh/manifest.json).

Die konkrete Zuordnung steht in `MUSIC_THEMES` in [kart_audio.gd](../scripts/games/kart_audio.gd):

| Thema | Rennstrecken-IDs | Parcours-IDs |
| --- | --- | --- |
| `coast` | `sonnenhafen`, `candy_cloud`, `winter_sprint`, `windwerk_3000`, `wolkensturm_3300` | `wolkenwerkstatt` |
| `forest` | `zauberwald`, `jungle_temple`, `riesengarten_2400`, `jungle_emerald_3600` | `dschungeltempel` |
| `mountain` | `bergwelt`, `crystal_canyon`, `volcano_night`, `desert_drift`, `vulkanexpress_3100` | `eisturm` |
| `neon` | `holo_city`, `galaxy_ringway`, `learning_lab`, `kristallflut_2800` | — |

Menü und Garage verwenden `menu`. Die Arena wird auf `holo_city` abgebildet. Dschungelherz verwendet für `main`, `calm` und `final` denselben vollständigen Forest-Loop; `calm` erhält eine zusätzliche Absenkung um 3 dB. Die Zahl 18 bezieht sich auf die Rennstrecken im aktuellen Katalog, nicht auf die zusätzlichen Musikzustände.

## Herkunft und reproduzierbare Dateien

Das [Motormanifest](../assets/audio/kart/motors/manifest.json) dokumentiert pro Quelle Autor, Lizenz, Originalseite, exakte Download-URL und SHA-256; pro Fahrzeug zusätzlich Segment, Mischung, Wiedergaberate, Filter und Ausgangspegel. Sämtliche ausgewählten Fremdquellen sind auf ihren Quellseiten als CC0 ausgewiesen.

Grundlagen sind [Ziph](https://opengameart.org/content/some-sounds-0), [GiocoSound](https://freesound.org/people/GiocoSound/packs/22622/), [AndrewAlexander](https://freesound.org/people/AndrewAlexander/sounds/369053/), [overmedium](https://freesound.org/people/overmedium/sounds/651534/), [Sclolex](https://freesound.org/people/Sclolex/sounds/211668/), [Tim_Verberne](https://freesound.org/people/Tim_Verberne/sounds/576100/), soundjoao, lmbubec, microman502 und greatsoundstube. Vollständige Einzelnachweise stehen in [CREDITS.md](../assets/audio/kart/motors/CREDITS.md). Freesound-Quellen sind die offen bereitgestellten HQ-MP3-Fassungen; sie werden durch die PCM-Konvertierung nicht verlustfrei. Ziph-Aufnahmen stammen als Original-WAVs aus dem veröffentlichten ZIP.

Die Produktionsskripte sind [build_kart_motor_samples.py](../tools/art/build_kart_motor_samples.py) und [build_kart_music_refresh.py](../tools/art/build_kart_music_refresh.py). Beide prüfen die Quellbytes vor der Verarbeitung. Voraussetzungen: Python 3.10+, NumPy und FFmpeg/ffprobe; für die Motorpipeline zusätzlich SciPy.

```sh
python tools/art/build_kart_motor_samples.py --cache-dir /tmp/lumo-motor-sources
python tools/art/build_kart_music_refresh.py
```

Die Motorpipeline unterstützt `--offline` bei vorhandenem Cache. Versionen und tatsächliche Ausgabedatei-Prüfsummen sind dokumentiert; für bitidentische Ergebnisse sind übereinstimmende Decoder-/Bibliotheksversionen erforderlich. Weitere Musikdetails stehen in [music_refresh/README.md](../assets/audio/kart/music_refresh/README.md).

## Validierungsstand und verbleibende Abnahme

Erfolgreiche CI-Läufe des finalen Pins: [Push-Lauf 46283676684](https://github.com/Ullmann27/lumo-godot/actions/runs/46283676684) und [PR-Lauf 46283681489](https://github.com/Ullmann27/lumo-godot/actions/runs/46283681489). Der PR-Lauf wurde ebenfalls als `completed/success` abgefragt. Die folgenden Originalbelege stammen unverändert aus dem SHA-256-verifizierten Artefakt **15318619856** des Push-Laufs. Herkunft, ZIP- und PCK-Prüfsummen stehen im [finalen Belegverzeichnis](evidence/kart-audio-20261129/import-stable/README.md). Der [erste erfolgreiche Durchlauf](evidence/kart-audio-20261129/README.md) bleibt als historischer Beleg erhalten.

| Prüfung | Nachgewiesener Stand | Originalbeleg |
| --- | --- | --- |
| Sauberer Import des Audio-Prüfprojekts | **PASS**, Godot 4.6.3, unveränderte Eingabedateien, keine protokollierten Fehler oder Warnungen | [import.log](evidence/kart-audio-20261129/import-stable/import.log), [summary.json](evidence/kart-audio-20261129/import-stable/summary.json) |
| Motor-/Mixer-Regressionslauf | **302/302 PASS**, jeweils normal und aus PCK | [normal](evidence/kart-audio-20261129/import-stable/kart_sample_motor_regression.log), [PCK](evidence/kart-audio-20261129/import-stable/kart_sample_motor_regression-packed.log) |
| Musik-Regressionslauf | **228/228 PASS**, jeweils normal und aus PCK; 18 Rennstrecken und drei Parcours | [normal](evidence/kart-audio-20261129/import-stable/kart_music_refresh_regression.log), [PCK](evidence/kart-audio-20261129/import-stable/kart_music_refresh_regression-packed.log) |
| Unverändertes Werkstatt-Gate | **8 Motor- und 8 Auspuffvarianten PASS**, jeweils normal und aus PCK | [normal](evidence/kart-audio-20261129/import-stable/kart_workshop_motor_voices.log), [PCK](evidence/kart-audio-20261129/import-stable/kart_workshop_motor_voices-packed.log) |
| Python-Assetprüfung einschließlich eindeutiger, stabiler Import-UIDs | **7/7 PASS** | [sample-files.log](evidence/kart-audio-20261129/import-stable/sample-files.log) |
| PCK-Export des Audio-Prüfprojekts | **PASS**, 15.260.904 Bytes; Tests aus dem Paket bestanden | [pack-export.log](evidence/kart-audio-20261129/import-stable/pack-export.log), [summary.json](evidence/kart-audio-20261129/import-stable/summary.json) |
| Bindung an den geprüften Code | **151/151 Originaldateien stimmen mit dem finalen Pin überein** | [source-bindings.json](evidence/kart-audio-20261129/import-stable/source-bindings.json) |
| Vollständiger Welt-/Android-Projektimport | **Nicht durch dieses Audio-Gate geprüft** | Eigenständiger Integrations-/Buildnachweis erforderlich |
| Separate Test-APK 0.15.22+2105 / physischer Hörtest | **Build läuft; kein Erfolgs- oder Gerätehörnachweis** | [Host-PR #559](https://github.com/Ullmann27/lumo-lernen/pull/559), [Build 46283907163](https://github.com/Ullmann27/lumo-lernen/actions/runs/46283907163) |

Die CI-Belege ersetzen die älteren fehlgeschlagenen Zwischenläufe. Der native Test erfasst tatsächlich gemischtes PCM: Gaslast erzeugt mehr Signalenergie als Ausrollen, und die geprüften Stumm-, Pause-, Fokus- und Hintergrundzustände liefern Stille. Die Musikprüfung bestätigt auch die getrennten Lautstärkeregler, Themenzuordnung und Wiedergabe nach Unterbrechungen. Die archivierten Import-, Export- und Testlogs enthalten keine Fehler oder Warnungen. Diese Befunde gelten für die geprüften Audiopfade und das Audio-PCK.

Ein früherer lokaler Editorlauf endete durch ein externes `SIGKILL`, ohne bis dahin einen Parserfehler zu protokollieren. Die Ursache dieses lokalen Signals bleibt unbestätigt. Die dadurch offene Audio-Import-/Musik-/PCK-Prüfung ist inzwischen durch den erfolgreichen externen Lauf geschlossen. Offen bleiben die separate APK-Prüfung und die Hörabnahme von Motorcharakteren, Gangwechseln, Mischung und längerer Spielbelastung auf dem Zielgerät.

Der Android-Host-Kandidat in [PR #559](https://github.com/Ullmann27/lumo-lernen/pull/559) verwendet Version `0.15.22+2105`, Host-Commit [`8c02e8c4fe791cc5f093c9840e9a3e5cdffd2f4f`](https://github.com/Ullmann27/lumo-lernen/commit/8c02e8c4fe791cc5f093c9840e9a3e5cdffd2f4f) und den exakt geprüften nativen Pin `43b0bd36abb80928d12a45c4042250af324e6c53`. [Buildlauf 46283907163](https://github.com/Ullmann27/lumo-lernen/actions/runs/46283907163) ist der separate Liefernachweis in Arbeit. Dieser Bericht bestätigt dafür noch weder APK-Erstellung noch Installation, Signaturprüfung oder physische Hörqualität.
