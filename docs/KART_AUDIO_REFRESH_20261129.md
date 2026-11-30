# LUMO Kart – individuelle Motorstimmen und freie Rennmusik

**Stand:** 29. November 2026 – native Audiobelege und Identität der gebauten Android-Testversion  
**Arbeitsbranch:** `fix/kart-distinct-engine-audio-20261129`  
**Integrationsziel:** `refresh/lumo-nextgen-20261129`  
**Nativer Pull Request:** [#235](https://github.com/Ullmann27/lumo-godot/pull/235)  
**Geprüfter nativer Laufzeitpin:** [`b28667005e1db285c69b4142565b11c23b86ad12`](https://github.com/Ullmann27/lumo-godot/commit/b28667005e1db285c69b4142565b11c23b86ad12)  
**Android-Host:** [`26251284f14943ff6741ab3f7af9ef27f03e3811`](https://github.com/Ullmann27/lumo-lernen/commit/26251284f14943ff6741ab3f7af9ef27f03e3811)  
**Android-Testversion:** `0.15.23+2106`; signierte APK in [Buildlauf 46292922004](https://github.com/Ullmann27/lumo-lernen/actions/runs/46292922004) gebaut. Die vollständige Android-Abnahme ist gesondert im [Host-PR #559](https://github.com/Ullmann27/lumo-lernen/pull/559) dokumentiert.  
**Vorheriger Android-Kandidat:** `0.15.22+2105` ist wegen des Absturzes beim Rennstart **gesperrt**.  
**Dokumentbasis:** [Übergabebericht bei `b2866700…`](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/docs/KART_AUDIO_REFRESH_20261129.md), ergänzt um die unten bezeichneten Originalbelege.

## Ergebnis und Umfang

Alle 24 auswählbaren Karts besitzen eigene, aus Aufnahmen gestaltete Motorstimmen mit getrenntem Grundklang (`*_body.wav`) und Lastklang (`*_load.wav`). Dazu kommen zwei kurze mechanische Schaltgeräusche. Die **50 WAV-Dateien belegen 5.552.440 Bytes, rund 5,55 MB**. Fünf vollständige Rennmusik-Loops von MintoDog ergänzen Menü, 18 Rennstrecken und drei Parcours; die **fünf Ogg-Dateien belegen 8.842.089 Bytes, rund 8,84 MB**.

Der korrigierte native Pin **`b2866700…`** besteht den sauberen Import des Audio-Prüfprojekts mit unveränderten Eingabedateien, sämtliche bisherigen Audiogates und die neue Prüfung wiederholter Loopübergänge. **302 Motorprüfungen, 228 Musikprüfungen und Werkstatt 8+8 bestehen jeweils im Prüfprojekt und aus dessen exportiertem PCK; 7/7 Python-Tests bestehen ebenfalls.** Die neue Regression besteht in beiden Ausführungsarten mit jeweils **80 Loops, 240 Pitchläufen, 65.929.216 gemischten Frames, 720 beobachteten Loopübergängen und 82.184 Prüfungen ohne Fehler**. Das Prüfprojekt bindet 152 Originaldateien an den geprüften Quellstand.

Die signierte APK **`0.15.23+2106` wurde erfolgreich gebaut**. Alle vier Audiogates bestehen auch gegen das PCK aus dieser tatsächlichen ARM64-APK; die x86_64-APK enthält nachweislich dasselbe PCK. Der vorherige Kandidat `0.15.22+2105` bleibt nach seinem nativen Rennstart-Absturz gesperrt. Diese Dokumentation trennt native Audiobelege und Paketidentität von der vollständigen Android-Tour, deren Ergebnis zum selben Kandidaten im Hostlauf und Host-PR festgehalten wird.

## Motorstimmen und Synchronisation

Die Laufzeitanbindung liegt in [kart_motor_voice.gd](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/scripts/games/kart_fx/kart_motor_voice.gd) und [kart_audio.gd](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/scripts/games/kart_audio.gd). Geschwindigkeit, Gas, Bremse, Boost und freies Hochdrehen steuern Tonhöhe und Lastanteil. Das vierstufige Audio-Getriebemodell senkt beim Hochschalten die Motordrehzahl dauerhaft entsprechend der neuen Übersetzung; die kurze Lastunterbrechung ergänzt diesen Übergang. Herunterschalten, Hysterese und Mindesthaltezeit verhindern unruhiges Hin-und-her-Schalten an einer Schwelle. Die elektrischen Chassis nutzen einen durchgehenden Drehzahlverlauf.

Die Fahrzeugstimmen unterscheiden sich durch Quellmischung, Klangfilter und Lasttextur. Es handelt sich um 24 individuell gestaltete Stimmen aus mehreren Grundaufnahmen; nicht um 24 separat aufgenommene Autos. Die drei Elektroprofile `zuri_volt`, `phantom` und `mondsprint` sind zusätzlich leiser abgestimmt. Spieler und nahe Gegner verwenden dieselben Chassisprofile; räumliche Pegel und die bestehende Begrenzung hörbarer Gegner halten die Mischung übersichtlich. Musik-/Effektregler, Pause, Stummschaltung, Fokusverlust und Android-Hintergrundzustand bleiben angebunden.

Die gelieferten Loops sind **mono PCM16 mit 24 kHz**, jeweils **2,15–2,65 Sekunden** lang. Die Verarbeitung verwendet ruhige Aufnahmeabschnitte, 100-ms-Überlappung, zirkuläre Filter, begrenzte Höhen, entfernten Gleichspannungsanteil und Pegelreserve. Messwerte der 48 Loops: **−24 bis −19 dBFS RMS**, höchster Peak **−7,22 dBFS**, maximaler Nahtsprung **ein PCM-LSB**. Zwei Offline-Builds erzeugten identische WAV-Dateien und identisches Manifest.

**Importvertrag:** Die 50 mitgelieferten `.wav.import`-Dateien erzwingen `compress/mode=0`, 16-Bit-PCM, unveränderte Abtastrate, keine Normalisierung und kein Trimmen. Motorloops verwenden Vorwärtsschleifen; Schaltdateien bleiben Einzelereignisse. Nach der Android-Fehleranalyse liegen die Endpunkte in allen 50 Sidecars auf dem letzten gespeicherten Frame (`frame_count - 1`). Die bereits eingeführten 50 deterministischen, eindeutigen Ressourcen-UIDs bleiben erhalten. Die Python-Prüfung kontrolliert den Importvertrag einschließlich der gültigen Endpunkte; die aktuelle CI bestätigt `imported_inputs_unchanged: true`. Die Laufzeit-Klangbearbeitung liest PCM16-Daten. Deshalb müssen diese Sidecars trotz des allgemeinen `*.import`-Ignore-Eintrags mit versioniert werden.

## Android-Absturz und korrigierte Loopgrenzen

Kandidat `0.15.22+2105` verwendete Host-Commit `c7018edbc5c005593c3bfb7c31ed6d242c5d4922` und den früheren nativen Pin `43b0bd36abb80928d12a45c4042250af324e6c53`. In [Android-Lauf 46285443178](https://github.com/Ullmann27/lumo-lernen/actions/runs/46285443178) endete der native Prozess beim ersten Sonnenhafen-Rennstart mit `SIGSEGV / SEGV_ACCERR` im Audio-Thread, bevor die Rennuhr fortschritt. Der Kandidat erhält deshalb keine Liefer- oder Abnahmefreigabe.

Die binäre Untersuchung der zum Absturz passenden x86_64-Bibliothek belegt einen 16-Bit-Lesezugriff auf Sampleindex **63.600** bei einem PCM-Puffer mit **63.600 Frames**; der letzte gespeicherte Index ist **63.599**. Die ELF-Build-ID `c5d5c651d938761259626a64eb6fab037ffaa82b` stimmt mit dem Crash überein. Instruktion, Registerwert und berechnete Adresse sind in der [Fehleranalyse mit Originalbelegen](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/docs/KART_AUDIO_LOOP_ENDPOINT_20261129.md) dokumentiert. Sie verweist auf [Android-Artefakt 15322305113](https://github.com/Ullmann27/lumo-lernen/actions/runs/46285443178/artifacts/15322305113) und [Binärnachweis 15322117032](https://github.com/Ullmann27/lumo-lernen/actions/runs/46291143141/artifacts/15322117032).

Der korrigierte Pin setzt den Endpunkt sowohl in den zur Laufzeit erzeugten Samplekopien als auch in allen 50 Import-Sidecars auf **`frame_count - 1`**. Tuning und elektrische Mischungen behalten die Datenlänge bei und übernehmen diesen gültigen Endpunkt. Die Produktionspipeline erzeugt dieselbe sichere Einstellung. **Alle 50 WAV-Dateien, die fünf Musikdateien, die Ressourcen-UIDs und die Quellenlizenzen bleiben unverändert.** Engineversion und Spielinhalte wurden durch diese Grenzkorrektur nicht ausgetauscht.

Die neue [Regression kart_motor_loop_bounds.gd](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/scripts/tests/kart_motor_loop_bounds.gd) prüft die beiden Layer aller 24 Chassis und zusätzlich je acht Motor- und Auspuffvarianten auf `noa_tide` mit Motorlevel 3. Daraus entstehen **48 Basis-Layer und 32 konfigurierte Layer**, jeweils bei Pitch **0,55 / 1,0 / 2,35**.

Vor dem nativen Mischen verlangt sie `0 <= loop_begin < loop_end < data.size() / 2` für Mono-PCM16. Ungültige Grenzen führen zu einem Testfehler, bevor ein Playback gestartet wird. Gültige Streams starten kurz vor dem Loopende und werden in 4.096-Frame-Blöcken über mindestens 2,25 vollständige Perioden gemischt. Geprüft werden vollständige Ausgabeblöcke, stichprobenweise endliche PCM-Werte und Signalenergie, laufender Playbackzustand, echte Positionsrücksprünge sowie die Freigabe der erzeugten Playbacks und Ressourcen. Der Test ergänzt die bisherigen Motor-, Musik- und Werkstattprüfungen; er ersetzt keine Android-Renn- oder Hörabnahme.

## Musik und Streckenzuordnung

Alle fünf Stücke stammen von **[MintoDog](https://opengameart.org/users/mintodog)** und werden auf den jeweiligen Originalseiten unter **[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)** veröffentlicht. Das Originaltempo und die vollständigen Loopgrenzen bleiben erhalten. Die BPM-Angaben stammen aus den Originaldateinamen; sie wurden nicht unabhängig per Beat-Analyse ermittelt.

| Slot / Datei | Originaltitel und Quelle | Tempo | Dauer |
| --- | --- | ---: | ---: |
| `menu.ogg` | [Sunny City](https://opengameart.org/content/sunny-city) | 120 BPM | 80,00 s |
| `coast.ogg` | [Cool Highway [Remake]](https://opengameart.org/content/cool-highway-remake) | 140 BPM | 89,14 s |
| `forest.ogg` | [Joyful Jungle](https://opengameart.org/content/joyful-jungle) | 140 BPM | 85,71 s |
| `mountain.ogg` | [Hot Roadway [Remake]](https://opengameart.org/content/hot-roadway-remake) | 160 BPM | 120,00 s |
| `neon.ogg` | [Pure Raceway](https://opengameart.org/content/pure-raceway) | 160 BPM | 96,00 s |

Die Verarbeitung ändert ausschließlich linearen Pegel und Vorbis-Kodierung: Stereo, 44,1 kHz, Vorbis quality 5. Ziel sind −16,5 LUFS integrated bei maximal −2 dBTP. Tatsächlich gemessen wurden **−16,53 bis −16,59 LUFS** und **−6,00 bis −5,10 dBTP**. Es wurden keine neuen Pausen oder Abschnitte eingefügt und keine Dynamikkompression, Tempoänderung oder neuen Loop-Schnitte vorgenommen. Messwerte und Verarbeitung stehen im [Musikmanifest](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/assets/audio/kart/music_refresh/manifest.json).

Die konkrete Zuordnung steht in `MUSIC_THEMES` in [kart_audio.gd](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/scripts/games/kart_audio.gd):

| Thema | Rennstrecken-IDs | Parcours-IDs |
| --- | --- | --- |
| `coast` | `sonnenhafen`, `candy_cloud`, `winter_sprint`, `windwerk_3000`, `wolkensturm_3300` | `wolkenwerkstatt` |
| `forest` | `zauberwald`, `jungle_temple`, `riesengarten_2400`, `jungle_emerald_3600` | `dschungeltempel` |
| `mountain` | `bergwelt`, `crystal_canyon`, `volcano_night`, `desert_drift`, `vulkanexpress_3100` | `eisturm` |
| `neon` | `holo_city`, `galaxy_ringway`, `learning_lab`, `kristallflut_2800` | — |

Menü und Garage verwenden `menu`. Die Arena wird auf `holo_city` abgebildet. Dschungelherz verwendet für `main`, `calm` und `final` denselben vollständigen Forest-Loop; `calm` erhält eine zusätzliche Absenkung um 3 dB. Die Zahl 18 bezieht sich auf die Rennstrecken im aktuellen Katalog, nicht auf die zusätzlichen Musikzustände.

## Herkunft und reproduzierbare Dateien

Das [Motormanifest](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/assets/audio/kart/motors/manifest.json) dokumentiert pro Quelle Autor, Lizenz, Originalseite, exakte Download-URL und SHA-256; pro Fahrzeug zusätzlich Segment, Mischung, Wiedergaberate, Filter und Ausgangspegel. Sämtliche ausgewählten Fremdquellen sind auf ihren Quellseiten als CC0 ausgewiesen.

Grundlagen sind [Ziph](https://opengameart.org/content/some-sounds-0), [GiocoSound](https://freesound.org/people/GiocoSound/packs/22622/), [AndrewAlexander](https://freesound.org/people/AndrewAlexander/sounds/369053/), [overmedium](https://freesound.org/people/overmedium/sounds/651534/), [Sclolex](https://freesound.org/people/Sclolex/sounds/211668/), [Tim_Verberne](https://freesound.org/people/Tim_Verberne/sounds/576100/), soundjoao, lmbubec, microman502 und greatsoundstube. Vollständige Einzelnachweise stehen in [CREDITS.md](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/assets/audio/kart/motors/CREDITS.md). Freesound-Quellen sind die offen bereitgestellten HQ-MP3-Fassungen; sie werden durch die PCM-Konvertierung nicht verlustfrei. Ziph-Aufnahmen stammen als Original-WAVs aus dem veröffentlichten ZIP.

Die Produktionsskripte sind [build_kart_motor_samples.py](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/tools/art/build_kart_motor_samples.py) und [build_kart_music_refresh.py](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/tools/art/build_kart_music_refresh.py). Beide prüfen die Quellbytes vor der Verarbeitung. Voraussetzungen: Python 3.10+, NumPy und FFmpeg/ffprobe; für die Motorpipeline zusätzlich SciPy.

```sh
python tools/art/build_kart_motor_samples.py --cache-dir /tmp/lumo-motor-sources
python tools/art/build_kart_music_refresh.py
```

Die Motorpipeline unterstützt `--offline` bei vorhandenem Cache. Versionen und tatsächliche Ausgabedatei-Prüfsummen sind dokumentiert; für bitidentische Ergebnisse sind übereinstimmende Decoder-/Bibliotheksversionen erforderlich. Weitere Musikdetails stehen in [music_refresh/README.md](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/assets/audio/kart/music_refresh/README.md).

## Native Validierung des korrigierten Pins

Die beiden CI-Läufe sind für den exakten Head `b28667005e1db285c69b4142565b11c23b86ad12` als **`completed/success`** belegt:

- [Push-Lauf 46292450673](https://github.com/Ullmann27/lumo-godot/actions/runs/46292450673)
- [PR-Lauf 46292455149](https://github.com/Ullmann27/lumo-godot/actions/runs/46292455149)

Die folgenden Originalprotokolle stammen aus dem [Artefakt **15323120513 – kart-recorded-audio-46292450673**](https://github.com/Ullmann27/lumo-godot/actions/runs/46292450673/artifacts/15323120513). Die Artefaktmetadaten nennen **14.462.236 Bytes** und SHA-256 **`b2ef6f7daec753820fc4abff7ce93ff96424c7da8e578039ee51a85af330db24`**. Diese Größe bezeichnet das Beleg-ZIP. Die angegebenen Lognamen sind Dateien dieses Artefakts.

| Prüfung | Nachgewiesener Stand bei `b2866700…` | Originalbeleg |
| --- | --- | --- |
| Engine | **Godot 4.6.3**, Protokollkennung `4.6.3.stable.official.7d41c59c4` | `engine.txt` |
| Sauberer Import des Audio-Prüfprojekts | **PASS**, `imported_inputs_unchanged: true` | `import.log`, `summary.json` |
| Bindung an den geprüften Code | **152/152 Originaldateien stimmen mit dem geprüften Pin überein**; `production_sources_unchanged: true` | `source-bindings.json`, `summary.json` |
| Neue Loopgrenzen-Regression | **80 Loops / 240 Pitchläufe / 82.184 Prüfungen, 0 Fehler**, jeweils normal und aus PCK | `kart_motor_loop_bounds.log`, `kart_motor_loop_bounds-packed.log` |
| Motor-/Mixer-Regressionslauf | **302/302 PASS**, jeweils normal und aus PCK | `kart_sample_motor_regression.log`, `kart_sample_motor_regression-packed.log` |
| Musik-Regressionslauf | **228/228 PASS**, jeweils normal und aus PCK; 18 Rennstrecken und drei Parcours | `kart_music_refresh_regression.log`, `kart_music_refresh_regression-packed.log` |
| Unverändertes Werkstatt-Gate | **8 Motor- und 8 Auspuffvarianten PASS**, jeweils normal und aus PCK | `kart_workshop_motor_voices.log`, `kart_workshop_motor_voices-packed.log` |
| Python-Assetprüfung einschließlich Importgrenzen und stabiler UIDs | **7/7 PASS** | `sample-files.log` |
| PCK-Export des Audio-Prüfprojekts und Prüfung aus diesem Paket | **PASS**, `native_mixer: PASS`, `packed_mixer: PASS` | `pack-export.log`, `summary.json` |

Die Loopgrenzen-Regression rendert **pro Ausführungsart** 16.096 vollständige Blöcke beziehungsweise **65.929.216 Ausgabeframes**. Sie untersucht darin 1.046.240 Frame-Stichproben und beobachtet **720 tatsächliche Positionsrücksprünge**. Alle 240 Pitchläufe werden vollständig abgeschlossen. Die Werte bezeichnen den normalen Lauf und den PCK-Lauf jeweils für sich.

Originalabschluss des normalen Laufs:

```text
[KartMotorLoopBounds] PASS loops=80 valid_loops=80 pitch_runs=240 completed_pitch_runs=240 blocks=16096 frames=65929216 sampled_frames=1046240 observed_wraps=720 checks=82184 failures=0 elapsed_ms=666 mix_rate=44100
```

Originalabschluss des PCK-Laufs:

```text
[KartMotorLoopBounds] PASS loops=80 valid_loops=80 pitch_runs=240 completed_pitch_runs=240 blocks=16096 frames=65929216 sampled_frames=1046240 observed_wraps=720 checks=82184 failures=0 elapsed_ms=677 mix_rate=44100
```

Die Tests erfassen native PCM-Verarbeitung und die produktiven Audioskripte. Der bisherige Motorlauf bestätigt weiter die höhere Signalenergie unter Gaslast und Stille in den geprüften Stumm-, Pause-, Fokus- und Hintergrundzuständen. Die Musikprüfung bestätigt Lautstärkeregler, Themenzuordnung und Wiederaufnahme nach Unterbrechungen.

**Geltungsbereich:** sauberer Import und native Prüfung des Audio-Prüfprojekts sowie seines exportierten PCK. Diese Audiobelege allein bestätigen keinen vollständigen Android-Rennablauf, keine Backup-/Update-/Elternprobe und keinen physischen Hörtest des neuen Kandidaten; deren Nachweise sind getrennt auszuwerten. Die früheren Belege zu `43b0bd3…` bleiben im [historischen Import-Belegverzeichnis](https://github.com/Ullmann27/lumo-godot/blob/b28667005e1db285c69b4142565b11c23b86ad12/docs/evidence/kart-audio-20261129/import-stable/README.md) erhalten; für den aktuellen nativen Abnahmestand gelten die oben genannten neuen Läufe und 152 Quellbindungen.

## Tatsächliche Android-APK und getrennte Abnahme

[APK-Job 141441753112](https://github.com/Ullmann27/lumo-lernen/actions/runs/46292922004/job/141441753112) ist erfolgreich. Der Build prüft Host `26251284f14943ff6741ab3f7af9ef27f03e3811` und Runtimepin `b28667005e1db285c69b4142565b11c23b86ad12`.

| Identität | Wert |
| --- | --- |
| Datei | `Lumo-Lernen-Test-0.15.23-2106.apk` |
| Version / ABI | `0.15.23+2106` / ARM64 |
| APK-Größe | 727.915.690 Bytes |
| APK-SHA-256 | `52e804b92db0a8a1e6103d49094f2395e9380013730352120967936220efcc44` |
| Paket | `dev.ullmann.lumo.lumo_lernen.coachpreview` |
| Zertifikat-SHA-256 | `a6b1ef61bf59db4e0794c742aeb3b5506d130f4d21175c9975140e6acdb80702` |
| Tatsächliches PCK | 468.677.260 Bytes |
| PCK-SHA-256 | `c8c18ecb3f6c60d413ee2152d2698f58129eada6a4161ebd77c3e5c1e695b52b` |
| ARM64-/x86_64-Abgleich | `same_pck: true` |

Das [Original-APK-Artefakt 15323303135](https://github.com/Ullmann27/lumo-lernen/actions/runs/46292922004/artifacts/15323303135) umfasst 732.657.606 Bytes; sein ZIP-SHA-256 lautet `0ddfb92b24aa4e5d03544fe5b56a77e4df08e99e6f38c5497f906a398403fa1b`.

Alle vier Audiogates am extrahierten ARM64-PCK bestehen: 302 Motorprüfungen, 228 Musikprüfungen, Werkstatt 8+8 und Loopgrenzen mit 80 Loops, 240 Pitchläufen, 720 beobachteten Übergängen und 82.184 Prüfungen ohne Fehler. Die vollständige Flutter-Suite im selben Hostlauf meldet **4.272 bestandene und 193 übersprungene Tests**.

Der vollständige Android-Rennablauf, Native-Starts, Backup und Offline-Update gehören zum [Android-Job 141445732452](https://github.com/Ullmann27/lumo-lernen/actions/runs/46292922004/job/141445732452). Dessen eigener Abschluss und der gesamte Hoststatus sind im [Host-PR #559](https://github.com/Ullmann27/lumo-lernen/pull/559) nachvollziehbar; der erfolgreiche APK-Bau allein ist keine Gesamtabnahme. Der Emulator verwendet keine physische Audioausgabe. Eine Hör- oder Dauerleistungsprüfung auf einem realen Android-Gerät wird nicht behauptet.

## Ergänzte beobachtende Ressourcenfreigabe im Rivalentest

Der erste Racing-Job des 2106-Hostlaufs bestand **28 Fahrprüfungen**, wurde anschließend wegen zweier beim Prozessende noch belegter Ressourcen vom strengen Runner abgelehnt. Ein zusätzlicher [unveränderter Diagnoselauf 46294567024](https://github.com/Ullmann27/lumo-lernen/actions/runs/46294567024) mit genauer Ausgabe besteht sauber. Die konkreten Typen der beiden ursprünglichen Ressourcen sind nicht nachgewiesen.

Der Testcommit [331423a8](https://github.com/Ullmann27/lumo-godot/commit/331423a8c06a6a9961d552e60c7ce47bf4d1af38) ändert ausschließlich `scripts/tests/kart_rival_ai_regression.gd`. Er verwendet die bereits vorhandenen, auf 2.000 ms begrenzten WeakRef-Helfer nach jedem Rennen und abschließend für globale Audiospieler. Alle 28 Fahrprüfungen bleiben erhalten; sechs Szenenfreigaben und eine globale Freigabe kommen hinzu. Ein zurückgehaltenes Objekt führt weiterhin zum Fehler.

Der [separate Lauf 46295685590](https://github.com/Ullmann27/lumo-lernen/actions/runs/46295685590) besteht **35 Prüfungen**, beobachtet die tatsächliche Freigabe von insgesamt **50 Playbacks** nach 23 bis 125 ms und beendet sich ohne Warnung oder Fehler. Der Vergleich `b286..331` und `PRODUCTION-IDENTITY.json` bestätigen ausschließlich die Teständerung. Produktionsdateien und die gebaute APK bleiben unverändert.

Das unveränderte [Originalartefakt 15323963207](https://github.com/Ullmann27/lumo-lernen/actions/runs/46295685590/artifacts/15323963207) hat 49.210 Bytes und SHA-256 `829834293fb430f21038d78ba9fea72d71c5335b129279a0d1539e9ff701dc67`. Es wird zusätzlich zusammen mit dieser Dokumentation archiviert.

## Eng begrenzte CI-Importkorrekturen

Der vollständige Diagnoseimport der identischen Produktionsdateien erzeugt genau eine getrackte Ergänzung: eine UID im Import-Sidecar des bekannten Learning-Actors. Unter `assets/audio/` gibt es im vollständigen Arbeitsbaumstatus keine Änderung. Der ursprüngliche Stage2-Job hatte nach seinen Szenenaufnahmen nur `git diff --quiet` ausgeführt und keine vollständige Diffliste gesichert; sein damaliger Arbeitsbaum wird deshalb nicht nachträglich rekonstruiert.

Der Stage2-Guard ist auf die bekannten Actor- und Sidecar-Blobs gebunden und darf ausschließlich diese einzelne UID-Ergänzung auf die Originalbytes zurückführen. Alle anderen getrackten Änderungen müssen am bestehenden Quellsauberkeitsgate scheitern; ungetrackte Dateien werden nicht pauschal entfernt. Der vollständige Diff vor und nach dem Guard wird gesichert.

Zwei weitere native Imports wurden bei 96 beziehungsweise 98 Prozent mit Exit 124 nach exakt 240 Sekunden beendet, ohne Parser- oder Enginefehler im gesicherten Importlog. Ein erfolgreicher Vergleichsimport benötigte 247 Sekunden. Nur diese beiden Importlimits erhalten 480 Sekunden; die eigentlichen Prüfungen und ihre übrigen Bedingungen bleiben bestehen.
