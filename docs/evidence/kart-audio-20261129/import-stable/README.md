# Finaler Audio-Prüflauf mit unveränderten Importdateien

**Stand: 29. November 2026.** Dieser Belegsatz enthält zwölf unveränderte Textdateien, insgesamt **180.425 Bytes**, aus dem erfolgreichen finalen Push-Artefakt. Jede kopierte Datei wurde bytegenau mit dem entpackten Original verglichen. Das größere PCK ist nicht in diesen Dokumentationsordner kopiert; seine Prüfsumme steht unten. Der [erste erfolgreiche Lauf](../README.md) bleibt als historischer Beleg erhalten.

## Herkunft und Prüfsummen

| Merkmal | Wert |
| --- | --- |
| Repository / PR | [Ullmann27/lumo-godot, PR #235](https://github.com/Ullmann27/lumo-godot/pull/235) |
| Finaler nativer Laufzeitpin | [`43b0bd36abb80928d12a45c4042250af324e6c53`](https://github.com/Ullmann27/lumo-godot/commit/43b0bd36abb80928d12a45c4042250af324e6c53) |
| Erfolgreicher Push-Lauf; Herkunft dieser Originalbelege | [46283676684](https://github.com/Ullmann27/lumo-godot/actions/runs/46283676684) |
| Erfolgreicher PR-Lauf; als `completed/success` abgefragt | [46283681489](https://github.com/Ullmann27/lumo-godot/actions/runs/46283681489) |
| Artefakt-ID | [15318619856](https://github.com/Ullmann27/lumo-godot/actions/runs/46283676684/artifacts/15318619856) |
| ZIP-Dateiname beim Download | `kart-recorded-audio-46283676684.zip` |
| ZIP-Größe | 14.447.470 Bytes |
| ZIP-SHA-256, entspricht auch dem GitHub-Artefaktdigest | `0c3549eae4edf88af2c7709b731d6b69a85ae8a2f723e75872d7be0fa18653d5` |
| PCK-Dateiname im Artefakt | `kart-audio-checks.pck` |
| PCK-Größe | 15.260.904 Bytes |
| PCK-SHA-256 | `a4909c316343667be8ecc9cff9fefd3e7b84b293256684668fb0dfb0a5274bbe` |
| Engine | `4.6.3.stable.official.7d41c59c4` |

ZIP- und PCK-Prüfsummen wurden beim Übernehmen erneut aus den tatsächlichen Dateien berechnet. Alle **151 Einträge** in [source-bindings.json](source-bindings.json) stimmen mit den Git-Dateiinhalten des finalen Pins überein. Die 76 gebundenen WAV-/Ogg-Dateien besitzen gegenüber dem ersten Belegsatz unveränderte SHA-256-Werte.

## Änderung gegenüber dem ersten Lauf

Die Android-Exportprüfung hatte fehlende Ressourcen-UIDs in den 50 Motor-WAV-Importdateien sichtbar gemacht. Der finale Pin ergänzt deterministische, eindeutige UIDs. PCM-Daten, Motorstimmen und Musik bleiben unverändert. Der siebte Python-Test prüft den PCM-Importvertrag und die stabilen UIDs. Die CI prüft zusätzlich die Eingabedateien nach dem sauberen Import; [summary.json](summary.json) bestätigt ausdrücklich:

```json
{
  "source_files": 151,
  "production_sources_unchanged": true,
  "imported_inputs_unchanged": true,
  "native_mixer": "PASS",
  "packed_mixer": "PASS",
  "sample_file_tests": "PASS",
  "sample_file_test_count": 7
}
```

Der Ausschnitt enthält unveränderte Werte aus der vollständigen Originalzusammenfassung; Engine und Prüfumfang stehen ebenfalls in der verlinkten Originaldatei.

## Originalbelege und Ergebnisse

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
| [sample-files.log](sample-files.log) | Sieben Python-Assettests einschließlich Import-UIDs, OK |
| [pack-export.log](pack-export.log) | PCK-Export abgeschlossen |
| [source-bindings.json](source-bindings.json) | SHA-256-Bindung der 151 Originaldateien |
| [summary.json](summary.json) | Native und gepackte Tests bestanden; Import-Eingaben unverändert |

Die Logs enthalten keine protokollierten Fehler oder Warnungen; originale ANSI-Farbcodes bleiben erhalten. Der Nachweis gilt für das **Audio-Prüfprojekt mit den produktiven Audioskripten und Samples**. Er ist keine Freigabe eines vollständigen Rennwelt-/Android-Projektimports, einer APK-Installation oder des Klangs auf einem physischen Gerät.

Die separate Host-Integration steht in [LUMO-Lernen PR #559](https://github.com/Ullmann27/lumo-lernen/pull/559), Kandidat `0.15.22+2105`, Host-Commit `8c02e8c4fe791cc5f093c9840e9a3e5cdffd2f4f`. Der [Android-Build 46283907163](https://github.com/Ullmann27/lumo-lernen/actions/runs/46283907163) ist bei dieser Übergabe in Arbeit; ein APK-Erfolg wird hier nicht behauptet. Die vollständige fachliche Übergabe steht in [KART_AUDIO_REFRESH_20261129.md](../../../KART_AUDIO_REFRESH_20261129.md).
