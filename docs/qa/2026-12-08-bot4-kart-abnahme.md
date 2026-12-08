# Bot 4 – unabhängige Kart-Abnahme (8.12.2026)

Basis: `work/lumo-master-kart-20261208` @ b8e61aaf1354f123e6e20182ce9d7de31f5b89b8.
Godot 4.6.3 stable, `--headless`, isolierter Nutzerordner (XDG), kein GPU, kein Gerät.

## 30 Rennen↔Menü-Rückkehren
```
godot --headless --path . -s res://scripts/tests/kart_return_30_acceptance.gd
```
Ergebnis: `{"checks":692,"returns":30,"failures":0,"finger_samples":1443,"worst_hand_mm":1.147,"driven":false}`.
Fenster rotieren 1812x2176, 2176x1812, 1600x2560, 2560x1600. Auswahl einmal gesetzt
(fox / gecko_velo / zauberwald / race / gemuetlich). Start per echter Berührung auf `Mode_race`,
Rückweg ResultSecondary → Garage-Zurück. Je Rückkehr geprüft: Kart sichtbar und Vorschau ohne
Befund; Auswahl unverändert; Hände ≤ 6 mm am Lenkrad-Griff (unabhängig über 60 Samples
gemessen, Fingerdrehung = Soll); Menümusik „garage“ läuft, kein Motor läuft; alle
NARROW_NAV-Ziele plus Mode_race, PlayFeaturedTrack, RotateKart*, Cup/Parcours/Event-Kacheln
sichtbar, im Sicherheitsbereich und ≥ 47,8 dp; ein Ziel je Fahrt wirklich berührt (öffnet,
schließt, Auswahl/Kart unverändert).
Rennziel wird beschleunigt (Standard). Echtes Fahren: `-- --drive-races` (nicht gelaufen).

Befunde (nicht geändert): Rivalen-Motorstimmen bleiben nach einem Rennen bis `configure_motors`
stehen (Produktionscode prüft `is_instance_valid`; Test ebenso).

## kart_menu_views_regression 116 dp ↔ 120 dp
Läuft auf b8e61aaf grün (80 Prüfungen, 0 Fehler). Ältere Stände (63b96e35) hatten in
`kart_menu_sections.gd` ein 116-dp-Minimum; Commit bf49931c („keep driver portraits at 120dp“,
1.12.) setzt `maxf(height,120.0)` + `ceilf` und ist Vorfahre von b8e61aaf. Der Test war richtig,
die UI damals falsch.

## Bilder (Software-Rendering, llvmpipe)
`scripts/tests/kart_bot4_menu_capture.gd`: 4 Formate (Fold innen hoch/quer, Tablet quer/hoch),
frisch und nach einer Rückkehr; Vorher = b004b1e1, Nachher = b8e61aaf. Ablage nicht im Repo
(`/tmp/lumo-anruf-20261208/bot4-bilder/`). Sternstände unterscheiden sich (anderes Nutzerprofil).
Nicht geprüft: echte GPU, Fold7, Touch auf Gerät.
