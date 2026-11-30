# Engere Formkorrektur und Sitzanschluss

**Status: gesicherte Analyse; kein neuer Modellkandidat und keine Produktionsaktivierung.** Der geometrisch bestandene V2-Kupferpfeil bleibt wegen der sichtbaren Verluste an Sitz und Heck abgelehnt.

## Gebundener Quellstand

Die hier ausgewerteten Quellen wurden am Integrationscommit `ca9fbef59cbb78fd245a9044cca7bc1f84954f7e` frisch über GitHub gelesen. Fahrzeugadapter, Sitzadapter, Flottengenerator und R03-Generator sind bytegleich zum untersuchten Laufzeit-Basisstand `e38f94dd00ae93eeb2323dd77e3e4c43d9d1d41e`. Die einzelnen Git-Blobs und SHA256-Werte stehen in [component-form-analysis.json](component-form-analysis.json). R03 ist ebenfalls unverändert: `1ae19d982da95a83d42580f979ef710df14e4adc2a1abb3831032cbaead56c00`.

Der vorhandene Belegstand ist [4083bb8](https://github.com/Ullmann27/lumo-godot/commit/4083bb8492bffca150d8fce1f66bbf36fdecb7b6). Er enthält alle vier 27er-Aufnahmen samt vollständigen Skin- und Fahrzeugbuffers, die roten und grünen Berichte sowie die dokumentierte Aufnahmekorrektur. Mit identischer direkter Rendervertex-Aufnahme scheitert das Original in 27/27 Posen mit 117 Befunden; V2 besteht 27/27 ohne Befund. Sämtliche 34.320 ursprünglichen Fahrerdreiecke und alle 27 Originalskin-Bytes bleiben erhalten. Diese Ergebnisse ersetzen weder Sitzauflage noch visuelle Abnahme oder die noch offene 24er-Flotte.

Die erneute Unterbrechung der Arbeitsumgebung hat keine neue Produktprüfung erzeugt. Die hier gesicherte Analyse entstand danach ausschließlich aus den erhaltenen GitHub-Quellen und bereits dokumentierten Ergebnissen. Keine neue Engine-/Blenderausführung wird behauptet.

## Warum der rohe Ausschnitt verworfen bleibt

Der CPU-Modellvergleich zeigt große polygonale Ausschnitte an Sitzpolster und hinterer Haube sowie eine ausgehöhlte beziehungsweise zerteilte Lehne. Das ist ein eigener Qualitätsfehler, auch wenn alle geometrischen Kollisionskriterien für diesen Prototyp bestehen. Die Vergleichsbilder sind Modellbeurteilung, keine Godot-Rasterabnahme. V2 darf deshalb nicht über `SHELL_DIRECTORY` oder durch Austausch einer bisherigen Produktionsdatei aktiviert werden.

Der [R03-Generator](https://github.com/Ullmann27/lumo-godot/blob/ca9fbef59cbb78fd245a9044cca7bc1f84954f7e/tools/lumo_kart_art/review/build_driver_clearance_spec_r03.py) bildet pro Plattform einen gemeinsamen Schweifkörper und vier weitere konvexe Räume aus jeweils 26 Stützebenen. Sitz-/Bedien- und Kopfraum werden vertikal geöffnet. Der obere y-Grenzwert der beiden geöffneten Comet-Räume beträgt dadurch 2,225 m. Diese konservativen Authoring-Räume erklären, warum die globale Differenz auch zusammenhängende sichtbare Bauteile stark wegschneidet. Sie sind keine semantische Sitzkonstruktion.

## Tatsächliche Quellengeometrie

Die Komponenten existieren im [Flottengenerator vor der Materialbündelung](https://github.com/Ullmann27/lumo-godot/blob/ca9fbef59cbb78fd245a9044cca7bc1f84954f7e/tools/lumo_kart_art/karts/build_fleet.py). Dadurch lässt sich eine engere Form gezielt konstruieren, ohne erst alle gleichfarbigen GLB-Flächen nachträglich gemeinsam auszuschneiden.

| Bauteil oder Raum | Gebundene Ausgangsgeometrie | Konsequenz für einen Entwurf |
| --- | --- | --- |
| Seat squab | Mittelpunkt (0; 0,27; 0,20), Radien (0,26; 0,048; 0,23) m; Oberseite y = 0,318 m | Polsterfläche und Auflage müssen zusammen neu vermessen werden. |
| Bucket back / Padded back | Originalstationen reichen von y = 0,49 bis 0,948 m; Polster übernimmt die y-Stationen | Eine kohärente niedrigere oder anders profilierte Lehne ist zu prüfen. |
| Comet Sitz-/Bedienraum | Gemessene Unterkante y = 0,3084225059 m; unveränderte Reserve 0,008 m | Die untere Stützebene liegt bei y = 0,3004225059 m. |
| Comet Kopfraum | Gemessene Unterkante y = 0,7958238677 m; unveränderte Reserve 0,025 m | Untere Stützebene y = 0,7708238677 m; die bestehende hohe Lehne liegt teilweise darüber. |
| Engine cover | Vier Profile von z = 0,51 bis 1,06 m; Höhenzentren y = 0,465 bis 0,575 m | Die Haube benötigt einen kontrollierten, gerundeten Schweifdurchlass mit erhaltenen Außenflächen. |

Die Differenz zwischen Polsteroberseite und der unteren Sitz-/Bedienebene beträgt rund 17,58 mm. Das ist eine Lagebeschreibung dieser zwei Größen, kein bewiesener Mindestumbau und keine Freigabe für ein bloß um diesen Betrag abgesenktes Polster. Beine, Schweif, andere Raumkörper, tatsächliche Dreiecke und örtliche Auflage bleiben zusätzlich zu prüfen. Ebenso ist die Kopfraum-Unterkante allein kein vollständiger Grenzwert für eine neue Lehne.

## Konkrete Anschlusslücke der Sitzauflage

Der aktuelle [Sitzadapter](https://github.com/Ullmann27/lumo-godot/blob/ca9fbef59cbb78fd245a9044cca7bc1f84954f7e/scripts/games/kart_production_lumo_seat.gd) initialisiert `seat_contact_verified` mit `false`. `bind_visual()` ruft `_fit_seat_surface()` nur auf, wenn `production_vehicle.has_method("is_r02")` und `is_r02()` wahr sind. Der aktuelle [Produktionsfahrzeugcode](https://github.com/Ullmann27/lumo-godot/blob/ca9fbef59cbb78fd245a9044cca7bc1f84954f7e/scripts/games/kart_production_vehicle.gd) deklariert diese Methode nicht. Der vorhandene aktuelle Pfad erreicht die Messung damit nicht.

Auch die bestehende Messung hat eine konkrete begrenzte Aussage: Sie wertet reale, ausreichend auf `Pelvis` gewichtete Skinvertices aus und vergleicht deren niedrigste passende Höhe mit `SeatAnchor.y + 0,008 m`. Sie liest keine tatsächlichen Sitzpolsterdreiecke. Ein richtig platzierter Marker würde deshalb auch bei einem fehlenden oder ausgeschnittenen Polster keinen verlässlichen Nachweis sichtbarer Auflage liefern.

Die Routine kann den Adapter um bis zu 0,18 m in y verschieben. Das Gate lediglich zu öffnen wäre somit eine Fahreränderung; die bisher bytegleichen Originalskins und die vorhandene 27er-Abnahme wären danach nicht mehr die geprüften Daten. Auch die tatsächliche `Pelvis`-Zuordnung des aktuellen Originalrigs ist vor einem Anschluss ausdrücklich zu prüfen. Es wird hier keine ungesicherte Aussage über das Vorhandensein oder Fehlen dieses Bones getroffen.

Der nächste Anschluss muss deshalb zunächst rein messend arbeiten: Originalfahrer und mechanische Anker unverändert lassen; die tatsächlichen sichtbaren Polsteroberflächen und die zugehörige Becken-/Oberschenkelhaut im selben gefederten Bezugsraum erfassen. Erforderlich sind örtlich vorhandene tragende Flächen, tatsächlicher Abstand und Normalenausrichtung. Ein Haubenblech oder ein weit entferntes Körperdreieck darf nicht als Sitzauflage gelten. Neue semantische Komponentenmetadaten dürfen diese zusätzliche Sitzmessung zuordnen; sie dürfen keine Fläche aus dem unveränderten vollständigen Körper-/Schweif-BVH entfernen.

Negative Prüfungen müssen mindestens ein entferntes Polster bei erhaltenem Marker, eine Öffnung unter der Auflage, eine irrtümlich gewählte Haubenfläche, eine fehlende oder veraltete LOD-Fläche, den geneigten gefederten Rahmen und ungültige Skin-/Bonezuordnungen erkennen. Die bestehenden 8-mm-Zielreserve und 12-mm-Fehlergrenze der alten Markermessung werden nicht gelockert. Welche zusätzliche flächenbezogene Kontaktbedingung den sichtbaren Sitz tatsächlich beschreibt, muss am realen Originalskin und Kandidaten belegt werden.

## Kleinster sinnvoller nächster Kandidat

Zuerst ausschließlich Kupferpfeil, mit neun unveränderten Posen und allen drei LODs. Vor der Materialbündelung `Seat squab`, `Bucket back`, `Padded back`, angrenzende Gurte, Haubenprofil und zugehörige Ziernähte gezielt bearbeiten. Das Ziel ist eine zusammenhängende, glatte Polster- und Lehnenform mit realem gerundetem Schweifdurchlass, erhaltenen Außenflächen und erkennbarer bisheriger Materialgestaltung.

Die nötige Öffnung sollte aus tatsächlichen Querschnitten der vollständigen bewegten Schweifoberfläche abgeleitet werden. Globale Knochen-AABBs oder ein einzelner Gesamtpose-Hüllkörper reichen als endgültiges Öffnungsprofil nicht. Unveränderte Reserven bleiben bestehen; alle ursprünglichen Skin- und Karosseriedreiecke bleiben im anschließenden strengen Nachweis. Auch ein engerer Schneidkörper ist nur ein Authoringmittel und kein Ersatz für den vollständigen Prüfer.

Die neue Form muss als zusammengehöriges Komponentenmodell mit nachvollziehbaren LOD-Ableitungen entstehen. Nicht betroffene Komponenten behalten Positionen, Attribute, Materialien und UVs. Originaldateien bleiben als Ausgangsbeleg erhalten. Vor einer Übernahme sind je Bauteil Volumen-/Flächenänderungen, entfernte Details, Sitzauflage und die vollständige sichtbare Silhouette zu beurteilen. Ein notwendiger separater Fahrer-/Schweifpose-Umbau wäre ein neuer, ausdrücklich gekennzeichneter Reparaturansatz mit frischen Originalskin-, Kontakt- und Vollmatrixbelegen; er darf nicht still unter den vorhandenen Pins laufen.

## Verbindliche nächste Nachweise

Ein nächster Kandidat braucht zunächst einen frischen Import in exakt Godot 4.6.3 über denselben tatsächlichen ResourceLoader-Pfad mit gebundener Importkonfiguration. Der kanonische Prüfer bleibt SHA256 `2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c`. Original und Kandidat werden mit derselben bestätigten positionsgetreuen Aufnahme geprüft. Danach müssen vollständige 27er-Geometrie, echte Sitzauflage, bestehende Hand-/Fuß-/Sohlenkontakte, Materialien und LODs sowie der saubere Original/Kandidat-Modellvergleich gemeinsam bestehen.

Erst anschließend darf das Prinzip auf weitere Designs übertragen werden. Die Freigabe benötigt weiterhin alle 24 × 3 × 9 Fälle und den gesamten übrigen nativen Pflichtumfang, zuerst auf GitHub und danach mit exakt demselben Quellstand frisch auf GitLab. V2, diese Analyse und ein währenddessen separat gebauter Test-PCK ergeben keine Gesamtfreigabe.
