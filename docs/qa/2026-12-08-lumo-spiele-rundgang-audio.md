# LUMO: Spielrundgang und OGG-Freigabe

Datum: 2026-12-08. Diagnose in Godot 4.6.3 headless, kein APK-Bau.

## Herkunft und Umfang

Nativer Arbeitszweig zum Prüfzeitpunkt: `266d4b59980f0d2dd3219153518844ab810b4751`. Von 581 verglichenen Git-Blobs aus den App-, Spiele-, Kreativ-Szenen- und ausgewählten Testpfaden stimmen 569 bytegenau; zwölf Abweichungen liegen in Kart-Skripten. Auch `scripts/systems/audio_manager.gd` wurde separat bytegenau verifiziert. Wiederverwendete Importe und weitere Hilfsdateien stammen aus einem lokalen Zwischenstand; kein vollständiger Checkout oder unabhängiger Anbieterbeleg. Tests verwenden eigene Profilverzeichnisse.

| Prüfung | Beobachtung |
|---|---:|
| Spielmenü, Zielpfade und Kacheln | 149 |
| Schach-Menü, Fingertipps | 6 |
| Schach, Pause/Fortsetzen und komplette Partien (Sieg nach 61, Niederlage nach 20 Halbzügen) | 56, ohne Bilder |
| Vier gewinnt, Quittung und Rückkehr | 21 |
| Memory, Karten und Layout | 3.877; keine Bildaufnahmen |
| Rhythmus, Menüanpassung | 21 |
| Rhythmus, Tour, drei Schwierigkeitsgrade und Fortschritt | 2.118 |
| Puzzle, Reaktion auf die Eingabe | 14 |
| Puzzle, Drehung, Touch, alte Speicherstände | 4.558 fachlich erfolgreich; Audio-Abschluss rot |
| Puzzle, Menü und Wiederaufnahme | 762 fachlich erfolgreich; Audio-Abschluss rot |
| 3D-Spielemenü | 12 sichtbare Ziele und Dorf-Start; Audio-/Ressourcen-Abschluss nicht sauber |

Die gezählten Skripte prüfen unterschiedliche Teilbereiche. Nicht vollständig nachgewiesen sind die gemeinsame Flutter-/Godot-Autorität von Memory und Vier gewinnt (benötigen separat gestartete Host-Gegenstelle), Bildschirmdarstellung, hörbare Ausgabe am Telefon, alle Inhalte und eine Gesamtprüfrunde.

## Reproduzierbarer Befund am Puzzle-Ton

`puzzle_snap` aus dem echten AudioManager genügt: einen Ton starten, zwei process_frame abwarten, dann sofort quit(0). Mit --verbose bleiben benannte AudioStreamPlaybackOggVorbis- und OggPacketSequence-Objekte zurück. In 12 von 12 Läufen des Wiederholungssatzes erschien „resources still in use“. Diagnose-Gegenprobe: Spieler stoppen, Streams lösen, Tonverarbeitung vorm Beenden 0,25 Sekunden Gelegenheit geben: 0 von 12. Das zeigt, dass der schnelle Prozessabbruch bei aktivem Audiostream den Befund auslösen kann; es beweist keinen wachsenden Speicherverlust bei Spielrunden, und kein Android-Problem. Alle drei Originaldateien (je 0,450 s) stimmten bytegenau mit GitLab überein. Separater Stresstest: 40 Tonblöcke × 12 schnelle Aufrufe, höchstens sechs gleichzeitige Player, drei gecachte Samples, nach je 0,65 s kein aktiver Player, keine Abschlusswarnung. Das sind keine 40 echten Szenenwechsel und keine RAM-Profilmessung. Die existierende AudioManager-Bereinigung in _exit_tree passiert erst beim Austritt. Die Gegenprobe ist weder eine Produktkorrektur noch ein Ersatz für die strengen Log-Prüfungen. Keine Tests abgeschaltet.

Nächster Schritt: tatsächliche Laufzeit zwischen wiederholten Szenenwechseln und Prozessabschluss getrennt messen; danach zielgerichtete Korrektur. Erst dann erneut den unveränderten strengen Gate-Log prüfen.