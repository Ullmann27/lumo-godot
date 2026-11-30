# Erste Abnahme: Sicht, Quellenbindung und weitere konkrete Reparaturen

Die erste gemeinsame Abnahme bleibt offen. Die drei zusätzlich verlangten
vollständigen Durchgänge haben noch nicht begonnen. Dieser Bericht setzt
`FIRST_PASS_FIXES_2.md` fort; die vierte frühere Chatquelle ist weiterhin nicht
eindeutig zugänglich (`CHAT_SOURCE_COVERAGE.md`).

## Tatsächliche neue Befunde und Änderungen

| Bereich | Beobachteter Fehler | Änderung und belegter Stand |
| --- | --- | --- |
| Tiefenrausch-Licht | Echte Bilder aus dem vollständigen Rennen auf `30084654` zeigen dunkle Fahrbahn und Fahrer im oberen Loopabschnitt. | Gemeinsames Lichtprofil mit ausreichendem Umgebungslicht und einer nur in der Höhle wirksamen unteren Aufhellrichtung. 49 Ressourcen-/Übergangsprüfungen bestanden. Die tatsächliche Nachheransicht ist noch abzunehmen; die bestandenen Komponentenprüfungen sind keine Bildfreigabe. |
| Loopstützen | Drei reale Holzstützen schneiden das Loopdeck an Einfahrt, Rücklauf und Ausfahrt. | Drei Pfeiler um 26/12/12 m nach außen versetzt und zum ursprünglichen Rand zurück verbunden. Alle 18 Pfeiler bleiben vorhanden. Unabhängiger Vergleich der vollständigen Balkenboxen mit 409 Deckquerschnitten: vorher drei Kollisionen, nachher keine; 51 tatsächliche Balken und positive Kontrollkollision geprüft. Strecke und Fahrphysik unverändert. |
| Sprunghilfe | Die Hilfe liegt im echten Minenbild über dem Tunnelziel. | Breitenabhängige Unterbringung in der Kopfzeile, mit eigener früher Zeile auf schmalen Displays; Text und Balken behalten getrennten Platz. Ein zusätzlich gefundener Rundungsfehler bei hoher Dichte ist korrigiert. 879 reale Layout-/Projektions-/Touchgrößenprüfungen auf sechs Oberflächen bestanden, mit unveränderten Quellen vor/nach dem Lauf. Noch keine neue Bildfreigabe. |
| Loop-Bildnachweis | Ein Bild an der Loop-Einfahrt zeigt die Krone nicht. | Der bestehende Testfahrer speichert acht Ansichten während des ersten tatsächlich gefahrenen Loops, mit unveränderter Spielkamera. Das ergänzt die ganzen Zwei-Runden-Fahrten; es ersetzt sie nicht. Neue Ausführung erforderlich. |
| Bestandsstrecken | Start-/Zielbilder belegen die neuen Landschaftsorte vieler Strecken nicht. | Zwei konkrete innere Beobachtungspunkte je Bestandswelt werden während der echten ersten Vorwärtsfahrt aufgenommen. Planprüfung für alle 20 IDs und tatsächlicher Weltaufbau der 18 Bestandskurse bestanden. Die neuen Bilder stehen noch zur Prüfung aus. |
| Aquarium-Abnahme | Der abschließende Stage-2-Parser erwartet weiterhin 292/324 Gesamtteile, obwohl die Katalogergänzung 27 weitere Teile vor dem Upload hinzufügt. | Originale Aquariumteile bleiben exakt 292/324; die drei Katalogorte mit 27 Teilen werden separat geprüft. Gesamtzahlen 319/351 und Fischzahlen 12/40. Der erneute echte Headless-Test besteht, einschließlich aller bisherigen Straßen-, Wasser-, Bewegungs- und Budgetprüfungen. Der GPU-Test bleibt ein separater verpflichtender Schritt. |
| Weitere Importfristen | Drei weitere Kandidatenimporte auf `f1490901` enden an ihren bisherigen Zeitgrenzen. | Begrenzte 600 Sekunden und ein Szenen-Thread für B6, Obstruction und B4. Historische Vergleichsimporte, Fehlerfilter und fachliche Prüfungen bleiben erhalten. Neue CI-Ausführung erforderlich. |

## Lokale Modelldateien und belastbare Herkunft

Ein zusätzlicher Vergleich fand 28 ältere lokale Meshy-Fernmodelle, obwohl der
gesicherte Git-Stand bereits die vorgesehenen Dateien enthielt. Die eigene
Arbeitskopie wurde atomar aus den exakten vorhandenen Git-Objekten wiederhergestellt;
die zuvor gemeinsam verlinkten Dateien anderer Arbeitskopien wurden nicht verändert.

Danach stimmen sämtliche 3.358 im Vergleichsstand verzeichneten Assetdateien
(576.294.605 Bytes) mit dem vollständigen Git-Tree von `f1490901` überein.
Der unabhängige Binary-Verifier bestätigt 14 Originalhüllen und 28 Ableitungen
mit insgesamt 6.740.068 Bytes. Der anschließende Editorimport mit Godot 4.6.3
bestand in 4,78 Sekunden; auch danach stimmen alle 3.358 Assetdateien weiterhin
mit dem Git-Tree überein.

Frühere lokale Modell-/Bildprüfungen, die diese Fernmodellbytes nicht gebunden
haben, sind deshalb kein Nachweis für die endgültigen Fernmodelle. Die vollständig
aus Git ausgecheckten CI-Läufe bleiben davon getrennt. Künftige lokale Root-Proben
vergleichen zusätzlich sämtliche verzeichneten Assetbytes vor und nach dem Lauf.

## Quellengebundener Zwischenstand `f1490901`

Der Reference-Lauf `46304052095` hat Mechanics, Apex, Tiefenrausch und Legacy
vollständig bestanden, einschließlich gerenderter Fehlerzustände und alternativer
Fahrzeug-/Schwierigkeitskombinationen. Der Fahrer-/Karosserie-BVH-Schritt ist dort
weiterhin fehlgeschlagen. Damit liegt keine vollständige Reference-Freigabe vor.
Die tatsächlich betrachtete Rivalenaufnahme zeigt zudem zerklüftete
Karosserieflächen an mehreren nahen Gegnern. Die Testkamera wurde erst nach der normalen LOD-Auswahl versetzt und zeigte
dadurch Fernmodelle aus der Nähe. Die Reihenfolge ist auf Physik, Reviewkamera
und genau einen normalen Actor-Tick korrigiert. Neue Prüfungen binden die echte
Kameradistanz, gewählte Stufe und sichtbaren Meshes an die Aufnahme. Der neue
Quellparse besteht; zwei örtliche Laufversuche wurden vor der Weltinitialisierung
durch Signal 9 beendet. Erst der erneute tatsächliche Lauf kann die Korrektur
bestätigen. Die normale Qualität der Fernmodelle bleibt ein eigener Prüfpunkt; die
bestandene Fahrt erteilt diesen Modellen keine Bildfreigabe. Das unveränderte
Bild und seine Herkunft sind unter `docs/quality_refresh/evidence/` gesichert.

Stage-2-Lauf `46304059082` hat unmittelbar nach Import und nach den tatsächlichen
Bildaufnahmen jeweils einen leeren getrackten Git-Diff. Die frühere fehlende
Resource-UID ist damit korrekt behoben. Sein späterer Fehler ist die oben
beschriebene Zählung der Katalogteile, keine fehlgeschlagene Anatomieprüfung.

Ein lokaler Versuch, die neue Minenbeleuchtung vollständig zu rendern, wurde nach
16,97 Sekunden durch Signal 9 beendet, bevor ein Bild entstand. Keine Enginefehler
standen im Log. Er wird ausdrücklich als fehlgeschlagener Versuch geführt und
belegt weder eine Fahrt noch die neue Sichtqualität. Eine Ursache für das Signal
wird ohne Prozessnachweis nicht behauptet.

## Begrenzter Fahrerfreiraum-Kandidat R03

Der Nahkandidat Comet wird aus den tatsächlich gemessenen Fahrertransformationen
abgeleitet. Die Karosserie wird nur an den vorgesehenen Freiräumen geschnitten;
eine pauschale doppelte Außenhaut wird nicht hinzugefügt. In den tatsächlich
gerenderten Front-, Heck-, Seiten- und Cockpitansichten sind die zuvor beanstandeten
schwarzen Tür-/Lufteinlassartefakte und die zerstörte Haubenzeichnung nicht mehr
sichtbar. Der reale Generatorwrapper ist ausgeführt und gegen diesen Kandidaten
verglichen; seine Daten bleiben an den R03-Hautexport gebunden.

Der unverändert strenge BVH-Lauf der 18 Comet-Nahproben meldet keine Hautschnitte
und keine eingeschlossenen Hautpunkte. Die authored-Hülle ist geschlossen, die
Meshy-Kunstoberfläche besitzt weiterhin sieben offene Komponenten. Der Lauf bleibt
deshalb ausdrücklich FAIL. Ein unabhängiger, enger Vertrag für die vorhandene
offene Kunstoberfläche und die neuen Schnittränder ist noch in Arbeit; vollständige
Flotte und Fernstufen sind nicht abgenommen und der Kandidat ist nicht registriert.

## Noch offene Abnahme

- Neue Beleuchtung, Stützen und Sprunghilfe müssen gemeinsam in tatsächlichen
  Rendererbildern und den unveränderten vollständigen Rennen bestehen.
- Alle 18 neuen Streckeninnenansichten müssen auf die verlangten Unterschiede
  geprüft werden; vorhandene Laufzeitergebnisse allein reichen dafür nicht.
- Die neue Fahrerfreiraum-Ableitung bleibt bis zu unabhängiger Geometrieprüfung,
  unverletzten Außenflächen, konsistenten Fernmodellen und tatsächlicher Sichtprüfung
  unregistriert. Ein bestandener Comet-Nahfall ist keine vollständige Flotte.
- Finaler gemeinsamer Host-Pin, PCK/APK und echte Androidtour stehen noch aus.
  Ein physischer Fold7-Leistungs- oder subjektiver Hörnachweis wird nicht aus
  Linux-, Headless- oder Emulatorergebnissen abgeleitet.

Produktions-Main bleibt unverändert. Diese Arbeiten gehören zum ersten Durchgang
und werden nicht als die nachfolgend verlangten zusätzlichen Durchgänge gezählt.
