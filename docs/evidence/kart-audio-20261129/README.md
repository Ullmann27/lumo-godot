# Originalbelege – LUMO Kart Audio, 29. November 2026

**Historischer erster erfolgreicher Durchlauf:** Dieser Belegsatz gehört zu `df213af1dc5e88a49f92b50cd9585afcfe3cd122`. Der [finale Durchlauf mit unveränderten Import-Eingabedateien und sieben Python-Tests](import-stable/README.md) ist separat dokumentiert. Die zwölf Originaldateien dieses ersten Laufs bleiben unverändert erhalten.

Dieses Verzeichnis enthält **zwölf unveränderte Textdateien, insgesamt 180.218 Bytes**, aus dem erfolgreichen GitHub-Actions-Artefakt des unten angegebenen Push-Laufs. Die Dateien wurden nach dem Entpacken bytegenau mit ihren Originalen verglichen. Das größere PCK verbleibt im CI-Artefakt; seine lokal berechnete Prüfsumme ist hier dokumentiert.

## Herkunft und Identität

| Merkmal | Wert |
| --- | --- |
| Repository / PR | [Ullmann27/lumo-godot, PR #235](https://github.com/Ullmann27/lumo-godot/pull/235) |
| Geprüfter Code | [`df213af1dc5e88a49f92b50cd9585afcfe3cd122`](https://github.com/Ullmann27/lumo-godot/commit/df213af1dc5e88a49f92b50cd9585afcfe3cd122) |
| Erfolgreicher Push-Lauf; Herkunft der beigefügten Dateien | [46282485724](https://github.com/Ullmann27/lumo-godot/actions/runs/46282485724) |
| Erfolgreicher PR-Lauf | [46282491844](https://github.com/Ullmann27/lumo-godot/actions/runs/46282491844) |
| Artefakt-ID | [15318033843](https://github.com/Ullmann27/lumo-godot/actions/runs/46282485724/artifacts/15318033843) |
| ZIP-Dateiname beim Download | `kart-recorded-audio-46282485724.zip` |
| ZIP-Größe | 14.447.424 Bytes |
| ZIP-SHA-256 | `cc72cf657a1fe4afe751e0805527d329a628343c12fe5c7cc125b7e5a50c7297` |
| PCK-Dateiname im Artefakt | `kart-audio-checks.pck` |
| PCK-Größe | 15.260.904 Bytes |
| PCK-SHA-256 | `a2202dfdb20a0b247be664b44b3b83e7cda3ff5bb6999980111724d791a91f9e` |
| Engine | `4.6.3.stable.official.7d41c59c4` |

ZIP- und PCK-SHA-256 wurden beim Übernehmen dieser Belege erneut aus den tatsächlichen Dateien berechnet. Alle **151 Einträge** in [source-bindings.json](source-bindings.json) wurden zusätzlich mit den Git-Dateiinhalten des angegebenen Commits verglichen: **151 stimmen überein, keine Abweichung**.

## Prüfumfang und Ergebnisse

Geprüft wurde ein sauber erzeugtes **Audio-Prüfprojekt mit den produktiven Audioskripten und Samples**. Die Tests laufen einmal aus diesem importierten Projekt und einmal aus seinem exportierten PCK. Das Ergebnis ist keine Freigabe eines vollständigen Rennwelt-/Android-Projektimports, einer APK-Installation oder des subjektiven Klangs auf einem physischen Gerät.

| Beleg | Ergebnis |
| --- | --- |
| [engine.txt](engine.txt) | Verwendete Godot-Version |
| [import.log](import.log) | Sauberer Import des Audio-Prüfprojekts abgeschlossen |
| [kart_sample_motor_regression.log](kart_sample_motor_regression.log) | 302 Motor-/Mixerprüfungen, `failures=0` |
| [kart_sample_motor_regression-packed.log](kart_sample_motor_regression-packed.log) | Dieselben 302 Prüfungen aus PCK, `failures=0` |
| [kart_music_refresh_regression.log](kart_music_refresh_regression.log) | 228 Musikprüfungen, 18 Rennstrecken, drei Parcours, `failures=0` |
| [kart_music_refresh_regression-packed.log](kart_music_refresh_regression-packed.log) | Dieselben 228 Prüfungen aus PCK, `failures=0` |
| [kart_workshop_motor_voices.log](kart_workshop_motor_voices.log) | Acht Motor- und acht Auspuffvarianten, PASS |
| [kart_workshop_motor_voices-packed.log](kart_workshop_motor_voices-packed.log) | Dieselben Werkstattprüfungen aus PCK, PASS |
| [sample-files.log](sample-files.log) | Sechs Python-Assettests, OK |
| [pack-export.log](pack-export.log) | PCK-Export abgeschlossen |
| [source-bindings.json](source-bindings.json) | SHA-256-Bindung der 151 Originaldateien |
| [summary.json](summary.json) | `native_mixer`, `packed_mixer` und `sample_file_tests`: PASS |

Die archivierten Import-, Export- und Testlogs enthalten keine protokollierten Fehler oder Warnungen. Die ANSI-Farbcodes einzelner Original-Logs bleiben für die unveränderte Beweiskopie erhalten. Die vollständige fachliche Übergabe steht in [KART_AUDIO_REFRESH_20261129.md](../../KART_AUDIO_REFRESH_20261129.md).
