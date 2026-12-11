# Puzzle-Ton: 30 Szenenwechsel und Prozessende getrennt geprüft

Godot 4.6.3 headless, privater Ausgangsstand `b8e61aaf1354f123e6e20182ce9d7de31f5b89b8`. Projektdatei, Router, Puzzle-Szene und Laufzeitskript, beide Audiosysteme und alle drei Snap-OGGs per SHA-256 abgeglichen. Der Test verwendet bestehende lokale Godot-Importe und Hilfsdateien; kein kompletter frischer Checkout.

```sh
profile="$(mktemp -d)"
HOME="$profile" XDG_CONFIG_HOME="$profile" XDG_DATA_HOME="$profile" XDG_CACHE_HOME="$profile" \
  godot --headless --verbose --path . --script res://tools/qa/puzzle_audio_route_cycles.gd >puzzle-audio.log 2>&1
```

Der Test öffnet die echte Puzzle-Szene über den Router, startet das Spiel, rastet ein Teil über den tatsächlichen Drop-Handler ein und kehrt über die gespeicherte Spielrunde ins echte Spielmenü zurück. Er ruft weder Stop noch manuelle Audiobereinigung auf.

- In zwei Läufen jeweils 30 Puzzle- und 30 Spielmenü-Einstiege, 30 Snap-Ereignisse und 210 erfolgreiche Zustandsprüfungen. Nach jedem Wechsel wurde die alte Szene freigegeben. Der Effektpool blieb bei sechs Playern und drei Snap-Varianten; nach 0,65 s spielte kein Snap mehr. Das ist keine RAM-Dauermessung und kein hörbarer Gerätebeleg.
- Der strenge Abschluss bleibt **rot**, auch wenn der Prozesscode 0 zurückgibt. Beim Ende im Spielmenü meldete Godot in beiden Läufen zwei festgehaltene Ressourcen; der ausführliche Lauf identifiziert ausschließlich `ambience/playroom.ogg` und seine Ogg-Paketfolge, nicht `puzzle_snap`.
- Kontrolllauf ausschließlich im Spielmenü, ohne je Puzzle zu öffnen: 2 von 3 schnellen Prozessenden meldeten dieselben zwei Ressourcen. Kontrolllauf mit direkt beendetem Prozess zwei Frames nach einem tatsächlichen Puzzle-Snap: 1 von 3 zeigte Snap-OGG, Puzzle-Musik und Spielraum-Ambiente. Das spricht für einen zeitabhängigen Abschlussfehler der Audio-Wiedergabe; ein stetiger Verlust durch normale Puzzle-Runden ist nicht belegt.
- Nächste Trennung: reguläre App- bzw. Host-Beendigung gezielt auslösen und gegen direkten Prozessabbruch prüfen. Keine Produktänderung, keine abgeschwächte Prüfschranke, kein APK-Bau. Bei eigener Auswertung neben dem Prozesscode stets den Original-Log auf Warnung und Fehler prüfen.
