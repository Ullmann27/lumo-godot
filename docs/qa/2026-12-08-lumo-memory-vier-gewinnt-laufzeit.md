# Memory und Vier Gewinnt: gemeinsame lokale Laufzeitprüfung

Godot 4.6.3 headless und Flutter/Dart, Dateitransport zwischen echten
Spielabläufen und den Produktionsregeln. Android-Transport, Gerät, Bildschirm
und hörbarer Ton bleiben offen. Gemischte lokale Arbeitskopien: verglichene
43 Flutter-Dateien und 25 von 27 Godot-Dateien vor dem Patch bytegleich zu den
privaten Ständen 2be0dd74 und 79ebcbc6; Godots gemeinsamer Soundscape und
HostBridge sowie Importcaches nicht als identischer Gesamtstand ausgewiesen.

- Memory: beide Prozesse erfolgreich; 203 native Prüfungen inklusive
  abschließender Bereinigung (202 im vorher geschriebenen JSON), 57 Eingaben,
  19 Dart-Anfragen, Wiederaufnahme der pausierten Runde und genau eine
  Belohnung (2 Sterne, 16 XP). Die simulierte Wiederöffnung der bezahlten
  Runde ist eine Regelprobe, kein Kauf.
- Vier Gewinnt: nativer Geometrie-/Eingabelauf mit 170 Prüfungen, 54
  Eingabeereignissen und 481 erfassten Spiel-Frames; Bot-Antwort, Zweispielersieg,
  Pausieren/Fortsetzen und bestätigte Rückkehr. Dart-Prozess grün, gleicher
  abgeschlossener Stand nach Wiederöffnen, 5 Sterne ohne erneute Gutschrift.
- Separat 99 gezielte Flutter-Tests grün (Regeln, Speichern, Profilwechsel,
  Navigation, Sitzungs-/Wiederöffnungsfälle). Keine Doppelzählung zur APK-Abnahme.

## Reparatur

Die native Abfrage versuchte eine leere Hostantwort als JSON zu lesen. Das
trat beim Start vor der ersten Zustandsaufnahme im Dateitransport auf und
ließ sich sowohl vor der ersten Aufnahme als auch bei einer laufenden
Bestätigung isoliert reproduzieren (zwei JSON-Fehler im Log). Leere Antworten
werden jetzt als „noch kein neuer Stand“ behandelt: Anfangs keine Zugfreigabe,
bei laufender Partie bleiben Brett und ausstehende Bestätigung erhalten.
Nichtleere Antworten durchlaufen unverändert die Validierung. Die erweiterte
Rückkehrprüfung meldet 25 Prüfungen ohne Fehler im Log. Der unmodifizierte
vollständige Zweiprozess-Test lief anschließend in normalem Engine-Takt
(kein erzwungener FPS-Modus) nach Bereitstellung des ersten Dart-Zustands
ebenfalls ohne native Warnungen/Fehler. Keine Änderung an Kaufregeln oder
Prüfschranken, kein APK-Bau.