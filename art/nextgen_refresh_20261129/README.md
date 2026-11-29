# Maschinenlesbare Kart-Produktionsaufträge

`production_orders.json` überführt ausschließlich die vorhandenen Aufträge aus `MASTERPLAN.md`, `KART_GAMES_PRODUCTION.md` und `DELIVERY_COVERAGE.md` in strukturierte Arbeitspakete. **Alle Aufträge stehen auf `planned_not_produced`.** Dieses Paket produziert keine Fahrzeuge und verändert keine Laufzeitquelle.

## Umfang und Verwendung

- `vehicle_orders`: genau 19 eindeutige verlangte Fahrzeugthemen mit den abgeglichenen Arbeitsnamen, Prioritäten, bestehenden Designs, konkreten Modell-/Materialarbeiten und sichtbaren Abnahmekriterien.
- `pipeline_steps`: die zwölf vereinbarten Produktionsstufen. Jeder Fahrzeugauftrag enthält zwölf zugehörige `stages` mit konkreten geplanten Abgabepfaden.
- `quality_reference_program`: Comet, Glider und Phantom zuerst als Materialreferenzen. Comet verweist auf KART-01 und wird nicht doppelt beauftragt; Glider und Phantom erhalten eigene Referenz-Abgabepläne.
- `existing_references`: vorhandene Dateien, ausschließlich anhand des exakten Git-Baums nachgewiesen. `git_blob_oid` ist eine Git-Objektkennung, kein erfundener SHA-256 des Assets. Die Prüfung behauptet keine neue Sicht- oder Laufzeitabnahme.
- `budget_proposals`: ausschließlich vorgeschlagene Startwerte aus den Berichten. Die Dreiecksbereiche gelten für die Außenhülle allein; 60 Hz und 16,7 ms sind Ziele, keine hier gemessenen Ergebnisse.

Für einen Auftrag zuerst `production_brief`, `disposition`, die bestehenden Referenzen und die gemeinsamen Verträge lesen. Dann die zwölf Stufen in Reihenfolge abarbeiten. Zu jeder Stufe gehören die Aufgaben und sichtbaren Kriterien aus `pipeline_steps` sowie die aufgelösten Pfade aus dem Auftrag. Ein Lieferpfad mit `planned_not_created` bezeichnet eine zukünftige Abgabe; er ist kein vorhandenes Asset. Bedingte Emissions-/Low-Profil-Abgaben sind im gemeinsamen Liefervertrag ausdrücklich markiert.

## Bestehendes bewahren

Arbeitsnamen ändern keine gespeicherten Design-IDs. Comet, Koloss, Werkmeister, Mondsprint, Schneewacht und die benannten Flottenfamilien werden bevorzugt überarbeitet oder differenziert. Neue Identitäten benötigen zuerst eine begründete Entscheidung im Konzeptschritt. Bestehende Freischaltungen, Fahrzeugwerte, Mechanik, Fahrer, Tuning und Originaldateien bleiben bis zur abgenommenen Ersatzlieferung erhalten.

Die vorhandene Produktionshierarchie ist maßgeblich. Der unabhängige Sternenretter-Pilot dient beim Feuerwehrthema nur als möglicher Ausgangspunkt; seine Anker und Achsen werden nicht als Flottenvertrag übernommen. Es darf genau ein sichtbarer und animierter Radsatz entstehen.

## Abgabe und Kontrolle

Die `.gdignore` trennt diese Planungsablage von Godots Import. Auch alle vorgeschlagenen Produktionsdateien liegen zunächst unter dieser Ablage. Erst nach Abnahme werden passende Laufzeitdateien über die bestehenden Produktionsverzeichnisse und Manifeste eingebunden. Editierbare Blender-/Texturquellen werden nicht automatisch in die APK übernommen.

Die Struktur wurde auf 19 eindeutige Themen, zwölf Stufen je Auftrag, alle Git-Referenzen, konkrete geplante Pfade ohne Doppelbelegung und explizite Planungszustände geprüft. Die genauen Zahlen stehen in `structural_validation`. JSON kann ohne Sonderwerkzeug mit `python3 -m json.tool art/nextgen_refresh_20261129/production_orders.json` gelesen werden. Eine neue Art-, Godot-, Geräte- oder APK-Abnahme wird durch diese Strukturprüfung nicht ersetzt.
