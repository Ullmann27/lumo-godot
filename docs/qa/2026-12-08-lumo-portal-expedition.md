# LUMOS Portal-Expedition: erste technische Etappe
Basis: dbb62f31734708b0192686485d141a925ee0e8af. Isolierter Entwicklungszweig, keine Menüfreigabe.
## Nachgewiesen
- Geschlossener 3D-Rundkurs: 4000,007 m, 52,6 m Höhenunterschied. Vierzig separat erzeugte Abschnitte mit je einem sichtbaren Mesh und einer echten Godot-Kollisionsfläche. 1605 Headless-Prüfungen, darunter 1200 Physikstrahlen über drei Spuren und Kursnaht.
- Deterministischer Ereignisplan: 40 Stationen plus Ziel über sieben Welten, drei Rundenvorgaben; 269 Headless-Prüfungen. In einer isolierten Mutation blockierte ein Ereignis die sichere Mittelspur; der Test erkannte 18 Abweichungen. Das belegt nur den Datenvertrag, nicht physische Sicherheit der späteren Hindernisse.
## Nächste Integration
- Stadt als erster vollständiger Abschnitt: vorhandener mobiler LUMO-Startbogen, Holo-City-Landmark, getrennte LOD-/Kollisionsmodule für das kurze Portal und vorhandene Musik. Danach konkrete Welt-Module für Dino, Ozean, Himmel, Kristall, Orbit und Arena; statische Dino-Deko ist kein animierter T-Rex. Krake, animierter Pottwal und Stadionpublikum nicht als vorhandene Spielassets bestätigt.
- Die Rundenanzahl muss pro Strecke gemeinsam in Rennende, Checkpoints, HUD, Wiederaufnahme, Ergebnis und Rekordrevision gelten. Nicht alle bestehenden Rennen von zwei auf drei Runden umstellen. Alternative Routen benötigen echte Physik und KI-Fahrlinien, nicht nur Katalogdaten.
- Für bestehende Strecken erst den aktuellen Katalog auditieren, dann pro Strecke eine andere themengerechte Mechanik mit bestehender Kurs-Show und eigenem Prüfbeleg: etwa Sonnenhafen mit angekündigtem Schleusenschwall und sicherer Kaiseite, Himmelsinseln mit einer sichtbaren Windlinie anstelle von Bodengeysiren, Dino-Schlucht mit Herdenwechsel separat von Vulkanexpress. Kein identisches Portaltor auf allen Strecken.
- Menü erst öffnen, wenn die komplette Strecke spielbar ist. 30 tatsächliche Rennläufe, alle Ereignisse visuell, adaptive Leistung auf Fold7 und Tab A11 Plus, Soundübergänge und erweiterte Teilnehmerzahl bleiben offen. Die vierzig Meshes sind noch nicht dynamisch gestreamt. Kein Final-APK-Bau.

## Etappe Bot 1 (8.12.2026, Zweig grok/kart-portal-strecke-20261208)
- portal_events.gd: alle 40 Stationen + Ziel laufen im echten Kart-Controller (privater QA-Einstieg, nicht im Menü). Seed-gebunden (portal-v1), je Runde neue Sperrspuren, Mitte immer frei, Warn-Portal (Original Windwerk-signal_gate) 110 m vor jeder Gefahr, Spur-Warnstreifen, drei Routen an Abzweigen (sicher/Tempo/Profi mit Original-holo_pylon), vier echte Schanzen über world.action.kickers (Dachsprung, Luftschiff, Gleitflug mit 9 m/s² Schwerkraft, Schlusssprung), Musikplatten, zwei Driftzonen (Kristallschwerkraft, Sog), Zähler je Runde.
- Nur Original-Assets bzw. vorhandene Projektgeometrie (Weltraum-Planeten/Asteroiden). Primitive Ersatzfiguren wurden auf Heinz' Vorgabe wieder entfernt.
- OFFEN (kein hochwertiges Modell im Projekt): animierter T-Rex, Dino-Herde, Hängebrücke als befahrbare Brücke, Wasserfall, Pottwal (nur stilisierter Windwal), Krake, Strömungsdarstellung, Regenbogen, Schwarzes Loch als Bild (nur Sog-Mechanik + Warnung), Welt-Umgebungen (Boden, Himmel, Licht) für Himmel/Kristall/Orbit/Finale. Routen sind Spurvarianten auf der 14-m-Fahrbahn, keine getrennten Straßenäste. Drei-Runden-Wertung/Ziel: Bot 3.
- Qualitätsrunde Welten (portal_worlds.gd): Himmel = ProceduralSky (Wolkensturm-Farben) + Original-Wolkenmeer-Shader, Kristall = kart_night_sky-Shader + 28/14 Original-Mineral-Kristalle + 3 Farblichter (nur High-Profil), Orbit = Weltraum-Sternpanorama (Gaia) + Planeten nur im Orbit, Finale = Sternwarte-Abendhimmel + Türme, Holo-Säulen, Neon/Lichterketten. Nebelschleier ±45 m an jedem Portal, Himmelwechsel im Bogen. Kulisse > 650 m Fahrbahnabstand wird ausgeblendet.

## Runde 3 Fahrbahn und Finale (8.12., ca. 18:55 Wien), Produktcode `65d309cd`

**Was geändert wurde (nur vorhandene Shader, Original-Modelle und Godot-Partikel):**
- **Beläge pro Welt** (`portal_road.gd`): Ab 1800 m laufen die Abschnitte über den vorhandenen Signatur-Fahrbahnshader `kart_signature_road.gdshader` (UV in Metern, UV2 = halbe Breite und Belag).
  - Himmel: Belag 8 „Wolkenstraße“ mit hellblau-weißen Randsteinen und Leuchtlinie
  - Kristall: Belag 3 „Kristall-Obsidian“ mit leuchtenden Adern, violette Randsteine
  - Orbit: Belag 4 „Holo-Glas“ mit Leuchtraster, dunkel-cyan Randsteine
  - Finale: Belag 0 Basalt-Asphalt mit rot-goldenen Festrandsteinen
  - City, Dschungel und Ozean sind unverändert.
- **Leitplanken** (`portal_worlds.gd`) in den vier Welten auf beiden Seiten (bei 7,0–7,45 m), jeweils mit einem Leuchtband und einer Schürze 1,4 m unter der Fahrbahnkante. Damit wirkt die Bahn wie ein gebautes Deck und nicht wie ein Streifen in der Leere.
- **Schanzen** in den äußeren Welten tragen jetzt den Belag der jeweiligen Welt und haben feste Seitenflanken. Die graue Platte auf Bild 19 war die Finale-Schanze.
- **Kristall:**
  - Der Boden nutzt den Obsidian-Belag des Signatur-Shaders. Er glänzt, spiegelt aber nicht echt: Der Compatibility-Renderer hat kein SSR.
  - Neu sind 26 Kristallgruppen in der Ferne (10 im Low-Profil). Sie nutzen immer das mobile LOD und werden über die Distanz ausgeblendet.
- **Finale:**
  - 3 Original-Festtore (`sonnenhafen_festival_gate.glb`, auf 18 m Breite skaliert) mit Fahnen aus dem Modell und LUMO-Kart- bzw. Start-Bannern aus dem Original-Banneratlas.
  - Original-Lichterketten (`leuchte_kette.glb`, nur LOD0) wie vorgesehen als 14-m-Girlanden entlang beider Ränder: 25 pro Seite, im Low-Profil 12.
  - Neonleuchten bei ±10,2 m, Goldleitplanken.
  - Konfetti (180 bzw. 70 Teilchen) und Feuerwerk (3×90 bzw. 1×50 weiche Funken) als CPUParticles3D.
  - Den Zielbogen bildet weiter das Original-Start-Ziel-Tor bei 0/4000 m.
- **Roter Block auf Bild 18:** Das war kein Modell, sondern meine flache rote Spurwarnung (PlaneMesh ff3b30, 3,6 × 22 m) vor `finale_platforms`. Sie wirkte billig.
  - Ich habe sie bei allen Gefahren entfernt. Gewarnt wird weiter über das Warnportal mit Text.
  - Das Original-Hindernis `floating_platform` ist jetzt 3,0 m statt 1,6 m hoch und damit gut sichtbar.

**Tests (alle isoliert mit eigenem XDG_DATA_HOME):**
- Durchfahrt mit Seed 20261208: 23/0, 12.005 m. Jede Runde 41 Auslösungen, 12 Warnungen und 4 Sprünge; Treffer 0/0/1, der eine Treffer in Runde 3 ist absichtlich.
- Fahrbahn 1605/0, Ereignisplan 1055/0, City 25/0, Dschungel 110/0, Ozean 18/0.

**Framezeit** (Host-Software-Render auf llvmpipe, 30 Frames pro Bild, Rechner parallel ausgelastet mit Last 15–28):
- City 541 ms (unverändert, Referenz)
- Himmel 139–185 ms
- Kristall 106–154 ms
- Orbit 147–150 ms
- Finale 324–379 ms

Das sind nur Verhältniszahlen und kein Gerätewert. Das Finale bleibt unter der City-Referenz. Im Low-Profil sind Leitplanken, Ketten, Kristalle und Partikel ungefähr halbiert, und es gibt keine OmniLights.

**Bilder:** `/tmp/lumo-kart-20261208/bot1-bilder/1?_*_65d309cd.png` (10–19), Kontaktbogen `kontaktbogen_runde3_65d309cd.png`. Die Bilder sind Host-Render (xvfb mit OpenGL3 auf Mesa llvmpipe), kein Sicht- oder Gerätebeleg. Fold7 und Tab A11+ sind weiter offen.

**Urteil pro Welt:**
- **Himmel:** gut. Die Wolkenstraße mit Leuchtkanten ist stimmig. Die weißen Leitplanken fallen vor den weißen Wolken kaum auf.
- **Kristall:** gut. Die Leere ist gefüllt, und Obsidian mit Adern passt. Echte Spiegelungen fehlen.
- **Orbit:** gut. Die Holo-Glas-Bahn mit Cyan-Rand ersetzt den grauen Streifen.
- **Finale:** deutlich besser und festlich (Tore, Banner, Wimpel-Ketten, Konfetti), aber noch nicht spitze. Der Hintergrund bleibt rosa Dunst, und das Feuerwerk ist im Standbild nur klein zu sehen.
- **Übergänge:** sauber.
