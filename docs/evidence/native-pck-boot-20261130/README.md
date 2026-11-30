# Reale PCK-Startprobe und begrenzte Harnesskorrektur

## Tatsächlich geprüfter Kandidat

Der hier dokumentierte Vergleich verwendete unverändert den gemeinsamen Quellcommit `163efaf251ae962275ad9fa40e7419edb17793fd`, Tree `44168013a7483932efbd7bb1ca9c9a1ffbf30adc`. Sein lokal mit Godot `4.6.3.stable.official.7d41c59c4` exportierter Android-PCK hat **479059752 Bytes** und SHA256 **`9a25df7d0f2520e98a3d30048fe0800aa7fa5789f254631d6a8a577a86b8f678`**. Der Export endete mit Exit 0. Diese Identität beschreibt den tatsächlich verwendeten Vergleichskandidaten; eine spätere Änderung des Quellcommits benötigt ihren eigenen Export- und Prüfnachweis.

## Bewahrte rote Ergebnisse

`forced-360-boot.log` enthält den ursprünglichen isolierten Start mit `--quit-after 360`. `forced-600-paced-boot.log` wiederholt ihn mit `--max-fps 60 --quit-after 600 --verbose`. Beide erreichen die normale Route `games`, melden beim erzwungenen Ende aber ObjectDB-Lecks und vier weiterhin belegte Ressourcen. Die ausführliche Ausgabe nennt die Musik `hub.ogg`, die Atmosphäre `playroom.ogg` und ihre OggPacketSequence-Ressourcen. Beide Logs bleiben unverändert erhalten und sind Eingaben für die sperrenden Negativtests.

Die bisherige zusätzliche Forderung `[Lumo] character_ready` war für diese Route falsch: Diesen Print erzeugt `lumo_character_controller.gd`. Der aktuelle Hub erzeugt direkt `lumo_rigged_actor.gd` und prüft dessen `is_usable()`. Auch ein längeres Zeitlimit kann den Print des nicht verwendeten Controllers nicht erzeugen.

## Kontrollierter Vergleich am selben PCK

Die externe Probe lud die unveränderte Hauptszene aus dem selben PCK, wartete auf die echte Router-Navigation und prüfte den tatsächlich vorhandenen Hub-Lumo. Es wurden keine Produktdateien, PCK-Ressourcen, Fehlerfilter oder Audioimplementierungen verändert. Die externe Probe liegt nach Übernahme unter `tools/ci/native_pck_boot_probe.gd`; der vorhandene Exportfilter `tools/*` schließt sie aus dem Produktexport aus. Ihre im echten Vergleich ausgeführte SHA256 ist `b4b7adbd3335558e3c0a419fa9ef33b910d32ac2ac12818932722f6baf524ddc`.

Der reale Lauf endete mit Exit 0, **28 bestandenen Prüfungen, 0 fehlgeschlagenen Prüfungen und ohne Enginefehler oder Leakmeldungen**. Der Hub war nach 718 ms bereit. Der originale Lumo war nutzbar, besaß 65 Knochen und alle neun erforderlichen Animationen; seine Animation lief, und eine sichtbare Meshinstanz mit Oberflächen war vorhanden. Die normalen Soundscape-Routen spielten Hub-Musik und Playroom-Atmosphäre mit zwei tatsächlichen Playbacks. Die Probe erfasste drei Streamreferenzen, rief die vorhandene `GameSoundscape.release_audio()`-Methode bei noch laufendem Mixer auf, entfernte die Testszene und beobachtete deren Freigabe. Nach acht Drain-Frames beziehungsweise 132 ms waren keine der beobachteten Playback- oder Streamreferenzen mehr gehalten.

Die vollständigen Beobachtungen stehen in `controlled-boot-runtime.json`; die tatsächliche Engineausgabe steht in `controlled-boot.log`. Die SHA256-Werte aller vier unveränderten Logs/JSON-Dateien stehen in `comparison.json`.

## Umfang und verbleibende Sperren

Diese Änderung korrigiert ausschließlich die Start- und Beendigungsmethode des CI-Prüfers. Sie erfindet keine neue Produktfunktion und unterdrückt weder die ursprünglichen roten Ergebnisse noch zukünftige Enginefehler. Der Aggregator verlangt zusätzlich zum Erfolgsmeldungstext das vollständige JSON, echte Modell-/Audiobeobachtungen und begrenzte, tatsächlich beobachtete Freigabe. Auch reine ObjectDB-Leakwarnungen bei Exit 0 verhindern eine Abnahme.

Der Nachweis ist eine lokale PCK-Startprüfung. Er belegt weder die vollständigen 49 Pflichtprüfungen noch zwei erfolgreiche unabhängige Anbieterläufe, Android-Gerätefunktion, Grafikqualität oder eine Gesamtfreigabe. Der erste GitHub-Gesamtlauf `46372950384` führte vor seinem Infrastrukturfehler keine Produktprüfungen aus; eine GitLab-Zweitabnahme wurde nicht gestartet. Der zuvor belegte Fahrer-/Karosserie-Geometriefehler bleibt ein gesonderter Produktblocker.
