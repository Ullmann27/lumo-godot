# Renderer- und Asset-Nachweise
Stand: 29. November 2026. Dieser Bericht ersetzt den frühen lokalen Blockerstatus.

## Tatsächlich ausgeführt

| Prüfung | Exakter Stand / Lauf | Ergebnis |
|---|---|---|
| Materialadapter mit Comet, Glider und Phantom | Commit 0ca8ab162cc202946f6e2f7b5238be4dc0eddd36; Lauf 46271419913 | 90 Checks, 0 Fehler; 9 echte Bilder bei 1200 × 800 |
| Komplette Garage und Werkstatt | Commit 5012df9685e90c31b10cbf997f4ac029e3d95230; Lauf 46274023479 | 12 Bilder: vor/nach, Garage/Werkstatt, 1280 × 720 / 412 × 915 / 690 × 829 |
| Meshy-Produktionsintegration | Commit 0ca8ab1; Lauf 46271424973 | Projektprüfung 120 PASS, 0 WARN, 0 FAIL; 404 Fit-/LOD-Checks; 27 Fahrer-LOD-GLBs importiert |
| Sternenretter-Pilot | Commit f31feb4cacb43bb3cf49cd9a266849b2f8580cee; Lauf 46275459854 | 3 echte GLB-Imports, 202 Checks ohne Fehler, 3 Godot-Bilder |
| Finale Garage inklusive Fahrzeugkarten | Commit c8c1ed222f73496290fbb4e0a3a24e13689586a4; Lauf 46276789328 | Zwölf Bilder erfolgreich; Telefonbilder tatsächlich geöffnet und bessere Lesbarkeit bestätigt. |

Alle genannten Renderläufe verwenden **Godot 4.6.3.stable.official.7d41c59c4**, OpenGL Compatibility und Mesa llvmpipe. Das ist tatsächliches Software-Rendering auf dem autorisierten Repository-Runner. Die Workflows speichern Quell-SHA, Engineversion, Hashes und unveränderte Originalbilder.

## Sichtbefund

Comet behält seine ursprünglichen Farben und weiß/orangen Streifen. Die Lichtantwort des Lacks wird plastischer. Phantom zeigt ebenfalls stärkere Reflexionen. Glider verdeutlicht gleichzeitig eine verbleibende Grenze: Die farbbasierte Auswahl ist keine semantische Material-ID-Maske. Individuelle Lackfarben können helle neutrale Teile erfassen. Die richtige PBR-/Maskenproduktion bleibt ein konkreter Folgeauftrag.

Die vollständige Garage besitzt bereits eine 3D-Bühne, Plattform, Fahrzeuge, Fahrer, Werkzeuge und räumlichen Hintergrund. Dichte Navigation und technische Werte beanspruchen weiterhin viel Fläche. Die Telefonaufnahme beweist einen separaten Schriftfehler: Der Wertebalken deckelte Schrift in Canvas-Pixeln vor der Umrechnung auf logische Größe. Die Korrektur skaliert Beschriftung, Balken und Markierungen in derselben logischen Einheit.

Die vollständigen Garagenaufnahmen sind wegen unterschiedlicher automatischer Drehphasen keine pixelgenau ausgerichteten Bildpaare. Die isolierten Materialvergleiche nutzen pro Asset dieselbe Kamera und Beleuchtung. Der Sternenretter ist sichtbar in Godot importiert; seine Studioszene belegt noch keine Renn-, Kollisions- oder Fahrerabnahme.

## Unveränderte heruntergeladene Artefakte

| Artefakt | SHA-256 |
|---|---|
| LUMO-NEXTGEN-MATERIAL-46271419913 | ec99ea682d97304227c24a1ab62d089c557ab9ec6a95ae7520135b713a0b3f6d |
| LUMO-NEXTGEN-GARAGE-46274023479 | 3f201074f0b7d2ff468e33d00742d4be88bb4624d63015d63f7be3fbd9187cac |
| LUMO-STERNENRETTER-46275459854 | f6d24030a7da6943e3ee83bd7b645f67d68c6a03364efa7e7d852adc965da53c |

Originale Bilder, Manifeste und Logs stehen im Auslieferungspaket unter `renderer_evidence/`; ausgewählte Bilder zusätzlich unter `evidence/renderer/`.

## Grenzen und ursprünglicher Blocker

Der erste lokale X11-Versuch scheiterte an verweigerten Unix-Sockets. Der automatische Freigabereview lehnte den Eskalationsantrag ab. Diese Grenze wurde nicht umgangen. Die späteren Prüfungen fanden in unabhängigen autorisierten Repository-Workflows statt.

Headless-Logs allein bleiben kein Grafiknachweis. Die Rendererbilder belegen sichtbaren Import, Shaderausführung und UI. Sie belegen **keine Fold7-Bildrate, Thermik, Android-Mobile-Renderer-Abnahme oder visuelle Serienabnahme aller 24 Designs**. Den tatsächlich gebauten Godot-Pin nennt ausschließlich die APK-Provenienz. Die separate Blender-Originalansicht bleibt als Prüfung der unveränderten Comet-Hülle gekennzeichnet.

Die dedizierten Workflows und Capture-/Prüfskripte sind eingecheckt. Ihr Engine-Download wird gegen den offiziellen SHA-256 geprüft. Der gemeinsame Prüfbericht ordnet alle Resultate den jeweiligen Quellen zu.

## Finale Nachprüfung

Die geometrisch korrigierten Pilotdateien auf c8c1ed2 bestehen im Lauf 46276789351 wieder alle 202 Checks und drei Rendererbilder. Deren Original-ZIP hat SHA-256 76dec6049943f27cb072cc5b173873659a0c4111e9bdbb16bd60fbe104c155b3. Die finale Garage aus Lauf 46276789328 wurde unter SHA-256 51897e74d76cb8f2cc82be1fa16abc75e8a700afaed839388555cb80dc971d77 heruntergeladen. Bilder der korrigierten Werkstatt und Fahrzeugkarten wurden geöffnet; Zahlen und Labels sind nun deutlich lesbar. Korrigierte LOD0- und LOD2-Pilotbilder wurden ebenfalls geöffnet. Diese endgültigen Bilder ergänzen die im QA-Review getrennt beschriebenen früheren Aufnahmen.

## Produktionsfahrzeug-Vertrag nach tatsächlichem 2103-Racingfehler

Der 2103-Gesamtworkflow deckte eine veraltete Typannahme im Produktionsfahrzeugtest auf: Der aktive Werkslack ist nach dem Materialfinish ein ShaderMaterial. Die neue Prüfung bestätigt weiterhin ausdrücklich die Identität der importierten Originaltextur und ihren Farbfaktor. Factory-Repaint bleibt aus; eine zweite getunte Instanz besitzt ihr eigenes Material und verändert die Werksinstanz nicht. LOD-, Mechanik-, Fahrer-, Garagen- und Kaufverträge wurden erhalten.

Der Test ist jetzt zusätzlich Bestandteil des bestehenden Meshy-Runtime-Workflows. **Lauf 46279416733 auf a67345d72a5c055d56fa4447c964a02deddc564e erfolgreich:** Projekt 120 PASS/0 WARN/0 FAIL; Produktionsfahrzeuge 518 Assertions PASS; 14 Nahhüllen; zusätzliche Fahrer 333 Checks/0 Fehler. Die originalen fokussierten Logs und die Fahrerquellliste liegen unter `evidence/native-2104/`.

Original-Artefakt 15317636122: 44.081 Bytes, ZIP-SHA-256 `164929fdc2896bee34d15b1ec35c9b5385d8c4b30fdb851fbeda76202db4f352`. Lokal gegen den GitHub-Digest geprüft. Dies ist ein tatsächlicher Engine-/Mechaniklauf; die bereits geprüften Rendererbilder auf c8c1ed2 bleiben gültige Bilder der unveränderten produktiven Materialien/Geometrien. Eine physische Android-Performance-Abnahme folgt daraus nicht.

[Erfolgreicher nativer Workflow](https://github.com/Ullmann27/lumo-godot/actions/runs/46279416733).
