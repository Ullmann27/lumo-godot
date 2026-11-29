# Laufender erster Abgleich: weitere konkrete Fehler und Nachweise

Dieser Zwischencheckpoint schließt den ersten Durchgang noch nicht ab. Die drei vom Nutzer verlangten zusätzlichen Prüfungsrunden beginnen erst nach dessen vollständigem Abschluss.

## Reparaturen

- Der neue Bestandsstrecken-Dekorator wurde auch aus einer reinen Materialvorschau ohne aufgebauten Kurs aufgerufen. `curve == null` führte zu einem tatsächlichen Laufzeitfehler. Er überspringt nun unaufgebaute Kurse, ohne deren spätere Dekoration als erledigt zu markieren. Die echte Material-/Batchprobe besteht unter Godot 4.6.3 mit unveränderten Produktressourcen.
- Die historische Video-Farbprüfung verlangte überall mindestens 1,07 Sättigung. Sonnenhafen verwendet bereits in der unveränderten Ausgangsquelle `b69baef` ausdrücklich 1,02 (Blob `c09d479e18075f97af3d2af28ec7e63f0356cfc6`). Die Prüfung vergleicht nun den realen Environment-Wert mit dem jeweiligen verbindlichen Streckenprofil. Es wurde kein Produktwert für die Prüfung angehoben. Fehlgeschlagene Hilfsprüfungen ergeben jetzt eine tatsächliche FAIL-Ausgabe und Exit 1.
- Vier ältere Importjobs wurden nach 180/240 Sekunden mitten in laufenden Assetimports abgebrochen. Ihr Importlimit beträgt jetzt 600 Sekunden, mit derselben Godot-Version und serieller Szenenverarbeitung. Ihre fachlichen Prüfungen bleiben bestehen.
- Die x5-Messung hatte keine zusammenhängend ruhige Normalfahrphase verlangt und schloss aufgesetzte Rampen nicht aus. Zehn gezielte Gegenbeispiele scheitern am exakten alten Runtimeblob; der neue Messer besteht 23 Fälle. Der 100-ms-Gesamtlauf auf dem korrigierten Quellstand bleibt bis zu seinem tatsächlichen Ergebnis offen. An Fahrphysik, Grenzwert 4,97–5,03 und real gemessenen Positionsdifferenzen wurde nichts gelockert.
- Die neue zusätzliche Meshy-Lichtprüfung unterstellte zwei importierte Lichtmaterialien bei allen 14 Modellen. Die tatsächlich vorhandenen Quellmaterialien unterscheiden sich. Der Nachfolger prüft die vorhandenen Originalflächen und zusätzlich den echten Neon-/Unterbodenpfad der drei betroffenen Modelle. Sein neuer vollständiger Lauf ist noch offen.
- Die Cutter-Reparatur bewahrt indexierte Vertexverbindungen statt Dreiecksecken durch Float32-kritisches Welding wieder zusammenzuführen. Neun Blenderregressionen bestehen; die reproduzierte offene Fixture geht von 116 auf 0 offene Kanten. Noch keine neue Serien-GLB ist hiermit zur Laufzeit aktiviert.

## Frische Nachweise und ihre Grenzen

- Host `c535bf9a1489fc19d679d7886107e6ad2e3cf780`: 66 Fluttertests, 22 Pythonprüfungen, Analyse des begrenzten Dartumfangs und tatsächlicher 20-Strecken-Namensvergleich bestanden. Rohbelege liegen im Hostrepository.
- Gemeinsame native Arbeitsquelle: Godot `4.6.3.stable.official.7d41c59c4`, Import in 69,448 Sekunden bestanden; überwachte Produktquellen vor/nach unverändert. Dieser lokale Lauf enthält die in diesem Checkpoint aufgeführten Patches und ist kein vorweggenommener Android-/PCK-Beleg.
- Die Komponentenprobe für Materialvorschauen verwendet unveränderte Produktionsquellen und deren tatsächliche Shader. Der abhängigkeitsspezifische Testrahmen besitzt keinen Ersatzspielcode.
- Die fünf geänderten Workflowdateien sind als YAML und ihre insgesamt 41 Shellblöcke syntaktisch geprüft. Keine vorhandene Jobstufe wurde entfernt.
- Der neue Probe-Runner nennt bei einem Fehler außerdem den tatsächlichen Prozess-Exitcode, Enginefehler, Zeitüberschreitung und gefundenen Erfolgsmarker. Ein Enginebanner allein gilt weiterhin nicht als Erfolg.

Offen bleiben insbesondere vollständige korrigierte Renn-/Bildläufe, Fahrerfreiraum der gesamten Flotte, gebundener finaler Host/PCK-Kandidat sowie dessen Androidtour. Das vorhandene Androidtour-Verfahren installiert und bedient eine echte APK im Emulator; es ist vom Linux-PCK-Test und einer physischen Fold7-Messung getrennt.
