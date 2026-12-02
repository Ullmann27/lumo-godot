# LUMO: neue Renn- und Menümusik

Fünf vollständige, eigens für Rennspiele veröffentlichte Instrumental-Loops von
**MintoDog**. Die Originalveröffentlichungen auf OpenGameArt führen jeweils
**CC0 1.0 Universal** als Lizenz und bezeichnen die Stücke als loopbar. Prüfung der
Originalseiten einschließlich zusätzlicher Angaben und Kommentare: 29.11.2026.

## Titel und Zuordnung

| Datei | Originaltitel | Komponist | Originaltempo* | Charakter / vorgesehener Slot | Originalveröffentlichung |
|---|---|---|---:|---|---|
| `menu.ogg` | Sunny City | MintoDog | 120 BPM | Helles, positives Piano-/Saxofon-Thema für Hauptmenü und Garage | [Sunny City](https://opengameart.org/content/sunny-city) |
| `coast.ogg` | Cool Highway [Remake] | MintoDog | 140 BPM | Elektronischer Rennrhythmus für Küste und schnelle Strecken | [Cool Highway [Remake]](https://opengameart.org/content/cool-highway-remake) |
| `forest.ogg` | Joyful Jungle | MintoDog | 140 BPM | Fröhlicher, bewegter Dschungelcharakter | [Joyful Jungle](https://opengameart.org/content/joyful-jungle) |
| `mountain.ogg` | Hot Roadway [Remake] | MintoDog | 160 BPM | Sportliches Gitarren-Rennthema für Berge und Action | [Hot Roadway [Remake]](https://opengameart.org/content/hot-roadway-remake) |
| `neon.ogg` | Pure Raceway | MintoDog | 160 BPM | Schnelles, positives Synth-Rennthema | [Pure Raceway](https://opengameart.org/content/pure-raceway) |

\* Die Tempi stammen aus den Original-Dateinamen des Urhebers. Sie wurden nicht
unabhängig beatgetrackt. Alle Stücke behalten ihr Originaltempo.

Die endgültige Streckenzuordnung liegt im Spielcode. Diese Dateien verändern
keine Fahrphysik, Fahrzeugwerte oder anderen Spielmodi.

## Lizenz und Herkunft

- Lizenz sämtlicher fünf Originalaufnahmen: [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/).
- Urheber: [MintoDog auf OpenGameArt](https://opengameart.org/users/mintodog).
- Direkte Original-Download-URLs, SHA-256-Prüfsummen, Ausgabedatei-Prüfsummen und
  Messwerte stehen in `manifest.json`.
- Die fünf ausgewählten Originalseiten enthielten zum Prüfdatum keine Angaben
  zu zusätzlich verwendeten Fremdsamples. Diese Aussage dokumentiert die
  geprüften Veröffentlichungen, nicht einen Einblick in die Musikprojekte.
- Die ältere Veröffentlichung „Neon sign Circuit“ nennt Fremdsamples. Ihr
  Remake wurde für diese Auswahl deshalb nicht verwendet; der Neon-Slot nutzt
  „Pure Raceway“.
- Die Nennung des Komponisten bleibt aus Gründen nachvollziehbarer Herkunft
  erhalten; sie wird auch als `artist` in den Ogg-Dateien gespeichert.

## Bearbeitung und technische Prüfung

Die Master ändern ausschließlich den linearen Pegel und die Vorbis-Kodierung.
Zielpegel: **−16,5 LUFS integrated**, maximal **−2 dBTP**. Vorbis quality 5,
Stereo, 44,1 kHz. Es wurden weder Kompressor noch Limiter, Tempoänderung,
zusätzliche Melodien, neue Pausen, Abschnittskürzungen oder harte Loopschnitte
eingesetzt. Die Originaldauer und die vom Komponisten vorgegebenen vollständigen
Loop-Grenzen bleiben erhalten.

Der Builder prüft die tatsächlich dekodierten Ausgaben auf Dauer (>55 s),
unveränderte Loop-Länge, Lautheit und True Peak. Er protokolliert außerdem den
Sample-Sprung an der Loop-Grenze und die Energie am Anfang und Ende. Diese
technischen Prüfungen ersetzen keine Hörabnahme des endgültigen Musik-/Motor-
Gemischs auf dem Nutzergerät.

## Reproduzieren

Vom Projektstamm aus mit Python 3.10+, NumPy sowie FFmpeg/ffprobe:

```sh
python tools/art/build_kart_music_refresh.py
```

Der Builder lädt ausschließlich die fünf angegebenen Originaldateien, prüft
ihre fest eingetragenen SHA-256-Prüfsummen und schreibt diese Master sowie das
Messmanifest. Eine geänderte Quelldatei führt zum Abbruch. Komprimierte Quellen
werden nur temporär zwischengespeichert; dekodiertes PCM bleibt im Arbeitsspeicher.
Die genaue Bytefolge der Ausgabe kann bei einer anderen FFmpeg-/libvorbis-Version
abweichen; `manifest.json` protokolliert die jeweilige tatsächliche Ausgabe.
