# Dino-Schlucht fahren und prüfen

Im Kart-Hauptmenü **Strecken → Dino-Schlucht → Start** wählen. An der Gabelung führt die gestrichelte Linie links am Fels vorbei. Rechts kündigt das Schild „ENG · RECHTSKURVE“ den Fossilientunnel an. Die Kristalle und bodennahen Reflektoren zeigen die Innenkurve; vor der Hängebrücke münden beide Wege wieder auf dieselbe Fahrbahn.

Die 868-m-Runde nutzt die reguläre Rennphysik, fünf Gegner und acht geordnete Checkpoints pro Runde. Der Tunnel verkürzt den tatsächlich gefahrenen Bogen. Er vergibt keine Zeitgutschrift und überspringt kein Tor. Ein Rücksetzen im Tunnel setzt das Kart auf den Hauptweg, nicht hinter die Einmündung.

## Rennnachweis

Godot **4.6.3 stable**, Seed `20261129`, Lumo im Comet, Stufe „Abenteuer“ (`flott`). Der Test tippt im regulären Menü auf Karte und Start, hält das Gaspedal per Touch und steuert bzw. bremst mit dem bestehenden Eingabefahrer. Er versetzt kein Kart für die Zeitmessung. Verglichen wird jeweils die **erste ununterbrochene Runde ab derselben Startaufstellung**, nicht die Runde mit absichtlich betätigter Rettung.

| Erste Runde | Gefahrene Strecke im Abzweig | Zeit im Abzweig | Rundenzeit |
|---|---:|---:|---:|
| Offener Talweg | 230,21 m | 5,267 s | 19,367 s |
| Fossilientunnel | 180,81 m | 4,633 s | 19,100 s |

Der Abzweig wurde von Kursmeter 116 bis 339 gemessen. Keine automatische Rettung. Beide Rennen endeten regulär nach zwei Runden und je 16 Checkpoints. Alle fünf Gegner passierten die gemeinsame Einmündung: je Rennen acht KI-Durchfahrten außen und zwei innen. In der zweiten Tunnelrunde blieb der Checkpointstand beim manuellen Reset erhalten. Der tatsächliche Ergebnisdialog startete ein neues Rennen bzw. führte über die Streckenwahl zurück ins bestehende Kart-Hauptmenü.

Die Aufnahme der ersten Fassung zeigte einen Holzpfeiler in der Fahrlinie am Brückeneingang. Die Pfeiler und Tragseile folgen jetzt dem Rand des tatsächlich breiter werdenden bzw. auslaufenden Decks; der OpenGL-Test liest die Eckpunkte der vier gerenderten Pfeiler zurück. Der Headless-Lauf prüft die Felsflanken, die Tunneldecke und den freien Raum über der niedrigen Trennspitze, nicht die Qualität eines Bildes.

Die [Fahrt von der Dinowiese bis hinter die Schluchtbrücke](https://github.com/user-attachments/assets/83ed5de1-a295-47a4-8f8b-2558a09b9445) und das [Einzelbild am Tunneleingang](https://github.com/user-attachments/assets/0af2c08a-7844-4c43-8d9e-43605e6f4542) stammen aus dem Rennlauf mit HUD. Keine Kamerafahrt im Editor. Das MP4 enthält 118 Bilder in 9,83 s und wurde nach dem Hochladen bytegleich zurückgelesen.

## Vergleich der Framezeiten

Wanduhrzeit fertig gezeichneter Bilder auf demselben Linux-Host mit X11/Xvfb, Mesa 25.2.8 **llvmpipe**, OpenGL Compatibility, 1280×720, 3D-Skalierung 1,0 und niedrigem Grafikprofil. Je Strecke wurden bei 10 %, 22 % und 43 % der gefahrenen Runde nach jeweils sechs Vorlaufbildern 40 aufeinanderfolgende Bilder gemessen. Auf Dino liegen die Fenster an der Anfahrt, im Tunnel und auf der Brücke. Keine Bilderfassung während der Messung; der Menü-/Ladeweg zählt nicht mit.

| Reihenfolge | Dino p95 / p99 | Apex-Lagune p95 / p99 |
|---|---:|---:|
| Dino → Apex | 146,0 / 361,4 ms | 126,7 / 129,5 ms |
| Apex → Dino | 139,4 / 140,6 ms | 156,1 / 259,2 ms |

Die Reihenfolge der langsameren Strecke wechselte. Der erste Dino-Lauf hatte seinen größten Aussetzer bei der Anfahrt (419,8 ms), nicht im Tunnel. Keiner der vier Softwareläufe hielt 16,7 ms pro Bild ein. Daraus folgt weder eine stabile Rangfolge noch eine Aussage über Android-FPS. [Maschinenlesbarer Bericht](../quality_refresh/evidence/dino_schlucht_7878acf.json) mit Einzelmessfenstern, separaten CPU-Schrittzeiten, Rennen, Medien-Hashes und den bestehenden Prüfungen (Streckenwahl 396, Items 76, Musik 286).

## Lokal wiederholen

Aus dem importierten Repository, mit der vorhandenen Godot-4.6.3-Binärdatei (`GODOT` ggf. als absoluten Pfad setzen). Jeder Lauf erhält ein eigenes leeres Datenverzeichnis:

```bash
set -e
GODOT=${GODOT:-godot}
OUT=$(mktemp -d)
RACE=res://scripts/tests/kart_dino_race_regression.gd
probe() {
  id=$1; marker=$2; shift 2
  XDG_DATA_HOME="$OUT/profil-$id" LUMO_CAPTURE_DIR="$OUT/$id" \
    python3 tools/run_godot_probe.py --timeout 540 --log "$OUT/$id.log" \
    --required "$marker" -- "$@"
}
probe rennen '[DinoRace] PASS' "$GODOT" --headless --path . --script "$RACE"
probe auswahl '[TrackStage] PASS' "$GODOT" --headless --path . \
  --script res://scripts/tests/kart_track_stage_regression.gd
probe items '[KartItemsAllCourses] PASS' "$GODOT" --headless --path . \
  --script res://scripts/tests/kart_items_all_courses_regression.gd -- --tracks=dino_schlucht

export LIBGL_ALWAYS_SOFTWARE=1
n=0
for id in dino_schlucht apex_lagune apex_lagune dino_schlucht; do
  n=$((n + 1))
  probe "messung-$n-$id" '[DinoRace] PASS' xvfb-run -a "$GODOT" --path . \
    --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
    --script "$RACE" -- "--bench=$id"
done
probe film '[DinoRace] PASS' xvfb-run -a "$GODOT" --path . \
  --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script "$RACE" -- --film
```

`$OUT` enthält die JSON-Berichte, Logs und die echten Bilder der Spielkamera. Die stumme Fahrtaufnahme nutzt jedes fünfte Bild der 60-Hz-Simulation; sie ist kein FPS-Benchmark. Mit vorhandenem FFmpeg:

```bash
ffmpeg -framerate 12 -pattern_type glob -i "$OUT/film/dino_schlucht_fahrt_*.png" \
  -an -c:v libx264 -preset fast -crf 24 -pix_fmt yuv420p -movflags +faststart "$OUT/dino-schlucht.mp4"
```

Die Menüvorschau stammt aus `kart_track_preview_capture.gd` mit `--track=dino_schlucht --spots=0.026 --webp`; die Minikarte aus der echten Kurve (`kart_track_stage_render.gd -- --maps-only`).

## Übergabe und Grenze

Auftrag `KART-DINO-20261204`, `Ullmann27/lumo-godot`, Zweig `copilot/dino-schlucht-20261204`. Nativer Produktcommit `7878acf8f4cd58956ccd478cf8409e1b2fa68e34`, Tree `5274009687423cafa0f7ce55f206cca0e9bd61d2`, auf `37526589bfee5c3e6204a466e56c39e7352e194e`. Die Boxengassen-, Karten- und Lichtbogenarbeit aus #260 (`8b761dc97869df0d405e3347852c96528c6a7509`) wurde vorab geprüft und nicht integriert. Bestehende Fahrzeuge, Musik und Pflanzen werden wiederverwendet; Dinoformen und Fossilien wurden für diese Strecke gebaut.

Kein Android-Build und kein Fold7-Lauf. Offen ist die Fahrt mit Fingerlenkung auf einem Gerät: Portalwarnung und Kristalle in Bewegung lesen, an beiden Felsseiten ansetzen, den Hauptweg nach dem Reset wiederfinden und beide Routen bis ins Ergebnis fahren. Frametimes auf dem Gerät separat messen. Kein Merge, keine Anbieter- oder Releasefreigabe; weder der Host noch eine der APKs hängt von diesem Kandidaten ab.
