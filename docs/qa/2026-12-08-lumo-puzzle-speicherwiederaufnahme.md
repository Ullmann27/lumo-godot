# Puzzle: verständlicher Hinweis beim unlesbaren Spielstand

Vorher blieb „Gespeichertes Puzzle fortsetzen“ bei unlesbaren Daten im Menü,
meldete den Fehler aber nur in der dahinterliegenden Spielanzeige. Leere und
abgeschnittene Dateien erzeugten zusätzlich JSON-Fehler im Godot-Log. Der
bestehende transaktionale Modellimport veränderte die offene Runde nicht.

Jetzt erscheint der Hinweis oben im geöffneten Menü. Auch nach Scrollen zum
Fortsetzen-Knopf wird der Hinweis eingeblendet. Kein Überschreiben des
unlesbaren Spielstands durch Fortsetzen. Die laufende Runde bleibt unverändert.
Nach einem gültigen erneuten Versuch verschwindet die Warnung. Keine Änderungen
am Speicherformat, am Modell oder an der Audiowiedergabe.

Godot 4.6.3 headless, privater Basisstand 6a7f4305 (Puzzle-Produktdatei
bytegleich, wiederverwendete Importe und lokale Hilfsressourcen). Baseline:
12 fehlende Menühinweise bei 4 beschädigten Datentypen × 3 Formaten,
6 zusätzliche JSON-Fehler. Patch: 60/60 Prüfungen, Log ohne Warnung/Fehler.
Geprüft sind 640×360, 412×915, 840×760, erreichbare Menüaktion, nicht
veränderte Datei und Runde und erfolgreiche Wiederaufnahme. Die neue
Prüfung ruft das Signal der sichtbaren Menüaktion auf, keine Pixelaufnahme.
Ausführen: `godot --headless --path . --script res://scripts/tests/puzzle_save_recovery_regression.gd`.
Bestehende Puzzle-Checks: 14 Feedback grün, 4.558 Dreh-/Touch- und 762
Menü-Checks fachlich grün, aber separater OGG-Abschluss im Log weiterhin rot.
Kein Android-Gerät und keine APK.