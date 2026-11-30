# Rennwelt beim Neustart und Grafikwechsel sauber ersetzen

## Bestätigter Produktfehler

Der gemeinsame Integrationsstand hielt die alte Rennwelt mit `queue_free()` bis zum nächsten Frame am Leben, während `_build_world()` bereits die neue Welt erzeugte. Die eigentliche HUD-Kamera blieb während des Austritts noch gebunden. Der unveränderte gezielte Reviewtest reproduziert zehn Vertragsverletzungen in 46 Prüfungen.

## Übernommene Korrektur

Die gezielte Produktänderung aus `review/lumo-kart-race-lifetime-20261129` wird übernommen: externe Welt-/Audio-/HUD-Verweise zuerst lösen, Motorwiedergabe beenden, die alte bereits abgetrennte Welt synchron freigeben, Weltobjektverweise nullen und danach die neue Welt aufbauen. Austritts-Hooks bekommen ihre noch gültigen Fahrer-/Kameraobjekte. Der Test stammt unverändert aus `9dfded2a97569be258bfdf946ec100962582d8bc`; die Produktänderung entspricht dem dort enthaltenen Review aus `e774d531c`. Andere Mine-r3-/Grafikexperimente dieses Zweigs werden hierdurch nicht aktiviert.

## Tatsächliche Gegenprüfung

Offizielles Godot 4.6.3, Headless, tatsächliche Apex-Szene, Grafikprofil low → medium, echte Neustart- und Pausenmenü-Aufrufwege: **46/46 PASS nach Korrektur**, vorher zehn Fehler. Beide Original-JSON-Dateien enthalten die SHA256 der tatsächlichen Eingangsskripte und Messwerte. Der neu erzeugte Fahrer, die Kamera, Rundendistanz, Ergebnisidentität und Grafikprofile werden geprüft.

Das ist ein Nachweis korrekter Objekt-Lebensdauer in den geprüften Übergängen. Es ist kein Nachweis einer bestimmten RAM-Einsparung, einer behobenen Speicherleckursache, visueller Qualität oder Android-Bildrate. Vollständige Fahrprüfungen und beide Anbieterprüfungen bleiben gesonderte Anforderungen.

Belege: `docs/evidence/race-world-lifetime-20261130/`.
