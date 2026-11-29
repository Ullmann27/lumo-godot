# LUMO Kart – Motoraufnahmen und Klanggestaltung

Alle hier verwendeten Fremdaufnahmen sind auf ihren Quellseiten als CC0 1.0 gekennzeichnet.
Die 24 Fahrzeugstimmen sind eigens abgestimmte Mischungen dieser Aufnahmen. Sie sind keine Behauptung von 24 separat aufgenommenen Fahrzeugen.

Freesound-Dateien stammen aus den öffentlich bereitgestellten HQ-MP3-Fassungen. Sie sind nicht die verlustfreien Original-WAVs. Die Ziph-Dateien wurden als Original-WAV aus dem veröffentlichten ZIP entnommen.

Es wurden nur stabile Motorabschnitte verwendet; die übersteuerten Gasstöße der V8- und Suzuki-Aufnahmen und Anlassergeräusche liegen außerhalb der gewählten Segmente. Es gibt keine künstlichen Schaltgeräusche innerhalb der Motorloops. Schaltgeräusche liegen separat vor und werden vom tatsächlichen Schaltzustand ausgelöst.

## Quellen

| Quelle | Urheber | Lizenz | Verwendung |
| --- | --- | --- | --- |
| [bmw_high](https://freesound.org/people/GiocoSound/sounds/401549/) | GiocoSound | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | BMW 120d interior high RPM |
| [bmw_low](https://freesound.org/people/GiocoSound/sounds/401548/) | GiocoSound | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | BMW 120d interior low RPM |
| [bmw_medium](https://freesound.org/people/GiocoSound/sounds/401547/) | GiocoSound | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | BMW 120d interior medium RPM |
| [diesel](https://freesound.org/people/soundjoao/sounds/325808/) | soundjoao | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Diesel van loop |
| [elantra](https://freesound.org/people/microman502/sounds/865228/) | microman502 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 2004 Hyundai Elantra idle and held higher RPM |
| [electric](https://opengameart.org/content/some-sounds-0) | Ziph | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Synthesized RPM-loop layer or recorded gear lever foley; not separate motor models |
| [honda](https://freesound.org/people/AndrewAlexander/sounds/369053/) | AndrewAlexander | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Honda CRV interior idle |
| [kawasaki](https://freesound.org/people/Sclolex/sounds/211668/) | Sclolex | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Kawasaki ZX6R startup and idle |
| [motorbike](https://freesound.org/people/lmbubec/sounds/119455/) | lmbubec | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Motorcycle idle; exact model unknown |
| [shifter](https://freesound.org/people/greatsoundstube/sounds/629324/) | greatsoundstube | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Mechanical gear select inside diesel car |
| [suzuki](https://freesound.org/people/Sclolex/sounds/211667/) | Sclolex | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Suzuki 1250 Bandit startup and idle |
| [turbine](https://freesound.org/people/Tim_Verberne/sounds/576100/) | Tim_Verberne | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Synthesized sci-fi turbine room ambience loop |
| [v8](https://freesound.org/people/overmedium/sounds/651534/) | overmedium | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | V8 idle and throttle blips; exact model unknown |
| [ziph_low](https://opengameart.org/content/some-sounds-0) | Ziph | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Synthesized RPM-loop layer or recorded gear lever foley; not separate motor models |
| [ziph_mid](https://opengameart.org/content/some-sounds-0) | Ziph | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Synthesized RPM-loop layer or recorded gear lever foley; not separate motor models |
| [ziph_shift](https://opengameart.org/content/some-sounds-0) | Ziph | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Synthesized RPM-loop layer or recorded gear lever foley; not separate motor models |
| [ziph_top](https://opengameart.org/content/some-sounds-0) | Ziph | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Synthesized RPM-loop layer or recorded gear lever foley; not separate motor models |

## Reproduzierbarkeit

Die Datei manifest.json dokumentiert für jede Quelle die exakte Download-URL und SHA-256-Prüfsumme. Für jede Fahrzeugstimme sind Segment, Mischung, Wiedergaberate, Filter, Zielpegel und Zufallsstartwert festgehalten.

Mit Python 3, NumPy und SciPy sowie ffmpeg im Suchpfad:

```sh
python tools/art/build_kart_motor_samples.py --cache-dir /tmp/lumo-motor-sources
```

Mit bereits vorhandenem Quellcache zusätzlich --offline verwenden. Der Build bricht bei abweichenden Quellprüfsummen ab. Für bitgenau gleiche Ausgaben müssen auch die dokumentierten Decoder- und NumPy-Versionen übereinstimmen.

Das Ergebnis besteht aus mono PCM16-WAVs mit 24 kHz. Body und Load sind separat gemischt und können auf Motordrehzahl und Gaslast reagieren. Die Loops haben 100 ms Überlappung, zirkuläre Filterung, keinen Gleichspannungsanteil und Pegelreserve. Die Elektrovarianten sind zusätzlich leiser abgestimmt.

Die Klangqualität auf echten Lautsprechern, insbesondere dem Zielhandy, muss nach der Integration angehört werden. Messwerte belegen Pegel und Nahtkontinuität; sie ersetzen keine Hörabnahme.
