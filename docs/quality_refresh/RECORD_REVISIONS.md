# Streckenrevision, Fahrphysik und gespeicherte Rennen

Die maßgebliche Zuordnung liegt in `scripts/games/kart_record_revision.gd`.
`kart_tracks.definition(id)` ergänzt jede tatsächlich vorhandene Streckendefinition
um drei getrennte Felder:

| Feld | Bedeutung |
| --- | --- |
| `course_revision` | Revision der befahrbaren Geometrie oder der spielrelevanten Hindernis-/Oberflächenanordnung. Eine leere Zeichenfolge bezeichnet die unveränderte bisherige Kursfassung. |
| `physics_revision` | Gemeinsame Handlingregel, aktuell `p20261129-r2` für die zeitabhängig exponentielle Haftungsantwort. |
| `track_revision` | Kompatibilitätsschlüssel für Bestzeiten und Geister: Physikrevision allein oder `c<course_revision>_<physics_revision>`. |

Winter-Sprint und Dschungel erhalten ausdrücklich die Kursrevision
`20261129-r2`. Die beiden Referenzstrecken übernehmen ihre im gemeinsamen
Kursplan erklärte Revision. Weitere mechanische Änderungen sind anhand des
tatsächlichen Vorher-/Nachher-Plans zuzuordnen; ein reiner Materialwechsel
erzeugt keine erfundene Änderung des Streckenverlaufs.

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
`4.6.3.stable.official.7d41c59c4` tatsächlich **268 Prüfungen** bestanden.
Der Test verwendet die tatsächliche Records-Klasse mit einer ausschließlich
für diesen Lauf erzeugten Datei. Er speichert alte Daten, schreibt einen
gültigen Rekord unter der neuen Revision und lädt beide Generationen erneut.
Geprüft werden außerdem die Freischaltungen, alle 20 Streckendefinitionen,
die Fortsetzungsregeln und der echte binäre Ghost-Codec.

Die Anwendung behält ohne ausdrücklich injizierten Testpfad ihre bisherige
Datei `user://kart_holographic_records.cfg`. Die Testdatei wird anschließend
entfernt; ein vorhandener Nutzerspielstand wird dabei nicht bearbeitet.

Der lokale Bericht `evidence/record_revisions.json` dokumentiert diesen
Quellen- und Persistenztest. Die tatsächliche Wiederaufnahme innerhalb
der vollständigen Rennszene benötigt zusätzlich deren Laufzeitprüfung.
Dieser Bericht enthält keine Aussage über Grafikqualität oder Geräte-FPS.
