# Auftragsabgleich – historischer erster Integrationsstand

Aktuelle Fortsetzung: `FIRST_PASS_FIXES_3.md`. Die vier technischen Arbeitsbereiche
dieses ersten Berichts belegen keine vier separaten Chats; die nachgeprüfte
Quellenabdeckung und verbleibende vierte Quelle stehen in `CHAT_SOURCE_COVERAGE.md`.

Stand: 29. November 2026. Dies ist ein pruefbarer Integrationsbericht, keine pauschale Nullerstand- oder Geraetefreigabe.

## Verbindliche Quellen

- Hostausgangspunkt: `715fe8e1c4f4aa8131ea28aa28387bfc991ba0c4` (Kandidat 2106).
- Fahrzeug-/Audioquelle: `b69baef6e11c05cf33900039786d4e2a92d9248d`.
- Vollstaendige Strecken-Recovery: `e0e56cd4e15d5ec65994f58b653e6edcf39ef1b0`.
- Gemeinsamer gesicherter Merge: `be83771b63f7403f6c129dc17097199b6d482f1b`.
- Gezielte Grafikrettung: sechs Quellen aus `9acf04f5e42a52200845d5d475f55f572bc2e928`; dieser QA-Zweig ist zur Recovery divergent. Nur die ausdruecklich genannten Quellen werden uebernommen, keine Ruecksetzung von Records/Resume/Hafenlogik.

Die vier Arbeitsbereiche aus den juengsten LUMO-Auftraegen sind NextGen/Lernwerkstatt/Baby Lumo, zwei neue Referenzstrecken plus Bestandskatalog, Motoren/Musik sowie die anschliessende Fahrzeug-/LOD-Integration. Die Unterhaltungssuche lieferte Zusammenfassungen der Auftraege, keinen exportierten wortgetreuen Vier-Chat-Verlauf. Der Codeabgleich stuetzt sich deshalb zusaetzlich auf die konkreten Entwicklungszweige und deren Produktions-/Abnahmedokumente.

## Konkrete Integrationsbefunde und Reparaturen

| Bereich | Befund | Gemeinsame Umsetzung |
|---|---|---|
| Strecken vs. Audio/Fahrzeuge | Referenzkurse und aktuelle Flotte lagen auf getrennten Zweigen. | Beide vollstaendigen Quellstaende auf eigenem Integrationszweig kombiniert; Main unveraendert. |
| Musikzuordnung | Die kanonische `MUSIC_THEMES`-Liste enthielt nur 18 Rennstrecken. Recovery leitete die zwei neuen IDs bereits auf vorhandene Weltmusik um. | Explizite Zuordnung Apex zu coast und Tiefenrausch zu mountain; bestehende Audiofunktionen erhalten. Es wird kein zuvor allgemein stummer Kurs behauptet. |
| Brems-/Neonfeedback | Unterdrueckung der alten Meshy-Ersatzhuelle versteckte zugleich deren funktionale importierte Lichtflaechen. | Nur RearBrakeLens/InsetCyanLens als fahrzeugeigene, durch dieselbe LOD- und Materialverwaltung gesteuerte Geometrie erhalten. Karosserie wird nicht doppelt gezeichnet. |
| Grafikflaechen | Neuere Road-/Loop-Quellen verwendeten ternäre untypisierte Arrays in `Array[int]`-Variablen. Das erzeugte unter Godot 4.6.3 Laufzeitfehler. | Explizite typisierte Initialisierung und if-Zuweisung; Windungs-/Normal- und Kamerafreiraumpruefungen bleiben streng. |
| Sicht und Streckenbild | Neuere Quelle korrigiert Strassenwindung, Loopkammer-Freiraum, Hoehlennähte, Kueste und Wolken. | Sechs gezielt gepruefte Grafik-/Capturequellen gerettet, aktuelle Recovery-Vertraege erhalten. |
| Videonachweise | Headless-Statefixtures zaehlten versuchte Frames als Bilder. | Nur erfolgreich geschriebene PNGs werden gezaehlt; Headless-Berichte ausdruecklich Physik, ein angefordertes Video ohne Renderer scheitert. |
| Hosteinladungen | Nur 14 der jetzt 20 Strecken hatten einen korrekten Namen; gerundete 59.999 ms konnten 0:60,0 ergeben. | Hostpatch ergaenzt sechs IDs und rundet vor Minuten-/Sekundenzerlegung; native Revisions-/Geistbytes unveraendert. |

## Lokal tatsaechlich ausgefuehrte Pruefungen vor dem Umgebungsausfall

Der lokale Executor wurde waehrend der weiteren Arbeit unavailable. Der neue gerettete GitHub-Commit braucht deshalb eigene erneute CI-Belege. Folgende zuvor beobachteten Laeufe werden nicht als Ausfuehrung auf einem spaeteren Commit ausgegeben:

- Audio: Godot `4.6.3.stable.official.7d41c59c4`; sieben Dateitests, 302 Motorpruefungen, 238 Musikpruefungen fuer 20 Rennstrecken/3 Parcours und bestehende Werkstattstimmen. Alle nativen Audioproben zusaetzlich aus exportiertem PCK bestanden.
- Host: 62 gezielte Fluttertests, 22 Import-/Versionspruefungen und Analyzer der geaenderten Dartdateien bestanden.
- Recovery-Regeln: Records/Resume 268, Referenzmechanik 3.994, Gegnerregeln 172, Kamera 1.910, Licht 36 bestanden, in einer quellgebundenen Testharness ohne Ersatzcode.
- Nach dem lokalen Arrayfix: Sichtgeometrie 53, Hafenrouten 1.057, Warnungen der 18 Altstrecken 484, Kursvertrag 1.086 bestanden. Geometriesicht ist kein gerendertes Bild und kein physischer Androidtest.

## Noch keine Nullerstand-Freigabe

1. **Fahrerfreiraum offen:** Der reale BVH-Lauf weist Durchdringungen von Lumo mit den Fahrzeughuellen nach. Ein zuvor vorhandener Comet-Schweifpilot reicht nicht fuer 24 Fahrzeuge/alle LODs. Ein neuer Fullbody-Versuch erzeugte beim Wiederaufbau eines Schneidkoerpers 116 offene Kanten und wurde korrekt verworfen. Keine fehlerhafte GLB-Ableitung wurde registriert; Originalassets bleiben erhalten.
2. **Gemeinsame Laufzeit-/Bildabnahme offen:** Zwei komplette Runden beider neuen Kurse, alle Gegner-Sprung-/Harbor-Fixtures, Grafikbilder/Videos und die ganze Flotte muessen auf genau dem geretteten gemeinsamen Quellstand bestanden werden. Bestehende einzelne Vorlaeufe ersetzen das nicht.
3. **Host/PCK/Androidbindung offen:** Der aktuelle 2106-Hostpin enthaelt noch nicht die neuen Referenzstrecken. Der gemeinsame native Pin darf erst nach Quellpruefung und unveraenderten Paket-/Importvertraegen aufgenommen werden.
4. **Geraetepruefung offen:** Es liegen keine neuen physischen Fold7-FPS-, Temperatur- oder subjektiven Hoernachweise vor.
5. **Weitergehende Produktion offen:** Vollstaendige semantische PBR-Serienproduktion und zusaetzliche Wunschfahrzeuge/Spielekonzepte sind in den urspruenglichen Produktionsdokumenten als Auftraege gefuehrt. Sie werden nicht durch Integration oder Testzahlen zu fertigen Assets umetikettiert.

Die vorhandenen CI-Workflows werden fuer den isolierten Integrationszweig aktiviert und um echte Harbor-/Gegner-/Sichtpruefungen erweitert. Kein Gate wird entfernt; alle Resultate bleiben an ihre tatsaechlichen Quellstaende gebunden.
