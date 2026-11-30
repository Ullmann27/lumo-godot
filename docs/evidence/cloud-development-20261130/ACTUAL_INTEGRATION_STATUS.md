# Tatsächlicher Integrationsstand am 30.11.2026

## Bestätigte Änderung

Die gemeinsame Integration übernimmt die positionsgetreue Aufnahme sichtbarer Flächen aus dem geprüften Capturefix `2c35597d8c0bf4c85ac7f78e814c4922efdf1c7d`. Der bisher verwendete Godot-4.6.3-Aufruf `Mesh.get_faces()` rundet seine TriangleMesh-Hilfsgeometrie auf 0,1 mm. Die neue Aufnahme liest die ursprünglichen Float32-Vertices und Indices sämtlicher sichtbarer Oberflächen, erhält Dreieckslisten/-streifen samt Windung und meldet ungültige Formate als Fehler. Der kanonische Komponenten-/BVH-Prüfer bleibt unverändert.

16 echte Engineprüfungen bestanden, einschließlich einer reproduzierten 20-Mikrometer-Quantisierungsabweichung, mehrerer Oberflächen, indexierter/nicht indexierter Geometrie und Negativfällen. Das bestehende Fleet-Gate führt diese Prüfung jetzt zusätzlich aus. Der vollständige ursprüngliche Umfang von 48 Zellen plus PCK und das nicht überspringbare Abschlussgate bleiben erhalten.

## Geometrie und sichtbare Qualität

| Stand | Tatsächliche samples | Fehlerhafte samples | Befunde | Bewertung |
| --- | ---: | ---: | ---: | --- |
| Original Kupferpfeil, neue positionsgetreue Aufnahme | 27 | 27 | 117 | Geometrie fehlgeschlagen |
| Separater V2-Kandidat, frischer ResourceLoader-Import | 27 | 0 | 0 | Nur Geometrie bestanden; visuell abgelehnt |

Jedes Sample enthält alle 34.320 Original-Fahrerdreiecke. Die vollständigen Skinbuffer und Topologie stimmen mit dem Original und den R03-Skinpins überein. Keine Hände-/Fußprüfung hebt die offenen übrigen Befunde auf.

Die 292 ursprünglichen Rohdateien, beide Aufnahmemethoden und RED/GREEN-Berichte sind in [Checkpoint 4083bb8](https://github.com/Ullmann27/lumo-godot/commit/4083bb8492bffca150d8fce1f66bbf36fdecb7b6) gesichert. Das XZ-Archiv hat SHA256 `b42eaada8255a673e696ae772277c16a12551054f764b23b5052104c582a9075`. Die unabhängige Formanalyse und der fehlende echte Sitzauflagenanschluss stehen in [Checkpoint a76c7f6](https://github.com/Ullmann27/lumo-godot/commit/a76c7f6173d7798aea5c498386bf8aaff2159802).

Acht tatsächliche Blender-Cycles-CPU-Vergleichsbilder des Originals und V2 zeigen erhebliche polygonale Verluste an Lehne, Sitzfläche und hinterem Haubenbereich. V2 ist daher kein akzeptiertes Produktionsmodell. Die dafür verwendete Rendererquelle ist im Repository erhalten. Diese Modellprüfung ist keine Godot-Raster- oder Geräteabnahme.

Die experimentellen Generatoren und Modelle bleiben auf ihrem separaten Entwicklungszweig. Dieser Integrationsschritt ersetzt keine Produktionsmodelle, keinen Fahrer, keinen Sitzanker und keine Modellregistrierung. Die vollständige Reparatur der 24 Designs und die gesamte 648-Sample-Abnahme bleiben offen. Der ältere vollständige Befund 648/2.457 bleibt als Nachweis der damaligen Aufnahmemethode erhalten und wird nicht pauschal entwertet.

## Android-Host und parallele Arbeit

Der bestehende lokale ARM64-/Universal-Bauweg aus [PR566](https://github.com/Ullmann27/lumo-lernen/pull/566) und der gebundene Kandidatenimport aus [PR567](https://github.com/Ullmann27/lumo-lernen/pull/567) sind im Hostcommit `1bd7c7a8792dd3b8c34c67773021c211062bd890` nachvollziehbar zusammengeführt. Beide Eltern und alle 19 Merge-Dateien wurden zurückgelesen; 86 fokussierte Prüfungen bestanden. Die vorhandenen Signatur-, Paket-, Version-, ABI-, PCK- und Ressourcenprüfungen bleiben aktiv. Originalsignierer: `a6b1ef61bf59db4e0794c742aeb3b5506d130f4d21175c9975140e6acdb80702`.

Der direkte `scripts/build_unified_apk.sh` nimmt den geprüften nativen Kandidaten entgegen. Der einargumentige Portable-Wrapper leitet solche Zusatzoptionen nicht weiter und wird dafür nicht beworben.

## Infrastruktur und Freigabestatus

Die lokale Arbeitsumgebung ging während der Durchführung mehrfach vollständig verloren. Die Ursache ist nicht gesichert. Quelländerungen und tatsächlich erreichte Nachweise wurden deshalb früh auf GitHub gesichert. Ein Wiederherstellen der Werkzeuge oder ein erfolgreicher Vertragstest ist kein abgeschlossener APK-Bau.

GitHub-main ist im belegten Inventar nicht geschützt; dem verfügbaren Connector fehlen Administrationsrechte. Regulärer authentifizierter Git-Transport zu den privaten GitLab-Repositories ist noch blockiert. GitLab hat im aktuellen Host-Vorlauf vor Runnerstart `ci_quota_exceeded` gemeldet. Der Render-Blueprint ist nur geplant, ohne gestarteten Dienst oder Build; restliche Account-Kontingente und Null-Ausgabenbegrenzung sind nicht belegt.

Dieser Bericht behauptet keine vollständige GitHub-/GitLab-Abnahme, keinen Android-Gerätestart und keinen Nullstand. Ein anschließend tatsächlich erzeugter PCK/APK-Testkandidat erhält eigene exakte Quell-/Ressourcen-/Abhängigkeits-/Signatur- und Bytebelege und bleibt bis zur vollständigen Prüfung ausdrücklich gesperrt für die Gesamtfreigabe.
