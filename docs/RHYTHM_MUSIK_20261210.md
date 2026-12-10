# Rhythm Party – eigene produzierte Musik · 10. Dezember 2026

Auftrag von Heinz: neue moderne Musik mit Effekten für das Rhythmus-Spiel,
nur eigene, neu erstellte Musik. Kein Release, keine neue APK.

## Was neu ist

- `tools/art/generate_rhythm_tracks.py` rendert jedes der vier Stücke für
  jede der drei Schwierigkeiten einzeln (12 Dateien unter
  `assets/audio/rhythm/`, zusammen 7,8 MB, OGG Vorbis, 32 kHz, Stereo,
  −15 LUFS). Nur numpy und ffmpeg, fester Seed, reproduzierbar.
- **Die Melodie liegt auf den Noten:** Der Generator bildet das Notenbild
  aus `rhythm_state.gd` nach und setzt jeden Melodieton genau auf eine
  Note. Bahn 0 ist der tiefste, Bahn 3 der höchste Ton des laufenden
  Akkords. Lange Töne werden gehalten, Wischer gleiten zur Nachbarbahn,
  Sternnoten bekommen Glanz, Ruf und Becken.
- Aufbau je Stück: vier Schläge Einzählen mit Anstieg, Abschnitt A,
  Wirbel und Anstieg, voller Abschnitt B, ruhige Strecke C mit Arpeggio,
  Finale D mit Oktavschicht, Schlussakkord mit der letzten Note.
- Stile: Sternentanz Synth-Pop (96 BPM), Wolkenwalzer Future Bass
  (108 BPM), Funkelreise Dance (120 BPM), Mondfunkeln Trap-Pop (88 BPM).
  Der Stil steht in der Liedauswahl.
- Klänge: PolyBLEP-Sägezahn (Supersaw-Flächen mit Pumpen zur Bassdrum),
  808-Bass mit Gleiten, FM-Glocke, Zupf- und Sägezahn-Melodie, Formant-Ruf,
  Rausch-Schlagwerk, Anstiege, Einschläge, Ping-Pong-Echo, Faltungshall
  aus eigener Impulsantwort. **Keine Samples, keine Aufnahmen, kein
  gesampelter Gesang, keine fremden Melodien.**
- `rhythm_audio.gd`: `create(song, duration, difficulty)` lädt das
  produzierte Stück. Fehlt die Datei oder die Schwierigkeit, spielt wie
  bisher der eingebaute einfache Synthesizer (`synth`).

Tempo, Lied-Kennungen, Notenbilder, Wertung, Sterne, Belohnungen und
Spielstände sind unverändert.

## Geprüft (Godot 4.6.3 headless, Container)

- `rhythm_music_regression.gd` (neu): jede der 480 Notenzeiten und Bahnen
  im Manifest stimmt mit dem Spiel überein; jedes Stück ist ein
  OGG-Stream ohne Schleife und so lang wie die Runde; Rückfall auf den
  Synthesizer funktioniert.
- Unverändert bestanden: `rhythm_party_regression.gd`,
  `rhythm_tour_regression.gd` (2118 Prüfungen),
  `rhythm_tour_play_regression.gd` (87), `rhythm_menu_fit_regression.gd`
  (21), `first_run_guide_rhythm_regression.gd` (56).
- Gemessen (ffmpeg `ebur128`): alle zwölf Dateien −15,0 LUFS, Spitze
  zwischen −5,0 und −3,0 dBTP. Bandverteilung: Tiefbass unter 60 Hz rund
  −10 bis −12 dB, 60–120 Hz rund −3 bis −6 dB, Mitten 300–3000 Hz rund
  −5 bis −10 dB (relativ zur Gesamtenergie).

## Nicht geprüft

**Nichts davon wurde abgehört.** Ob die Stücke gefallen und modern genug
klingen, kann nur ein Mensch am Gerät beurteilen. Nicht geprüft sind
außerdem: Android-Latenz und Gleichlauf von Ton und Noten auf dem Handy,
das Bild der Liedauswahl mit dem Stilnamen (nur die Platzprüfung lief).
