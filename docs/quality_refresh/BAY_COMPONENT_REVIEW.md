# Haibucht- und Reifenfunken: Komponentenprüfung

## Geltungsbereich und Ergebnis

Die hier dokumentierten Nachweise betreffen die tatsächlich gerenderten Einzelkomponenten. Sie ersetzen weder die vollständige Runde noch den Bildvergleich aus der normalen Rennkamera. Der Kandidat ist für die nächste integrierte Prüfung bereit; eine Abnahme auf dem gestalterischen Niveau der Referenzbilder ist damit nicht ausgesprochen.

Geprüfte Engine: **4.6.3.stable.official.7d41c59c4**, OpenGL Compatibility, Mesa llvmpipe, 1280 × 720. Das ist ein Software-Renderer auf dem Prüfhost und keine Fold7-Leistungsangabe.

## Iteration und unveränderte Spielregeln

Der erste Renderstand zeigte ein zu ovales Tier mit aufgesetzt wirkendem Maul. Der nächste Stand verwendet ein zusammenhängendes Torso-/Schnauzenprofil und Kieferschalen, korrekt interpretierte sRGB-Vertexfarben, räumliche Mundhöhle, Zähne, Augen und kontrollierte Flossenbewegungen.

Der lokale Maulmittelpunkt bleibt `(0, 2, 1.35)`, die Halbachsen bleiben `(1.60, 1.25, 0.62)`. Der Runtime-Owner behält Haiuhr, Warnphasen, Swept-Kontakt, Fangreaktion und sichere Rücksetzung. Die Art-Schicht besitzt keine zweite Trefferzone und keinen eigenen Fahr- oder Ereigniscontroller.

Der Feuerring behält die freie Öffnung von 5 m Radius. Ein segmentierter Metallbogen mit Fundamenten, Stützen, Verstrebungen und Ringaufhängung ersetzt die einfache Halterung. Die Flammen verwenden die bestehende Rennuhr. Vorwarngate und Rücksetzplattform bleiben Zuständigkeit des Streckenaufbaus.

Die bisherigen starren, 45 cm langen Driftkeile werden durch zwölf kurze, separat phasenversetzte Funken je Hinterreifen in einem Draw-Aufruf je Reifen ersetzt. Der Fahrzeug-Owner blendet sie bei Flug, Treffer und entfernter Detailstufe aus. Die vorhandenen Ladestufen bleiben erhalten; reduzierte Bewegung verringert die Funkenanzahl. Fahrer-, Sitz-, Arm- und Schweiftransforms werden durch diesen Eingriff nicht geändert.

Für die Wasserfenster verwendet der wartende Runtime-Kandidat den bereits vorhandenen Wasserfallshader mit Fallfäden und Schaum. Die Strahlgeometrie und die Warn-/Aktivitäts- und Kontaktregeln bleiben erhalten. Sein endgültiges Aussehen muss im integrierten Wasser-Erfolgs-/Fehlerfall überprüft werden.

## Reale Nachweise

| Stand | Lauf | Originalartefakt | Ergebnis |
|---|---|---|---|
| `b014807dfe64cdf2eb1e8bb14560bf8bdc7ea21f` | [46297665277](https://github.com/Ullmann27/lumo-godot/actions/runs/46297665277) | `15323619824`, 422.681 Bytes, SHA256 `bb909be9c2d914191ccc61a3a18f5c2281b25b3b5844d99d4a446e1fe4c454be` | Import, Geometrie und sieben Bilder vorhanden; Hai-Art ausdrücklich zur Überarbeitung zurückgegeben. |
| `87006e79ca424535ac157fcc7405012165a0dc71` | [46298630375](https://github.com/Ullmann27/lumo-godot/actions/runs/46298630375) | `15325256299`, 500.689 Bytes, SHA256 `480781c749db71056e0f5ae9537379a5775f3d3e5ad0e5e5303c273c116388e9` | Import, Geometrie und sieben echte Bilder bestanden; Front-, Seiten- und Schrägansicht sowie Ring und Ladestufen erfasst. Für die Rennansicht weiterzugeben. |

Die Original-ZIP-Dateien wurden heruntergeladen, ihre SHA256-Werte abgeglichen und die genannten Bilder tatsächlich angesehen. Keine KI-Konzeptgrafik wird als Laufzeitbild geführt.

Im zweiten Stand enthält der Hai **13.904 Dreiecke in 16 Mesh-Instanzen**, der Ring **5.376 Dreiecke in neun Mesh-Instanzen**. Der vorherige Ring hatte 51 Instanzen. Die Geometrieprüfung meldet keine ungültigen Koordinaten oder Normalen, keine nach innen gerichteten Rumpfnormalen und unveränderte Maultransforms während 300 Animationsschritten.

Die tatsächliche Komponentenansicht „fire_ring_approach“ meldet 92 Draw-Aufrufe einschließlich Hai, Ring, Schatten und Prüfaufbau; der vorherige Aufbau meldete 263. Die neutralen Lichtwerte wurden zwischen den Iterationen ebenfalls geändert. Dies ist deshalb keine kontrollierte Gerätebenchmark und kein Nachweis einer bestimmten Bildrate. Die Geometriebündelung verändert die Anzahl der sichtbaren Dreiecke nicht.

## Dateien und Herkunft

- `scripts/games/kart_reference_bay_visuals.gd`: Originale prozedurale Geometrie und deterministische sekundäre Animation.
- `assets/shaders/kart_reference_bay_fire.gdshader`: eigener räumlicher Flammenshader.
- `scripts/games/kart_tyre_sparks.gd` und `assets/shaders/kart_tyre_sparks.gdshader`: eigene begrenzte Kontaktfunken.
- `scripts/tests/kart_bay_visual_review.gd`: komponentenbezogene Geometrie- und Renderprüfung.
- Hooks in `kart_reference_runtime.gd` und `kart_vehicle.gd`: vorhandene Zuständigkeiten bleiben bestehen.

Es wurden dafür keine neuen Fremdmodelle, Texturen oder kostenpflichtigen Laufzeitdienste eingebunden. Der Wasserfallshader ist ein bereits vorhandenes Projektasset.

## Noch zu prüfen

- Tatsächliche Erfolgs- und Trefferbilder mit diesen Komponenten in der Haibucht.
- Lesbarkeit, Materialhelligkeit und Größenwirkung aus der normalen Rennkamera.
- Der kombinierte neue Küsten-/Beleuchtungsstand.
- Verhalten der Reifenfunken am vollständigen bewegten Kart, einschließlich Drift, Flug und Treffer.
- Zielgerätebildzeit, Speicherbedarf und längere Spielsitzungen.
