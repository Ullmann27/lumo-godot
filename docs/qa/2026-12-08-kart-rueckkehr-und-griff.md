# LUMO Kart: MASTER-Nachtest mit 30 Rückkehrten, APK-2134-Quellbasis

Godot 4.6.3, native Referenz b004b1e10034ceff9371d441ef0797b5e5b010a4.
Der Folgepatch ändert nur den Testumfang gegenüber dem bereits geprüften
Bühnen- und Fingerfix. Keine APK, kein Upload, kein Push, keine CI-Minuten.

## Zwei getrennte Läufe
- `after-return-30.log`: 30 Wiederholungen in einer laufenden Spielszene.
  Weltstart, künstlich ausgelöste Ergebnisphase, Original-Ergebnisaktion,
  Streckenauswahl und „Zurück“ im echten Kart-Hauptmenü, keine Fahrprüfung.
- `after-return-30-driven.log`: derselbe Ablauf mit 30 physisch simulierten
  Rennen auf Dino-Schlucht. Ein Steuerungshelfer bedient Gas/Bremse/Lenkung;
  die Produktionsphysik bewegt die Fahrzeuge. 3 Läufe mit fünf Gegnern,
  27 tatsächliche Zeitfahren. Der Abschluss wird nicht künstlich ausgelöst:
  je Rennen müssen zwei Runden, 16 Kontrollpunkte und das vom Spiel gesetzte
  Abschlussflag vorliegen.
- Beide Läufe setzen drei unterschiedliche Fold-ähnliche Fensterformate.
  Die gewöhnlichen Heimkehrten beinhalten keine absichtlich erzeugten Fehler.
  Gezählt werden die Freigabe der alten Rennwelt, der unverändert gewählte
  Wagen, eine neue Menüinstanz, funktionierende Kamera-/Vorschaustruktur und
  kein unnötiger Austausch der gesunden Vorschau. Die injizierten Bild- und
  Strukturfehler werden unabhängig davor und danach geprüft.
- Menüzeiten sind Wanduhrwerte eines CPU-Laufs einschließlich Wiederaufbau
  und Test-Frames, kein FPS- oder GPU-Nachweis. CPU-Schritte sind stichprobenartig.
  Headless erzeugt keine tatsächlichen Bilder. Keine Bestätigung auf einem Fold7.

## Bekannter Altbefund
Der zusätzliche Alt-Test `lumo_kart_animation_review.gd` für seinen separaten
Review-Rig ist vor **und** nach der Änderung bei 121 von 379 Prüfungen rot;
der größte Kontaktfehler ist mit 93,87568 mm gleich. Die beiden Rohlogs
`baseline-animation-review.log` und `after-lumo_kart_animation_review.log`
sind unverändert aufbewahrt. Der Test wurde nicht geändert, nicht geschwächt
und zählt nicht als bestanden. Der neue Test für den tatsächlichen Lenkradgriff
im ruhigen Kart-Hauptmenü wird separat gewertet (3/3).

Der vollständige Fahrzeug-Animationstakt (`kart._process`) bestätigt den
separaten ruhigen Griff ebenfalls mit 0,05595 Grad und maximal 1,03929 mm
(`diagnostic-full-vehicle-clock.log`). Unveränderte Regressionen:
`kart_character_pose_regression` 2.287/2.287, `kart_seated_root_regression` 63/63,
`kart_body_motion_regression` 144/144.

Der alte Review baut den Adapter ohne das produktive Sitz-Fitting auf.
Ein **isolierter Diagnosevergleich**, kein Ersatz für den offiziellen Test,
verwendete in beiden Versionen das echte Sitz-Fitting bei identischen
Grenzen: gleicher schlechtester Handkontakt von 1,07937 mm statt 93,87568 mm;
6 rohe Beinwinkel-Vergleiche scheitern dann in beiden Versionen bei aktivem
Bein-IK. Logs: `diagnostic-baseline-with-seat.log` und
`diagnostic-legacy-with-seat.log`. Das erklärt die alten Hand-Befunde, macht
den Review aber weder grün noch eine der Befundgrenzen weicher.

## Vollständiger beschleunigter Lauf
30/30 Rückkehrten, 279 Checks, 0 Fehler. Menü-Rückkehr als nicht gerenderter
Wanduhrwert über 30 Messungen: Median 3.963,307 ms, 95%-Wert 4.703,654 ms,
Maximum 5.504,250 ms. Die beiden parallelen Headless-Läufe teilen eine CPU;
diese Messung belegt keinen schnellen Start am Handy.

Die drei Fensterformate wurden separat im laufenden Hauptmenü rückgelesen:
1.845×1.940, 1.812×2.176 und 2.176×1.812. Godot belegt dafür die logischen
3D-Zielgrößen 1.280×1.345, 1.280×1.537 und 1.280×1.065. Alle drei hatten
ein aktives Hauptmenü. Quelle: `diagnostic-fold-layout.log` (Struktur, keine Pixel).

## Vollständiger Lauf mit echter Rennphysik
30/30 aufeinanderfolgende Dino-Schlucht-Rennen und Rückkehr ins wirkliche Home,
60 gefahrene Runden, 85.417 Physikschritte, 309/309 Prüfungen; Exit 0.
Je Rennen zwei Runden und mindestens 16 Kontrollpunkte, zusammen drei
Standardrennen mit fünf Gegnern und 27 Zeitfahren.
1.440 stichprobenartige CPU-Messungen für Fahrereingabe/Physik/Fahrzeuganimation:
Median 0,940 ms, p95 3,173 ms, max. 90,360 ms. Einzelne CPU-Ausreißer sind
damit weiterhin vorhanden. Die Menü-Rückkehr brauchte headless im Median
4,021 s (p95 4,658 s; max. 4,909 s) einschließlich Aufbau und Test-Frames.
Keine Aussage zur Framerate auf Android oder zur Sichtbarkeit tatsächlicher
Bildpixel; der ursprüngliche Fold7-Ausfall ist weiter auf dem Gerät nachzuprüfen.
