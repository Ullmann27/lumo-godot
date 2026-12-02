# Vollständiger Flottenvergleich und Korrektur der Fernmodelle

## 1. Tatsächlich belegter Ausgangsfehler

Der vollständige Renderer-Vergleich zeigt einen konkreten Bruch zwischen Nah- und Fernansicht: Die 14 Meshy-Nahhüllen wechseln in LOD1 und LOD2 auf andere, zuvor modellierte Fleet-Karosserien. Silhouette, Anbauteile und teilweise die Lackierung ändern sich dabei wesentlich. Das ist mehr als eine normale Verringerung kleiner Details.

Der Fehler wurde am Produktstand `a67345d72a5c055d56fa4447c964a02deddc564e` reproduziert. Der separate Aufnahme-Harness stammt aus `67a20df779b9c18112a0d2ea000b7cc740d16737`. [Tatsächlicher erfolgreicher Renderer-Lauf 46283384984](https://github.com/Ullmann27/lumo-godot/actions/runs/46283384984).

Besonders klar ist Boru Rally: Die orange, geschlossene Front mit breiter Stoßstange und seitlichen weißen Flächen wird in der Entfernung durch einen niedrigeren, sandfarbenen Buggy mit vier Dachscheinwerfern ersetzt. Glider wechselt von der hellblauen verkleideten Karosserie zu einer deutlich anderen offenen Flügelkonstruktion. Aurora GT, Koloss und Nala Comet zeigen ebenfalls auffällige Formwechsel. Alle fünf Flottenübersichten und ausgewählte Originalaufnahmen wurden zusätzlich zur automatischen Erfassung visuell geprüft. Die zehn übrigen, durchgehend aus der modellierten Fleet-Familie aufgebauten Designs zeigen diesen konkreten Familienwechsel nicht.

Die technische Ursache liegt in der bisherigen Zusammenstellung: Nur LOD0 erhielt die neue Nahhülle; die vorhandenen LOD1/2-Hüllen blieben als andere Modelle bestehen. Ein höherer Glanzwert oder eine größere Textur allein kann diesen Geometriewechsel nicht beheben.

## 2. Umfang und Reproduzierbarkeit der Vorher-Prüfung

| Teil | Nachweis |
|---|---|
| Flotte | Alle 24 bestehenden Produktionsdesigns, keine zusätzlichen Test-IDs |
| LOD0 | Je drei Ansichten, insgesamt 72 Original-PNGs |
| LOD1 und LOD2 | Je eine vordere Dreiviertelansicht, insgesamt 48 Original-PNGs |
| Hintergrund | Drei leere Referenzbilder zur Prüfung tatsächlich sichtbarer Fahrzeugpixel |
| Quellen | 60 verwendete Quellblobs gegen den exakten Produkt-Commit verifiziert |
| Engine | Godot 4.6.3.stable.official.7d41c59c4 |
| Renderer | Mesa llvmpipe, tatsächliche Software-GL-Ausgabe, Profil high, 1280 × 960 |
| Fahrer | Original Lumo, gleiche eingefrorene Pose nach 18 Schritten zu je 1/30 Sekunde |
| Auswahl der Fernstufen | Bestehende Distanzlogik bei 17 und 37 Metern; danach gleiche vergrößerte Inspektionskamera |

Die Fernbilder sind ausdrücklich vergrößerte Diagnoseansichten. Sie behaupten nicht, dass ein Fahrzeug im normalen Rennen aus 37 Metern gleich groß dargestellt wird. Kameravergrößerung, festgehaltene Pose und deaktivierter autonomer Animationsfortschritt dienen der Vergleichbarkeit. Beleuchtung und Fahrzeugmaterialien stammen aus dem vorhandenen Projekt; keine nachträgliche Bildretusche.

Unverändertes Originalartefakt: `LUMO-NEXTGEN-FLEET-46283384984`, Artefakt-ID `15319895316`, 43.699.792 Bytes. Im Lieferpaket heißt die identische ZIP-Datei `renderer_evidence/fleet-before.zip`.

SHA-256: `d5699abf18d49190e0814e88468e4354f3d385b2f12d7a984f0c24185a48779d`.

Das Archiv enthält alle 120 Fahrzeugbilder, die drei Hintergrundbilder, fünf daraus abgeleitete Übersichten, Engine-/Quellidentitäten, Parser-/Import-/Renderlogs sowie beide JSON-Nachweise. Ein erfolgreicher Aufnahme-Workflow bescheinigt vollständige, quellengebundene Aufnahmen; er macht den darin sichtbaren Fahrzeugfehler nicht zu einem bestandenen künstlerischen Qualitätskriterium.

## 3. Beauftragte direkte Korrektur

Für jede der 14 tatsächlichen Nahhüllen werden zwei eigene vereinfachte GLBs aus ihrer Originalgeometrie abgeleitet. Die Grenzen betragen zunächst 8.000 beziehungsweise 3.000 Dreiecke je Hülle. Die Ableitungen enthalten UVs und gültige Normalen, aber keine kopierten Material- oder Texturbilder. Die Laufzeit verwendet über alle drei Detailstufen dieselbe originale Farbbildressource und denselben fahrzeugeigenen Materialzustand.

Alle drei Stufen verwenden dieselbe Einpassung aus dem Originalmodell. Eine getrennte Skalierung jeder reduzierten Boundingbox würde trotz ähnlicher Form einen neuen Größensprung erzeugen und ist deshalb ausgeschlossen. Die neue Familie wird nur gemeinsam übernommen, wenn alle drei Modelle verwendbar sind. Bei unvollständigen Quellen bleibt die vollständige bisherige Fleet-Familie als zusammenhängender Rückfall erhalten.

Originale Nahhüllen, Originaltexturen, Chassis, Räder, Anker, Fahrer, Fahrphysik, Design-IDs, Käufe und Tuningzuständigkeit bleiben erhalten. Die beiden Fernstufen sind eine gezielte Produktionskorrektur; vollständige neue High-Poly-Modelle, Materialmasken oder gebackene Normal-/AO-Karten werden dadurch nicht behauptet.

## 4. Abnahmevertrag und aktueller Modulstatus

Beim ersten Anlegen dieses Berichts sind die 28 abgeleiteten GLBs und die Laufzeitanbindung in Arbeit. Eine Nachher-Abnahme wird erst nach tatsächlichem Export, Import, Vertragstest und erneutem Renderer-Vergleich eingetragen.

Verbindliche Prüfungen: Quellenhashes und unveränderte Originaldateien; reale Index-/Dreieckszahlen; genau eine Surface; endliche Positions-/UV-Werte; gültige referenzierte Normalen; keine duplizierten Bilder; begrenzte AABB-Abweichung; gemeinsamer Transform und Materialzustand; vollständiger Rückfall; unveränderte Mechanik; alle 24 Designs im erneuten Renderer-Lauf. Erst der geprüfte neue Produkt-Pin darf in den nächsten Flutter-/Android-Kandidaten übernommen werden.

Die ergänzende vollständige binäre Materialprüfung der 14 Original-GLBs steht in `FLEET_MATERIAL_INVENTORY.md`. Dort gefundene 111 referenzierte Nullnormalen betreffen die unveränderten Ausgangsdateien. Die neue Ableitung prüft ihre eigenen Normalen ausdrücklich; eine pauschale nachträgliche Freigabe der Originaltopologie wird daraus nicht abgeleitet.

Physische Android-Bildraten, Fold7-Thermik, dynamische Rennen und andere Fahrerposen sind außerhalb des statischen Software-Renderer-Vergleichs. Die integrierte Android-Abnahme und die geplante Geräteprüfung bleiben separate Nachweise.
