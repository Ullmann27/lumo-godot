# Streckenrevision, Fahrphysik und gespeicherte Rennen

Die maßgebliche Zuordnung liegt in `scripts/games/kart_record_revision.gd`.
`kart_tracks.definition(id)` ergänzt jede tatsächlich vorhandene Streckendefinition
um drei getrennte Felder:

| Feld | Bedeutung |
| --- | --- |
| `course_revision` | Revision der befahrbaren Geometrie oder der spielrelevanten Hindernis-/Oberflächenanordnung. Eine leere Zeichenfolge bezeichnet die unveränderte bisherige Kursfassung. |
| `physics_revision` | Gemeinsame Handlingregel, aktuell `p20261129-r2` für die zeitabhängig exponentielle Haftungsantwort. |
| `track_revision` | Kompatibilitätsschlüssel für Bestzeiten und Geister: Physikrevision allein oder `c<course_revision>_<physics_revision>`. |

Der Recovery-Stand `3e606efdb2023f186f2888d7d81eff7391092f66` dokumentiert
einen Vorher-/Nachhervergleich der 18 bestehenden Welten und ordnet geänderte
Kicker, Beschleunigungsfelder oder Engstellen genau 16 Strecken zu.
Sie erhalten ausdrücklich die Kursrevision `20261129-r2`: Sonnenhafen,
Himmelsinseln, Hologramm-City, Crystal Canyon, Jungle Temple, Candy Cloud,
Volcano Night, Winter-Sprint, Galaxy Ringway, Desert Drift, Learning Lab,
Dschungel, Windwerk, Vulkanexpress, Wolkensturm und Kristallflut.
Zauberwald und Riesengarten behalten ihre bisherige Kursrevision.
Die beiden Referenzstrecken übernehmen ihre im gemeinsamen Kursplan erklärte
Revision. Ein reiner Materialwechsel erzeugt keine erfundene Änderung des
Streckenverlaufs.

## Beste Zeiten und Geister bleiben erhalten

Der bestehende Records-Schlüssel behält seine Strecken-, Kart-, Schwierigkeits-,
Passagen- und Formatanteile. Hinzu kommt die kombinierte Revision. Vorherige
Bestzeiten und Geister werden nicht gelöscht, überschrieben oder als Zeiten
unter den neuen Regeln ausgegeben. Freischaltungen bleiben unverändert.

Der gemeinsame Dateicodec verwendet weiterhin dasselbe binäre Transportformat.
Die Prüfsumme der Streckenkennung umfasst jetzt zusätzlich die kanonische
Revision. Dadurch ist ein Geist nach einer geänderten Haftungs- oder
Hindernisregel auch bei unveränderter Mittellinie nicht scheinbar kompatibel.

## Aktive Fahrt und bereits abgeschlossenes Ergebnis

`course_from_saved_revision(saved)` liest das alte Referenzformat sowie neue
Physik- und kombinierte Revisionen. Unbekannte oder fehlerhafte Formate werden
nicht still zu einer unversionierten Strecke.

`can_resume(saved, definition, completed=false)` prüft für aktive Positionen
die Kursrevision. Ein reiner Handlingwechsel verhindert damit nicht die
Fortsetzung auf derselben befahrbaren Strecke. Bereits abgeschlossene
Ergebnisse bleiben zur noch ausstehenden Bestätigung beziehungsweise
Belohnungsabwicklung zugänglich. Das fortgesetzte Rennen bleibt wie bisher
für einen neuen gültigen Geist gesperrt.

## Prüfung

`scripts/tests/kart_record_revision_regression.gd` hat in Godot
`4.6.3.stable.official.7d41c59c4` am 29.11.2026 erneut tatsächlich **306
Prüfungen** bestanden (Prozessende 0; 0,36 Sekunden für diesen Komponentenlauf).
Der Test verwendet die tatsächliche Records-Klasse mit einer ausschließlich
für diesen Lauf erzeugten Datei. Er speichert alte Daten, schreibt einen
gültigen Rekord unter der neuen Revision und lädt beide Generationen erneut.
Geprüft werden außerdem die Freischaltungen, alle 20 Streckendefinitionen,
die Fortsetzungsregeln und der echte binäre Ghost-Codec.

Die Anwendung behält ohne ausdrücklich injizierten Testpfad ihre bisherige
Datei `user://kart_holographic_records.cfg`. Die Testdatei wird anschließend
entfernt; ein vorhandener Nutzerspielstand wird dabei nicht bearbeitet.

Der Bericht `evidence/record_revisions.json` dokumentiert den vorherigen
268-Prüfungen-Stand. Der neue 306-Fall-Test wurde im Nullstand-Abgleich frisch
ausgeführt; alle 80 eingebundenen Quelldateien waren bei der anschließenden
Hashprüfung unverändert. Der Executor wurde danach erneut zurückgesetzt,
bevor die neuen Rohdateien remote gesichert waren.
`evidence/nullstand_track_recovery_summary_20261129.json` bewahrt deshalb
explizit den tatsächlichen Werkzeugbefund und die bekannten Quellblobs als
transkribierte Zusammenfassung. Es ist kein vorgeblicher Originalbericht.
Die finale CI muss den vollständigen Kandidaten erneut prüfen und die
originalen Protokolle erhalten.

Die tatsächliche Wiederaufnahme innerhalb der vollständigen Rennszene benötigt
zusätzlich deren Laufzeitprüfung. Diese Berichte enthalten keine Aussage über
Grafikqualität oder Geräte-FPS.
