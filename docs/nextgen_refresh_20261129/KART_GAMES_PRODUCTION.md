# LUMO Kart und Spielwelten – Bestandsaudit und Produktionsauftrag

**Stand:** 29. November 2026. **Verbindliche Quellbasis:** `76e9da9c572ddfdb050a7e5f7da3479cf8086515` in `Ullmann27/lumo-godot`. **Arbeitszweig:** `refresh/lumo-nextgen-20261129`. Referenzintegration der App: Flutter `15dd5623ff1ed1152a87f2575af5b612df6fe53f`, Version `0.15.18+2101`. Dieses Dokument betrifft Godot, Kart und die weiteren Spiele; Lernarchitektur und Baby Lumo werden im übergreifenden Refresh gesondert behandelt.

## 1. Entscheidung und Prüfgrenze

LUMO besitzt bereits eine beträchtliche Spieleproduktion: eine tatsächlich aufgerufene räumliche Kart-Garage, eine Flotte mit 24 Designs, Fahrer mit Animationen und LODs, sechs Kart-Modi, mehrere Welten sowie eigenständige Karten-, Brett- und Geschicklichkeitsspiele. Der Refresh soll diese Arbeit konsolidieren und sichtbar veredeln. Ein Neustart des gesamten Spielsystems würde erprobte Mechanik, Speicherstände und Host-Verträge unnötig gefährden.

Der wichtigste nachgewiesene Kart-Befund ist eine **uneinheitliche Materialpipeline**: Der vorhandene Aurora-Lack besitzt bereits differenzierte Oberflächen und Normaldetails. Die drei tatsächlich binär untersuchten Meshy-Nahhüllen Comet, Glider und Phantom besitzen dagegen jeweils nur eine 2048 × 2048 große Farbtextur, einen Materialslot, Roughness 1 und Metallic 0. Normal-, AO- und Metallic/Roughness-Texturen fehlen in genau diesen drei GLBs. Höhere Texturauflösung allein löst diese Lücke nicht.

Ein begrenzter Materialadapter und eine konservative Serienlack-Verfeinerung wurden implementiert. **90 Prüfungen unter Godot 4.6.3, neun echte Material-Rendererbilder und zwölf vollständige Garagen-/Werkstattbilder sind inzwischen belegt.** Der anfängliche lokale Socket-Blocker wurde nicht umgangen; die Grafikprüfung fand in eigenständigen autorisierten Repository-Workflows statt. Einzelne originale Assets sind im Bildvergleich plastischer, die Farbauswahl ersetzt weiterhin keine semantischen Materialmasken. Ein zusätzlicher Sternenretter-Pilot besitzt drei produzierte LODs und eine eigene Studioszene. Der aktuelle Rendererbericht `evidence/renderer-status.md`, `STERNENRETTER_PILOT.md` und der gemeinsame Prüfbericht präzisieren Quellstände, Ergebnisse und Grenzen. Eine physische Android-/Fold7-Freigabe wird daraus nicht abgeleitet.

### Evidenzstufen

| Kennzeichen | Bedeutung in diesem Dokument |
|---|---|
| Quelle geprüft | Aufruf, Datenstruktur oder Assetpfad im exakten Commit gelesen; keine Aussage über eine neue vollständige Spielsitzung. |
| Asset geprüft | GLB-Binärdatei, Material-/Texturmetadaten und Hash tatsächlich ausgewertet. |
| Ausgeführt | Genau benannte lokale Prüfung ist gelaufen; deren Umfang steht daneben. |
| Risiko / offen | Plausible Folge der Architektur oder Nutzerbefund; noch kein in dieser Sitzung reproduzierter Fehler. |
| Produktionsauftrag | Konkrete neue Zielvorgabe; kein bereits vorhandenes Feature. |

Die große Assetmenge wurde nicht vollständig heruntergeladen oder neu importiert. Der Quellbaum wurde vollständig nach relevanten Pfaden durchsucht, drei Nahhüllen wurden gezielt geladen. Ältere Evidenzdateien und Testnamen werden nicht als neue Testergebnisse ausgegeben.

## 2. Aktiver Kart-Pfad und bewahrenswerte Arbeit

### 2.1 Die Garage ist bereits dreidimensional

Der aktive Aufruf ist eindeutig: `scripts/games/kart_island.gd` lädt `kart_spatial_menu.gd` als `GARAGE`; `_show_garage()` erzeugt diesen Menütyp, übergibt Workshop, gespeichertes Rennen, Grafikprofil und reduzierte Animationen und verbindet Start, Fortsetzen, Hauptmenü und Rückkehr. `kart_spatial_menu.gd` erweitert das bestehende `kart_garage_menu.gd`.

Die räumliche Menüimplementierung nutzt die vorhandene Vorschau mit `SubViewport`, Kamera, Produktionskart und Fahrer. Sie bindet `kart_garage_showroom.gd`, `kart_garage_service_station.gd`, `kart_neon_arena.gd`, `kart_track_stage.gd` und `kart_parts_bay.gd` ein. Drehen, Pinch-Zoom, unterschiedliche Ansichten, Kameraführung, Werkstattübergänge und ein Wächter für die Vorschau sind im Code vorhanden. `kart_garage_showroom.gd` erzeugt Präsentationsfläche, Studiolicht, Reflexionspanorama und je nach Profil weitere Garagenelemente. Materialgleiche statische Teile werden zusammengeführt; wiederholte Elemente nutzen Batching. Die Studio-Sky wird zwischengespeichert.

**Folgerung:** Der Nutzerbefund „wirkt flach“ wird als Qualitätsziel ernst genommen. Er beweist keine fehlende 3D-Implementierung. Zuerst sind Blickführung, sichtbare Fahrzeuggröße, Materialantwort, Beleuchtung und Überdeckung durch Panels am laufenden Produkt zu beurteilen. Ein zweites paralleles Garagensystem ist nicht vorgesehen.

### 2.2 Flotte und Mechanik

`scripts/games/kart_fleet.gd` definiert 24 auswählbare Designs mit fünf Fahrzeugwerten, individuellen Eigenschaften und Freischaltungen: Comet, Gecko Velo, Boru Rally, Glider, Nala Comet, Noa Tide, Iva Aurora, Aurora GT (`turbo`), Zuri Volt, Blitz, Terra, Koloss, Phantom, Stella, Kupferpfeil, Dünenspur, Schneewacht, Kristallfalter, Hafenflitzer, Glutstrom, Wolkenkurier, Moosläufer, Mondsprint und Werkmeister. Dies ist ein Quelleninventar, keine Behauptung, alle 24 Fahrzeuge in dieser Sitzung gefahren zu haben.

| Baustein | Nachgewiesener Bestand | Konsequenz für den Refresh |
|---|---|---|
| Mechanische Plattformen | `kart_production_vehicle.gd::BODY_OF` ordnet die Designs Comet, Glider oder Turbo zu. `assets/kart/production/karts/` enthält je Plattform LOD0, LOD1, LOD2 und Showcase. | Mechanik, Lenkrad, Radpunkte, Fahreranker und Kollision bewahren. Außenhülle gezielt erneuern. |
| Flottenhüllen | 24 GLBs unter `assets/kart/production/fleet/`; Loader erwartet `LOD0`, `LOD1`, `LOD2` und optional `ShowroomDetail`. | Jede neue Hülle muss denselben Vertrag erfüllen; keine nur in der Garage funktionierenden Einzelmodelle. |
| Meshy-Nahhüllen | 14 GLBs unter `assets/kart/production/meshy/`. Loader ersetzt nur die nahe Außenansicht; ältere Hüllen bleiben für entfernte LODs erhalten. | LOD-Übergang derselben Silhouette und Materialien prüfen. Nicht behaupten, es gebe überhaupt keine LODs. |
| LOD-Umschaltung | `update_distance()` mit 2 m Hysterese; Profilgrenzen low 7/18 m, medium 11/27 m, high 16/36 m; Detailvorschau hält LOD0. | Bestehende Skalierung erhalten. Neu erzeugte LODs müssen an diesen Grenzen visuell zusammenpassen. |
| Lack / Details | `kart_vehicle_finish.gd::apply_paint()` besitzt Matt, Metallic und Perlmutt; Klarlack, profilabhängige Flake-Normalmap, Startnummern, Fantasieaufkleber und Unterbodenlicht. | Gute bestehende Oberflächen auf kompatiblen Aurora-Materialien nicht durch einen generischen Shader verdrängen. |
| Fahrer | `kart_catalog.gd::DRIVERS` enthält zehn Optionen. Neun Nicht-Lumo-Fahrer haben je drei GLBs unter `assets/kart/production/drivers/`. | Bestehende Identität und Sitzanimationen ausbauen; keine pauschale Neumodellierung der gesamten Besetzung. |
| Fahrer-Laufzeit | `kart_production_driver.gd`: Rigvalidierung, Animationen, Arm-/Lenkbezug, Profil-LOD und begrenzte Animationsfrequenz. | Hände, Blick und Reaktionen am endgültigen Fahrzeug prüfen; Rig nicht nur nach Dateinamen als korrekt erklären. |

`_install_meshy_close_shell()` in `kart_production_vehicle.gd` kopiert nur das importierte Rendermesh und passt es an die vorhandene Außenhülle an. Der Code berücksichtigt lokale Achsen, -90° Drehung, Objektpivot und nicht gleichmäßige Skalierung. Kommentare dokumentieren bereits korrigierte Längen-/Pivotprobleme. Diese Korrekturen bleiben erhalten. Die mögliche Formverzerrung durch nicht gleichmäßige Skalierung ist ein **Prüfrisiko**, kein neu nachgewiesener Geometriefehler.

### 2.3 Rennumfang

`kart_catalog.gd::MODES` enthält Einzelrennen, Sternen-Cup, Zeitfahren, freies Training, Kristall-Arena und Abenteuer-Parcours. Der Streckenkatalog wird aus vier Basiseinträgen, acht Erweiterungen, drei gesonderten Strecken und drei Signature-Einträgen zusammengesetzt. Das ergibt 18 Katalogeinträge; ihre vollständige Fahrbarkeit wurde hier nicht erneut geprüft. Die drei Schwierigkeitsstufen behalten im Quelltext dieselbe Spielergeschwindigkeit und variieren Rivalen sowie Lenkhilfe. Diese hilfreiche Trennung sollte bei einem Menürefresh nicht unbemerkt verändert werden.

## 3. Konkreter Fahrzeug- und Materialbefund

### 3.1 Tatsächlich untersuchte GLBs

Die Hashes und vollständigen Materialfelder stehen in `evidence/meshy-source-audit.json`.

| Nahhülle | Dateigröße | Dreiecke | Textur | Tatsächlich vorhandene Materialdaten |
|---|---:|---:|---|---|
| Comet | 4.038.768 Byte | 19.053 | 1 × PNG, 2048 × 2048 | Ein doppelseitiges Material, Base Color, Roughness 1, Metallic 0 |
| Glider | 3.220.640 Byte | 18.624 | 1 × PNG, 2048 × 2048 | Gleicher Materialumfang |
| Phantom | 4.623.304 Byte | 19.123 | 1 × PNG, 2048 × 2048 | Gleicher Materialumfang |

Für diese drei Assets fehlen explizite Normal-, AO-, Roughness-/Metallic- und Emissionstexturen. Diese Aussage darf nicht auf alle Fahrzeugteile oder alle 24 Designs übertragen werden. Die Räder, Mechanik und Aurora-Lackmaterialien gehören zu anderen Assets.

Die ergänzende Datei `evidence/comet-original-blender-cpu.png` zeigt die **unveränderte Comet-Außenhülle**, in Blender 4.3.2 mit CPU gerendert. Erkennbar sind eine eigenständige Sportsilhouette, blau-weiße Streifen, orange Akzente, seitliche Öffnungen und ein Heckflügel. Das ist eine brauchbare Artbasis. Die offenen Rad- und Sitzbereiche sind erwartbare Aussparungen einer Außenhülle, kein Nachweis fehlender Räder im Spiel. Das Bild ist weder ein Godot-Screenshot noch ein Bild des neuen Materialkandidaten. Seine Beleuchtung und Farbausgabe dienen ausschließlich der Assetinspektion.

### 3.2 Bauteilweise Bewertung statt pauschalem Fahrzeugurteil

| Prüfbereich | Hier tatsächlich beurteilt | Noch erforderlicher Produktionsnachweis |
|---|---|---|
| Silhouette und Themenidentität | Original-Comet im neutralen CPU-Render angesehen; Flottennamen und Farbprofile im Code geprüft. | Alle 24 Fahrzeuge aus derselben Rennkamera, als Silhouette und mit Fahrer vergleichen. |
| Proportionen / Passform | Transformations- und Fitcode einschließlich lokaler Achsen/Pivots gelesen. | AABB-/Freiraumbericht am vollständigen Fahrzeug, kein unkontrolliertes Strecken einer neuen Hülle. |
| Material / Texturschärfe | Drei reale 2K-Albedo-Assets mit einheitlicher Roughness und ohne die genannten PBR-Maps. | UV-Texeldichte, Nahtstellen, tatsächliche Mip-/Kompressionsstufe und Sichtbarkeit auf dem Gerät. |
| Detaillierungsgrad | Drei Nahhüllen mit etwa 19k Dreiecken; Showcase-/LOD-Pfade vorhanden. | Dreiecksverteilung, Shading und Silhouettenkosten an einzelnen Details statt nur Gesamtzahl bewerten. |
| Räder / Achsen | Vorhandene Steer-/Rotorpunkte und mechanische Hierarchie im Loader. | Volle Lenkung, Federweg und alle Reifengrößen gegen Radhausaussparungen aufnehmen. |
| Fahrwerk | Außenhülle bleibt an vorhandener Feder-/Mechanikstruktur; Patch ändert diesen Pfad nicht. | Bodenkontakt, Sprunglandung und Maximalneigung in tatsächlicher Rennszene. |
| Cockpit / Sitz / Lenkrad | Sitzraum der Rohhülle sichtbar; Originalmechanik und Fahreranker separat erhalten. | Alle Fahrergrößen, Hände am Lenkrad, Arme/Ohren/Schwänze und Tuningteile ohne Durchdringung. |
| Stoßfänger / Spezialteile | Comet-Nase, Seitenöffnungen und Flügel im Rohbild; Parts-Mounts im Code. | Anbauteile bei LOD, Eigenfarbe und Bewegung sichtbar korrekt, Kollision unabhängig vom Schmuckdetail. |
| Lichtmodule | Lichtähnliche Flächen in der Farbtextur, aber keine Emissionsmap in den drei GLBs. | Tags-/Nachtlesbarkeit, eigene Emissions-ID, kein pauschales Aufhellen der ganzen Hülle. |
| Konsistenz der Flotte | 24 Hüllenpfade, 14 zusätzliche Nahhüllen und drei mechanische Familien nachgewiesen. | Einheitliche Mess-/Bildtafel; Rangfolge der tatsächlich schwächsten Fahrzeuge daraus ableiten. |

### 3.3 Priorisierte Schwächen und offene Prüfungen

| Priorität | Befund | Status | Arbeitsfolge |
|---|---|---|---|
| Kritisch | Freigabe neuer Grafik ohne vollständigen Renderer-/Android-Nachweis wäre unbelegt. | Software-Rendererprüfung bestanden; physische Geräteabnahme offen. | Kandidat isoliert lassen; Godot-Pin der gemeinsamen App erst nach den Gates ändern. |
| Hoch | Meshy-Nahhüllen der Stichprobe besitzen eine reine Farbtextur und ein einheitliches Material. | Binär nachgewiesen. | Echte Materialmasken und PBR-Maps für drei Pilotfahrzeuge produzieren. |
| Hoch | Serienfarbe übersprang bisher `_apply_meshy_paint()`; nur eine geänderte Farbe bekam das vereinfachte Lackfinish. | Im Basiscodediff nachgewiesen. | Kleiner konsistenter Materialadapter; sichtbaren Nutzen vor Aktivierung vergleichen. |
| Hoch | Meshy-Nahhülle und entfernte ältere Außenhülle können sich in Form und Lichtantwort unterscheiden. | Architektur nachgewiesen, sichtbares Springen offen. | Kamerafahrt über beide Grenzen bei allen Profilen, danach zusammengehörige LODs erzeugen. |
| Hoch | Die Artqualität einer 2K-Farbtextur hängt von UV-Nutzung, Kanten, Materialtrennung und gebackenem Licht ab. | Methodischer Produktionsbefund; Gesamtflotte noch nicht bewertet. | UV-/Normal-/Materialaudit vor höherer Auflösung. |
| Hoch | Nutzer empfindet Garage und Menüs als zu flach. | Nutzerbefund plus aktuelle vollständige Garagen-/Werkstattbilder. | Aktive 3D-Bühne mit klarer Bildhierarchie überarbeiten; vorhandene Bühne erhalten. |
| Mittel | Uneinheitliche Qualitätsstufen zwischen 14 Nahhüllen und den übrigen Flottendesigns. | Unterschiedliche Assetpfade belegt; Qualitätsrangfolge offen. | Einheitliche Vergleichstafel mit identischer Kamera und gleichem Licht. |
| Mittel | Große zentrale Kart-Skripte koppeln Rennablauf, Präsentation und Menü. | Quellstruktur belegt. | Kleine Extraktionen nach Verhalten, keine großflächige Neuschreibung parallel zu Artänderungen. |
| Mittel | Offene Welt enthält ausdrücklich als `prototype` markierte Geometrie. | JSON-Schema und Builder belegt. | Sichtbare Hauptorte nach Priorität mit konsistenten finalen Kits ersetzen. |
| Später | Viele zusätzliche Wunschthemen. | Neue Produktentscheidung. | Erst Qualitätsmaßstab an drei bestehenden Fahrzeugen bestätigen, dann kleine geprüfte Wellen. |

## 4. Bereits ausgearbeiteter Materialkandidat

### 4.1 Änderung und Rückfallverhalten

`scripts/games/kart_meshy_material.gd` ist ein eigenständiger Adapter. Er erzeugt nur für die unterstützten undurchsichtigen, doppelseitigen, texturierten Standardmaterialien einen neuen Shader. Das importierte gemeinsame Material bleibt unangetastet. Er übergibt Original-Albedo samt Faktor, UV-Skalierung und Offset sowie ursprüngliche Roughness-, Metallic- und Specular-Werte. Die Serienfarbe wird nicht neu eingefärbt. Eigene Lackfarben behalten den bestehenden Farbwechselpfad.

Der Shader `assets/shaders/kart_meshy_paint.gdshader` verfeinert die vorhandene farbbasierte Lackauswahl konservativ: dunkle, neutrale und sehr helle Pixel werden zusätzlich aus dem Finish ausgeschlossen. Außerhalb dieser Auswahl bleiben die Ausgangswerte erhalten. Dies ist **keine semantische Material-ID-Maske**. Farbige Scheinwerfer, Kunststoffteile oder bereits gebackene Reflexe können durch eine Farbheuristik nicht verlässlich erkannt werden. Ein weißer Lack bekommt bewusst keine pauschale Metallisierung. Genau deshalb ist die vollständige PBR-Produktion weiterhin erforderlich.

Materialien mit Normal-, AO-, Emissions-, Detail-, Klarlack-, Höhen-, Rim-, Refraction-, Subsurface- oder Anisotropie-Funktionen, mit Roughness-/Metallic-Texturen, Transparenz, abweichendem Culling oder ungeeigneten UV-/Vertex-Color-Eigenschaften werden unverändert zurückgegeben. Der Adapter behauptet keine vollständige Überführung aller `StandardMaterial3D`-Funktionen in den Shader. Bei solchen reicheren Materialien bleibt bis zur echten Maskenpipeline auch ein neuer Farbwunsch ohne diesen Shader. Dies ist ein absichtlich konservativer Rückfall.

Mechanik, Radpositionen, Lenkrad, Fahreranker, Kollisionen und LOD-Auswahl wurden nicht geändert. Die Änderung ist auf drei Produktionsdateien begrenzt und durch Rücknahme des Materialadapters und des zugehörigen Aufrufs reversibel.

### 4.2 Was ausgeführt wurde

| Prüfung | Ergebnis / Aussagegrenze |
|---|---|
| `kart_meshy_material_regression.gd`, Godot 4.6.3 | **90 Prüfungen bestanden, 0 Fehler, drei tatsächliche GLBs.** Enthält Originalfaktor, UVs, PBR-Grundwerte, unabhängige Instanzen, Serienfarben Comet/Glider/Phantom/Iva-Aurora-Palette, eigene rote Farbe und konservative Rückfälle. Iva wurde über seine echten Palettenwerte synthetisch geprüft; sein GLB wurde nicht geladen. |
| Tatsächlicher GLB-Import | Comet, Glider und Phantom per `GLTFDocument` decodiert und instanziiert; Materialadapter nimmt deren importierte Materialien an; Quellen unverändert. |
| `kart_meshy_material_capture.gd` im Headlessmodus | Erwartungsgemäß Exit 2: Das Werkzeug verweigert Scheinbilder ohne echten Renderer. Kein Render-PASS. |
| Isolierter Godot-X11-Lauf | Blockiert: lokale Unix-Sockets verweigert. Ein einmaliger automatischer Eskalationsantrag wurde abgewiesen, da Sandbox-Eskalation hier nicht zugelassen ist. Kein Umgehen dieser Grenze. |
| Blender-Originalansicht | CPU-Render eines unveränderten Quellassets erfolgreich; keine Aussage über Godot-Shader oder Android. |
| Vollständige Garage und Werkstatt | Zwölf echte Vorher-/Nachher-Ansichten erfolgreich aufgenommen; ausgewählte Bilder geöffnet. Exakte Quell-/Laufangaben im Rendererbericht. |
| Flottenintegration | Vorhandene Meshy-Fit-/LOD- und Fahrerregressionen im Repository-Workflow ausgeführt; keine pauschale visuelle Serienabnahme. |
| Alle Rennen, APK/Fold7 | APK-Gates stehen im gemeinsamen Prüfbericht. Physische Geräteperformance bleibt offen. |

Die installierte Godot-Version 4.7.2 war anfangs nur Diagnoseumgebung. Der entscheidende Lauf wurde anschließend mit der von root separat beschafften und geprüften Version **4.6.3.stable.official.7d41c59c4** wiederholt. Produktive Assets wurden nicht mit 4.7 neu importiert.

### 4.3 Reproduzierbares visuelles Gate

`scripts/tests/kart_meshy_material_capture.gd` erzeugt bei vorhandenem Renderer für Comet, Glider und Phantom je Original, Serienfinish und roten Lack. Pro Fahrzeug bleiben Licht, Kamera und Auflösung identisch. Das Werkzeug schreibt Quellen-, Shader- und Bildhashes sowie Engine-/Rendererangaben in einen Bericht. Es verwendet den tatsächlichen Produktionsadapter und zeigt ausdrücklich eine isolierte Materialdiagnose.

Für die erste Abnahme muss ein autorisierter Grafikrechner den vollständigen Commit mit Godot 4.6.3 laden. Aufruf aus dem Projekt, mit tatsächlich vorhandenem Grafikdisplay:

```sh
godot --path . --rendering-method gl_compatibility --script scripts/tests/kart_meshy_material_capture.gd -- --asset-dir="${PWD}/assets/kart/production/meshy" --output-dir=/tmp/lumo-material-review
```

Dieser Aufruf setzt einen vollständigen Checkout mit den drei GLBs und `godot` in der verifizierten Version 4.6.3 voraus. Der Ausgabeordner wird vom Werkzeug angelegt. Danach muss derselbe Kandidat mit dem für Android vorgesehenen Mobile-Renderer und in der tatsächlichen Garage geprüft werden. Vergleichsfragen: Bleibt der Reifen matt? Bleiben helle Karosserie, Kunststoff und Leuchtbereiche plausibel? Bleiben Serienfarbe, Decals und Eigenlack lesbar? Entsteht bei Phantom kein schwarzer Spiegelkörper? Sind LOD-Wechsel, Parts-Bay, Fahrerhände und Startnummern unverändert? Ohne diese Antworten bleibt der Kandidat ein Draft.

## 5. Fahrzeugproduktion: verbindliches Qualitätsziel

### 5.1 Gemeinsame Gestaltung

Alle Fahrzeuge sollen aus der Rennkamera in einer Sekunde erkennbar sein: eine primäre Form, ein klares Themenmotiv, eine gut lesbare Rad-/Karosseriebeziehung, ein sichtbares Cockpit und höchstens zwei dominierende Akzentfarben. Details werden gestaffelt: Silhouette für das Rennen, sauber modellierte Funktionsteile für die Garage, feine Oberflächen für Nahansichten. Die Karosserie darf kindlich überzeichnet sein; Räder, Lenkrad, Sitz und Aufhängung müssen räumlich glaubwürdig zusammenpassen.

Bestehende Namen, Freischaltungen und gespeicherte Design-IDs bleiben stabil. Ein verbessertes Comet bleibt `comet`; ein besseres Werkmeister bleibt `werkmeister`. Neue Namen und IDs kommen erst nach eigener Art- und Gameplay-Abnahme hinzu. Mehr Fahrzeuge ersetzen keine konsistente Qualität.

### 5.2 Materialauftrag

| Oberfläche | Modell-/Texturauftrag | Abnahme |
|---|---|---|
| Lack | Explizite Lackmaske; saubere farbneutrale Base Color; Roughness-Verlauf; optional klar begrenzter Klarlack. Metallische Flakes nur als feiner, profilabhängiger Effekt. | Drei Farbvarianten inkl. sehr hell und sehr dunkel unter identischem Licht; keine Flecken in Decals oder Anbauteilen. |
| Kunststoff | Eigenständige ID, breitere Lichtantwort, leichte Oberflächenstruktur. | Erkennbar vom Lack getrennt, kein pauschales Metallic. |
| Gummi | Dunkler, nicht rein schwarzer Grundwert; modellierte Reifenform, gebackenes Profil in entfernten LODs; Metallwert 0. | Bei Bewegung lesbar, keine flimmernden Mikrodetails. |
| Metall | Felgen/Schrauben/Achsen klar als Metall maskieren; Roughness nach Funktion. | Keine graue Lackfläche als Ersatz für Metall, plausible Reflexe ohne Überbelichtung. |
| Glas | Wo möglich robuste vereinfachte Materialdarstellung; echte Transparenz nur bei sichtbarem Nutzen und geprüfter Sortierung. | Fahrer und Cockpit bleiben gut erkennbar; keine mehrfachen teuren transparenten Schichten. |
| Lampen | Emissionsmaske und farbliche Trennung; Leuchtgeometrie sparsam. | Tagsüber sichtbar, nachts begrenzt; Bloom keine Voraussetzung für die Lesbarkeit. |
| AO / Normal | Aus passendem High-Poly backen, Tangenten/UV-Nähte prüfen; keine Schatten zweimal in Farbe und AO festbacken. | Streiflichtprüfung, spiegelnde Problemstellen und UV-Seams ohne sichtbaren Bruch. |

Die Maps werden im Produktionsmanifest mit Farbraum und Kanalbelegung ausgewiesen: Base Color/Emission als Farbe, Normal und Masken als Daten. Ein gepacktes ORM-Asset darf erst als integriert gelten, wenn AO-, Roughness- und Metallic-Kanäle im konkreten Godot-Material nachweislich richtig zugewiesen sind. Für zukünftige Farbwechsel soll die explizite Lackmaske die derzeitige Farbheuristik ersetzen.

### 5.3 Zwölf verbindliche Produktionsschritte

1. **Konzept:** Vorder-/Seiten-/Dreiviertelansicht, kindgerechtes Motiv, Farbe, Maße, Bezug zum vorhandenen Plattformtyp. Das Artboard enthält eine Silhouette in tatsächlicher Rennbildgröße.
2. **Blockout:** Außenhülle um das importierte mechanische Referenzmodell bauen. Sitz, Lenkrad, Reifenbewegung, Fahrerblick und Tuningpunkte bleiben frei. Maßbericht vor Detailarbeit abnehmen.
3. **High-Poly:** Kontrollierte Rundungen, Fasen, Fugen, Leuchtmodule, Cockpitkante und Themenbauteile. Produktionsquelle außerhalb des Laufzeitexports verwalten.
4. **Game-Ready-Low-Poly:** Saubere Normalen, keine losen Innenflächen, unnötigen verdeckten Teile oder zufälligen Dreieckscluster. Funktionsteile und Silhouetten bevorzugen.
5. **UVs:** Konsistente Texeldichte; transparente Teile getrennt; ausreichend Inselabstand für Mipmaps. Decals und Lackmaske müssen zur finalen Geometrie passen.
6. **PBR-Texturen:** Base Color, Normal, AO/Roughness/Metallic, Lack-ID und gegebenenfalls Emission. Bake-Bericht samt Quelle und Mapauflösung liefern.
7. **LOD0 / LOD1 / LOD2:** Aus derselben endgültigen Form ableiten. Wing, Nase, Dach-/Themenmotiv und Radhaus bleiben bei Entfernung erkennbar. Materialeinsparung dokumentieren.
8. **Godot-Materialsetup:** 4.6.3 importieren; Profile, Farbräume, Texture-Fallbacks und Maskenbelegung überprüfen. Kein automatisches Übermalen von Reifen oder Leuchtbereichen.
9. **Fahreranker / Kollision:** Bestehende Marker- und Hierarchieverträge übernehmen. Lenk- und Federweg, Fahrergrößen und Anbauteile im maximalen Ausschlag prüfen. Renderdetail wird kein komplexer Kollisionskörper.
10. **Vorschau-Render:** Neutraler Studiolook, konstante Kamera, Vorder-/Rück-/Seiten-/Dreiviertelansicht, Wireframe, Normaldiagnose und LOD-Vergleich. Renderquelle und Assethash beilegen.
11. **Garage-Render:** Das tatsächlich auswählbare Modell mit Fahrer, Tuning, Serien- und Eigenfarbe zeigen. Fold- und Tablet-Layouts prüfen, Helligkeit und Panelüberdeckung dokumentieren.
12. **Ingame-Validierung:** Start, Drift, Boost, Kollision, Sprung, LOD-Grenzen, Wiederaufnahme, Ziel und Ergebnis. P95-Framezeit, Speicher und Bildvergleich pro Profil erfassen; erst dann ersetzen.

### 5.4 Ausgangsbudgets für den Pilot – Zielwerte, keine Messwerte

Für die **Außenhülle allein** gelten als Startvorgabe LOD0 etwa 20–30k Dreiecke, LOD1 etwa 8–12k, LOD2 etwa 2–4k; feinere Grenzwerte werden nach dem Gesamtfahrzeug mit Fahrer, Rädern und mehreren Rivalen festgelegt. Die untersuchten Nahhüllen liegen bereits ungefähr bei 19k Dreiecken. Die Aufgabe ist bessere Verteilung und Materialqualität, nicht ein blindes Erhöhen der Polygonzahl.

Ziel sind ein gemeinsamer Karosserieatlas und möglichst wenige Materialslots; zusätzliche Glas-/Emissionsflächen nur mit begründetem Nutzen. 2K für Hero-/Garagenansichten und ein geeigneter 1K-Pfad für schwächere Geräte sind zunächst Produktionsvorgaben. Die tatsächlich importierte GPU-Texturgröße, Kompression und Mipmaps entscheiden über Speicher, nicht nur die GLB-Dateigröße. Ein Showcase-Modell darf mehr Detail besitzen, wird aber nicht unbemerkt für alle Gegner im Rennen geladen.

Das Messwerkzeug muss pro Export liefern: Dreiecke/Vertices je LOD, Material- und Surfacezahl, Texturabmessungen und Kanalbelegung, AABB in lokalen und Chassiskoordinaten, Pivot, Scale/Rotation, Morphs/Skins/Animationen, Namen der Marker, belegte Dateien und SHA-256. Die bestehenden Werkzeuge unter `tools/lumo_kart_art/` werden erweitert, nicht durch eine zweite unverbundene Assetpipeline ersetzt.

## 6. Die 19 Wunschfahrzeuge – priorisierter Konzeptkatalog

Die Namen unten sind **Produktionsideen**, keine neu integrierten Fahrzeuge. Vorhandene thematische Designs werden bevorzugt weiterentwickelt. „Kindermagnet“ ist eine Designhypothese, die mit Auswahltests und tatsächlicher Nutzung geprüft werden muss; sie wird nicht als erhobene Kinderpräferenz ausgegeben.

| Nr. | Thema / Arbeitsname | Form und besondere Details | Bestehender Bezug / Entscheidung | Priorität |
|---:|---|---|---|---|
| 1 | Super-Sport – Comet S | Tiefe Nase, klarer Heckflügel, sauber gefasste Lichter, gut sichtbares Cockpit. | Comet zuerst verbessern; Identität und ID erhalten. Qualitätsreferenz für alle folgenden Karts. | Hoch, Pilot |
| 2 | Monster – Koloss XL | Breite Schultern, große sichtbare Reifen, Federung und stabile Stoßfänger. | Koloss weiterentwickeln; Reifenradius und Kollisionsmaß gesondert prüfen. | Hoch, Welle 1 |
| 3 | Rakete – Sternenstart | Zwei kompakte Düsen, Hitzeschild, kleine Finnen; Boost bleibt gut lesbar. | Neue Hülle auf Turbo-Plattform; keine echten Waffen. | Hoch, Welle 1 |
| 4 | Feuerwehr – Flammenhelfer | Rote Kabinenanmutung, Schlauchrolle, kleine Leiter, warmes Signallicht. | Neues eigenständiges Thema; Fahrer und Heckkamera nicht verdecken. | Hoch, Welle 1 |
| 5 | Polizei – Sternenwache | Freundliche Ordnungshüterform, blau-weiße Flächen, kurze Lichtleiste. | Neues Thema mit eigener Fantasiemarke; ruhige Lichtsignale. | Mittel, Welle 2 |
| 6 | Baustelle / Bagger – Werkmeister | Kleine klappbare Schaufel, robuste Radkästen, gelbe Lackflächen, Hydraulikdetails. | Vorhandenen Werkmeister schärfen; Schaufel im Rennen sicher fixieren. | Hoch, Welle 1 |
| 7 | Dino – Dino Sprint | Schnauzenform, weiche Rückenzacken, kurze Schwanzflosse. | Neue Außenhülle; Motiv als Form statt nur Aufkleber. | Hoch, Welle 1 |
| 8 | Einhorn / Magie – Sternenmagie | Kurzes Horn, geschwungene Seitenflossen, Perlmutt und klar begrenzte Sternakzente. | Mit Kristallfalter/Stella abgleichen; erst abgrenzen, dann neue ID. | Hoch, Welle 1 |
| 9 | Weltraum – Mondsprint | Rover-/Raumkapselmotiv, Solarpaneel-Akzent, runde Scharniere. | Mondsprint weiterentwickeln; deutlich von Raketenfahrzeug unterscheiden. | Mittel, Welle 2 |
| 10 | Pirat – Hafenfreibeuter | Kurzer Schiffsbug, Holz-/Metallkontrast, kleines eingeklapptes Segel. | Hafenflitzer als Ausgangspunkt prüfen; kein großes Sicht blockierendes Segel. | Mittel, Welle 2 |
| 11 | Tier-Karts – Pfotenflitzer | Ein Tiermotiv je Hülle, lesbare Ohren-/Schwanzform, passende Stoßfänger. | Gecko Velo und Moosläufer zuerst ausarbeiten; keine beliebige Farbsammlung. | Mittel, Welle 2 |
| 12 | Ritter / Burg – Sternenritter | Schildnase, kleine Zinnen am Heck, weiche Metallformen. | Neue Hülle, keine Spitzen vor dem Fahrer; Hauptform breit und stabil. | Mittel, Welle 2 |
| 13 | Süßigkeiten – Zuckerschweif | Bonbonflossen und klare Pastelllackierung, essbare Motive als feste Geometrie. | Neues Thema; zwei Hauptfarben, keine kleinteilige Texturüberladung. | Mittel, Welle 2 |
| 14 | Neon / Blitz – Zuri Volt / Blitz | Schmale Lichtlinien, gezackte Silhouette, dunkle neutrale Flächen. | Bestehende Designs differenzieren, keine doppelte neue SKU. | Hoch nach Pilot |
| 15 | Hover – Wolkenstrom | Sichtbare Schubpods, bodennahe Schwebeanmutung, lesbare Schattenfläche. | Spätere Sondermechanik nur nach separatem Gameplay-Prototyp; Kosmetik darf Physik nicht vortäuschen. | Später |
| 16 | Offroad – Terra / Dünenspur | Höherer Aufbau, Schutzbügel, Unterfahrschutz, grobes Reifenprofil. | Vorhandene Designs ausbauen; normaler und sandiger Geländelook unterscheiden. | Hoch nach Pilot |
| 17 | Eis / Schnee – Schneewacht | Kompakter Schneepflugakzent, warme Kabinenfarben, eisblaue Schutzflächen. | Schneewacht weiterentwickeln; Schneeeffekte profilabhängig. | Mittel, Welle 2 |
| 18 | Kutsche / Prinzessin – Sternenkutsche | Offenes, niedriges Kutschencockpit, große Radornamente, kleine Kronenform. | Neues Fahrzeug; modernes Fantasiethema, keine Zuordnung nach Geschlecht. | Mittel, Welle 2 |
| 19 | Roboter / Mecha – Mecha Mino | Breite modulare Schulterteile, kleine Werkzeugarme, leuchtender Kern. | Neue Hülle, zuerst rein visuelle Mechanik; Animation erst mit geprüften Kollisionsräumen. | Später |

**Auswahlregel:** Vor einer Welle liegen vollständige drei Vergleichsbilder, eine Silhouettenprüfung und ein konkreter eigener Spielcharakter vor. Ein Kind soll das Fahrzeug an Form und Verhalten unterscheiden können. Erweiterungen starten mit einer kleinen Welle; der Katalog ist keine Verpflichtung zu 19 zusätzlichen gleichzeitig veröffentlichten SKUs.

## 7. Garage, Menüs und Rennpräsentation

### 7.1 Garage als zusammenhängende Bühne

Die vorhandene Bühne bleibt der Anker. Der erste Blick zeigt Fahrzeug plus Fahrer groß, schräg von vorn, mit klarer Bodenberührung und einem ruhigen Hintergrund. Breites weiches Hauptlicht, schwächeres Gegenlicht und die vorhandene Reflexionsquelle machen Form erkennbar. Panelglanz soll das Fahrzeug nicht überstrahlen. Ein starker Schatten-/Helligkeitskontrast zwischen Bühne und Hintergrund ist wichtiger als zusätzliche Partikel.

Die obere Ebene erhält drei eindeutige Aktionen: **Fahren**, **Mein Kart**, **Strecken**. Fortsetzen steht bei vorhandenem Spielstand sichtbar darüber oder ersetzt den primären Start. Fahrzeug, Fahrer und Teile werden innerhalb derselben Bühne gewechselt. Modus und Schwierigkeit sind verständlich beschriftet; Detailwerte erscheinen auf Wunsch. „Zurück“ führt jeweils zum vorherigen Schritt und vom obersten Schritt in die Spielewelt, ohne Einstellungen zu verlieren.

Die Fahrzeugauswahl zeigt ein großes aktuelles Kart und eine ruhigere Liste. Gesperrte Modelle können angesehen werden; Freischaltbedingungen sind konkret und ohne Kaufdruck. Fahrerreaktionen sind kurze passende Animationen. Die Garage blendet sie bei reduzierter Bewegung aus. Dekoration und Trophäen illustrieren tatsächlich erreichten Fortschritt; keine neuen Währungen oder Belohnungsbuchungen werden im Präsentationslayer erfunden.

| Bereich | Konkreter Auftrag | Abnahme |
|---|---|---|
| Hauptmenü | Hero-Kart sichtbar halten, bis zu drei primäre Entscheidungen, Fortsetzen prominent. Bestehenden `kart_neon_hub`/Spatial-Pfad zusammenhängend gestalten. | Kind kann Rennen beginnen, eigenes Kart finden und zurückkehren; keine doppelte Startleiste. |
| Fahrzeug/Fahrer | Gleiche Bühne, nachvollziehbarer Auswahlzustand, Perspektivwechsel Front/Seite/Heck, Reset der Kamera. | Kein abgeschnittener Fahrer auf Fold-/Tabletformaten; Rotation verhindert keine Auswahl. |
| Garage/Tuning | Lack, Teile, Effekte als nachvollziehbare Stationen; Wirkungsänderung sofort am Kart zeigen. | Vorherige Auswahl bleibt beim Wechsel bestehen; keine neuen Leistungsvorteile durch rein kosmetische Teile. |
| Strecke/Modus | Echte Übersicht der Strecke, Thema, Kurven-/Sprungcharakter, kurze Schwierigkeitserklärung. | Kein irreführendes Artbild eines anderen Streckenstands; Start/Zurück auch im kleinsten Layout sichtbar. |
| Laden | Vorhandenes Zielmotiv und ein konkreter Spieltipp; Fortschritt nur anzeigen, wenn technisch messbar. | Übergang ohne langen schwarzen Zwischenzustand; Abbruch/Rückkehr definiert. |
| Ergebnis | Drei klar lesbare Dinge: eigener Abschluss, Verbesserung, nächste Aktion. Podium und Fahrerreaktion im Hintergrund. | Belohnung genau einmal, Wiederholen und Weiter funktionieren nach Wiederaufnahme. |
| Freischaltung | Neu gewonnenes Fahrzeug in derselben Bühne kurz vorstellen, freiwilliges Ansehen. | Keine Zwangskette von Dialogen und kein endloser Konfettieffekt. |

Touchziele müssen auf Android mindestens 48 × 48 dp groß sein; Godot-Pixel allein sind kein dp-Nachweis. Host-Dichte, Safe Area, Klappzustand, Systemleisten und größere Texte werden im Gerätescreen geprüft. Gesten erhalten sichtbare Alternativen, Fokus und Auswahl sind zusätzlich zur Farbe erkennbar.

### 7.2 Rennen: mehr Klarheit, mehr Materialgefühl

Die erste Verbesserungsrunde konzentriert sich auf vorhandene Strecken und nachvollziehbares Feedback. Pro Oberfläche gibt es eine definierte Materialfamilie sowie passendes Reifenfeedback: Asphalt mit sparsamem Driftabrieb, Sand/Erde mit kurzen Staubfahnen, Wasser mit kleinen Spritzern, Schnee mit leichten Flocken und kompakter Spur. Die Produktion prüft zuerst, was die bestehenden Track-/FX-Systeme bereits leisten; vorhandene Systeme werden erweitert.

Boost bekommt eine lesbare Folge aus Antizipation, Schub und Abklingen. Der Effekt bleibt hinter dem Fahrzeug, damit Strecke und Rivalen sichtbar bleiben. Kamerafeldweite, Geräusch und leichte Fahrwerksreaktion unterstützen Geschwindigkeit. Reduzierte Bewegung unterdrückt die zusätzlichen Kamerabewegungen. Kollisionen geben kurzen Impuls, Ton und begrenzte Funken, keine Dauererschütterung. Items müssen von Form und Farbe unterscheidbar sein; wichtige Richtungsinformation darf nicht nur im Effektlicht liegen.

Start und Ziel erhalten eine gemeinsame Bildsprache mit sichtbarer Linie, klaren Signalen und kurzer Fahrerreaktion. Fahrhilfen gehören in ruhige Zwischenphasen oder ein bewusst geöffnetes Hilfefenster; keine überraschende Erklärung darf mitten in einer anspruchsvollen Fahrsituation erscheinen. Kart bleibt im vorhandenen Produktvertrag ein Belohnungsspiel ohne Schulfragen im Rennen (`kart_catalog.gd`). Schulische Lernhilfen bleiben in der App und den dafür vorgesehenen anderen Lernspielmodi. Belohnungen und Rennen bleiben in ihren bisherigen Zuständigkeiten.

FX werden gepoolt und räumlich begrenzt. Zuerst werden maximale gleichzeitige Emittenten und sichtbare Flächen gemessen. Erst danach werden Staubdichte, Partikelzahl, Schatten und Transparenzstapel erhöht. Ein intensiverer Look ohne gerätebezogene Framezeitmessung ist noch keine Qualitätsverbesserung.

## 8. Audit und Ausbau der übrigen Spiele

### 8.1 Routing und Zuständigkeiten

`scripts/app/scene_router.gd::SCENES` enthält die tatsächlichen Routen für `world`, `kart`, `kart_parcours`, `cards`, `quiz`, `memory`, `puzzle`, `rhythm`, `chess`, `jump`, `run`, `skypost`, `stars`, `connect_four`, `build`, `settlement` und `treasure`. `game_hub_routes.gd` hat elf native Weltportale. Seine Dokumentation hält ausdrücklich fest, dass die Flutter-Spielkacheln unabhängig bleiben. Das Fehlen eines Tischspiels in diesen elf Portalen bedeutet daher nicht, dass sein App-Einstieg fehlt.

Memory, Quizshow und 4 Gewinnt verwenden Godot als Präsentation einer Dart-Instanz. Ihr Host besitzt Spielregeln beziehungsweise Antworten, Gegner, Speicherstände und Belohnungen. Ein schöneres natives Menü darf keine zweite konkurrierende Spielinstanz erzeugen. Cards und Schach haben andere vorhandene Zuständigkeitsmodelle; man darf nicht für alle Spiele dieselbe Migration voraussetzen.

### 8.2 Konkrete Erweiterungspakete

| Spiel | Verifizierter Ausgangspunkt / Quelle | Nächstes Produktionspaket | Wichtige Abnahme |
|---|---|---|---|
| Lumo World | `lumo_world.gd`, `lumo_world_quests.gd` und vier Inhaltepakete. Offener Kern: 4 Missionen, Sonnenhafen: 5, Sternenstadt: 3, Waldheim: 12 in den jeweiligen JSON-Dateien. Der Kern markiert einige Orte ausdrücklich als Prototype. | Regionenkarte mit klaren offenen Aufgaben, einheitliche Orientierung, Hauptorte als finale Art-Kits, pro Region eine kurze Geschichte mit mehreren sinnvollen Tätigkeiten. Bestehende Missionen zuerst vollständig durchspielen. | Portalrückkehr, Fahrzeuge/zu Fuß, Missionsreihenfolge, Karten und Belohnung bleiben korrekt; keine Behauptung einer bereits vollständig abgenommenen offenen Welt. |
| Cards | `cards/cards_session.gd`: Sternenstich, Punktlandung, Sternenleiter, Quartett; kindgebundene Saves, stabile Ergebnis-ID, `settle()` schützt vor Doppelbuchung. | Ein gemeinsamer hochwertiger Tisch, gut lesbare Kartenvorderseiten, Regelbeispiel direkt vor erster Partie, zwei neue thematische Kartensätze nach vorhandener Regelabnahme. | Handkarten bleiben lesbar; Kartenablauf/Regelgültigkeit und Belohnung ändern sich durch Animation nicht. |
| Quizshow | `quiz/quiz_studio.gd`: hostgeführter Fragen-/Joker-/Fortschrittszustand; Fächer alle/Deutsch/Mathe/Sachunterricht; Revision/Ack-Vertrag. | Bühne beruhigen, Frage und Antworten stärker gewichten; Erklärmoment nach Antwort; geordnete lokale Audio-/Tutorhinweise aus gemeinsamem Hilfesystem. | Keine Antworten vor Freigabe, keine neue Frage bei altem Ack, korrekte Rückkehr bei fehlendem Host, lesbare lange Fragen. |
| Memory | `memory/memory_table.gd`: fünf Kartenzahlen 8/12/16/20/24, Motivgruppen alle/Tiere/Weltall/Garten; verdeckte Motive kommen nicht im Darstellungszustand an. | Drei konsistente hochwertige Motivkollektionen, prägnante Rückseite, ruhige Tischmaterialien, optionaler kooperativer Erinnerungsmodus im bestehenden Hostmodell. | Verdeckte Karten bleiben tatsächlich verborgen; keine Renderer-KI mit Geheimwissen; Touch-/Layoutprüfung bei 24 Karten. |
| Puzzle | `creative/puzzle_world.gd`: fünf Motive; vorhandene Teilgrößen und optionales Drehen, kindbezogene Fortsetzung. | Motivbibliothek nach Schwierigkeit, naturkundliche und fantasievolle Szenen, sortierbare Ränder/Farben und schrittweise Formhilfe. Erst fünf bestehende Bilder auf Kanten/Lesbarkeit prüfen. | Puzzle bleibt bei Pause/Neustart identisch, Teile springen nicht, Bildhilfe entwertet den Lernprozess nicht. |
| Rhythm | `creative/rhythm_tour.gd`: vier Tourstufen Wiese/Wolken/Funken/Mond; Tippen, Halten, Wischen; bestehendes Freispiel bleibt erhalten. | Acht zusätzliche kurze Rhythmusstücke als späteres Inhaltspaket; spielerische Takt-/Hörwerkstatt, Audio-Latenzkalibrierung, besser lesbare Halte-/Wischzeichen. | Zeitbasis und Ton synchron, Pause/Fortsetzen ohne Sprung, reduzierte Bewegung und Hör-/Sehhilfen. |
| Schach | `chess/chess_table.gd`, `chess_school.gd`: Regeln, Schule, Aufgaben und Partien; räumlicher Tisch und lesbare Brettansicht. | Figurenfamilie mit sehr unterscheidbaren Silhouetten, kurze Ursachenhinweise statt bloßer Fehlermeldung, fokussierte Endspiel-/Taktiklektionen. | Legale Züge, Schach/Matt/Patt, Umwandlung, Abbruch des Denkprozesses und Belohnungen unverändert. Klare Figurenidentität wichtiger als Ornament. |
| Jump & Run / Wolkeninseln | `jump_islands.gd`, `jump_expeditions.gd`: drei Kurse auf zwölf Inseln, Checkpoints, freiwillige Erkundungsziele. | Zwei neue handgebaute Kursfamilien mit eigener Spielidee; klarere Landeflächen, Kameraführung und erreichbare Bonuswege. Zuerst Eintritt/Fortsetzen auf Android erneut prüfen. | Fair erreichbare Sprünge, Touch-Jump/Stick gleichzeitig, keine harten Präzisionspflichten auf Hauptroute; keine alte Absturzmeldung ohne neue Reproduktion bestätigen. |
| Lumo Lauf | `run/lumo_run.gd`: eigene Kurs-/Sessionstruktur, Klassen-/Fachbezug, Lernstopps; getrennt von Wolkeninseln. | Abschnittsweise Artpolitur mit klarer Laufrichtung, Hindernisfamilien und kurzen freiwilligen Entdeckerzielen. | Kursfortsetzung, Hindernislesbarkeit, sichere Kameraränder, Frage nur an vorgesehenem Lernstopp. |
| Sternenpost | `skypost/sky_post*.gd`: getrennte Flug-, Liefer-, Renn-, Menü-, Kamera-, Audio- und Tuningmodule. | Liefergeschichten nach Adress-/Routenstufe; klarer Paket-/Zielhinweis; bessere Landschaftspunkte und kleine Bewohnerreaktionen. | Flugkontrolle, Lieferung nur einmal, Spielstand, ruhige Rückkehr, geringe Bildschirmüberdeckung. |
| Sternenjagd | `star_collect_game.gd`: drei Wellen mit 5/7/9 Sternen, bewegte Sterne, Bonus, kindbezogene Bestzeit; keine Lernwährung. | Zweiter frei wählbarer Entdeckermodus ohne Zeitvergleich, drei Sternenmuster, prägnante Welleninszenierung. | Sterne bleiben im erreichbaren Safe-Bereich, Pause stoppt Uhr und Bewegung, keine neu eingeführte Währungsbuchung. |
| 4 Gewinnt | `connect_four/connect_four_table.gd`: Darstellung des vorhandenen Dart-Engines, ausschließlich bestätigte legale Historie; kein nativer Bot oder Reward-API. | Hochwertige Chips und Brett, sichtbare Droh-/Blockierhilfe auf Wunsch, kurze Drei-Züge-Lernaufgaben im Host. | Schnelles Doppeltippen, alter Ack, Rückkehr, Gerätewechsel und Gegnerzug erzeugen keine zweite Aktion. |
| Logikspiele | Kein einheitlicher eigener `logic`-Top-Level im gelesenen Godot-Router. Logik kommt als Aufgabenfach in anderen Spielen vor; Flutter-Kachel und Logikbestand separat prüfen. | Muster-, Reihen-, Zuordnungs- und Kombinationswelten an gemeinsames Kompetenzschema binden; nicht durch eine ungeprüfte neue Godot-Sammelroute ersetzen. | Aufgabenlösung, passende Hilfestufe und Rückkehr über die tatsächliche Flutter-Route. |
| Bauwelt | `creative/build_world.gd`, Route `build`. Eigenständige kreative Welt. | Kurze Bauaufträge mit mehreren Lösungen, saubere Materialfamilie und einfache Objektwerkzeuge; freies Gestalten erhalten. | Speichern/Laden großer Bauten, Undo-Verhalten, Touch-Auswahl; keine MC-Fragenpflicht für kreatives Bauen. |
| Dorf & Wirtschaft | `creative/build_settlement_world.gd`, Route `settlement`; eigener Modus im Hub. | Verständliche Lieferketten, freundliche Bewohner, sichtbare Ursache/Wirkung und kleine Projektziele. | Wachstum und Ressourcen bleiben nachvollziehbar, kein unkontrollierter Timerdruck, korrekte Rückkehr aus World. |
| Schatzsuche | `creative/treasure_world.gd`, Route `treasure`. | Landmarken, kindgerechte Kartenhinweise und logische Rätselketten statt wahlloser Suchobjekte. | Jeder Auftrag hat erkennbaren nächsten Schritt; Wiederaufnahme und bereits gefundene Objekte konsistent. |
| Kart-Parcours | `kart_parcours` und `scripts/games/parcours/`; derselbe Kartkontext mit Abenteuerelementen. | Eine vollständige Musterroute mit Fahren/zu Fuß/Abkürzung polieren; Hauptweg und freiwillige Geheimnisse unterscheiden. | Wechsel Fahrer/Fußgänger, Kartstandort, Brücken-/Schalterzustand und Rückkehr korrekt. |

Die Inhaltepaketzahlen von World sind Dateibefunde, keine Aussage über erreichte Spielstunden. Insbesondere zwei gleich benannte Aufgaben in verschiedenen Regionen oder nicht erreichbare Bedingungen dürfen nicht allein durch Zählen als hochwertige Inhaltsfülle gelten. Eine Durchspielmatrix muss jede Mission mit Einstieg, Voraussetzungen, Erfolg, Abbruch und Wiederaufnahme erfassen.

### 8.3 Gemeinsame Produktidentität

Alle Spiele erhalten dieselbe erkennbare Sprache für Start, Pause, Hilfe, Zurück, Fortsetzen und Ergebnis. Symbol plus Wort ersetzt rein farbige Zustände. Lumo motiviert mit konkretem Bezug zum Versuch und vermeidet dauernde Unterbrechung. Fortschritt zeigt fertige Aufgaben, nächste erreichbare Schritte und persönliche Verbesserung. Ein neuer globaler Belohnungsdienst ist kein notwendiger Teil dieses Artrefreshs.

Die Lernwerkstatt kann aus Quizshow, Lesen, Logik und Lernstopps über eindeutige Fach-/Klassen-/Kompetenz-IDs geöffnet werden. Godot soll einen Hilfeauftrag an den Host senden und dessen Ergebnis anzeigen; eigene parallele Lerninhaltskopien werden vermieden. Baby Lumo ist für ruhige Erklär- und Ergebnisphasen vorgesehen. Seine spätere Begleiterintegration darf keine unbelegte Annahme eines vorhandenen vollwertigen 3D-Rigs treffen.

## 9. Konkrete Produktionspakete und Branchstruktur

| Paket | Zuständigkeit / Dateien | Liefergegenstand | Freigabegate |
|---|---|---|---|
| G0 – Bestandsbeweise | Tech Art + QA; dieses Dokument, GLB-Bericht, vorhandene Capture-Skripte | Tatsächliche 24er-Flottentafel, 10er-Fahrertafel, Menü-/Rennbilder je Profil und Versionsmanifest. | Jedes Bild mit Commit, Engine, Profil, Kamera und Quelle; keine generierten Marketingbilder als Laufzeitbeleg. |
| G1 – Materialadapter | Godot; `kart_meshy_material.gd`, `kart_meshy_paint.gdshader`, Aufruf in `kart_production_vehicle.gd` | Der hier vorbereitete schmale Kandidat mit Rückfällen. | 90 Prüfungen, gleiche Licht-/Kameravergleiche und kompletter Garagenlauf bestanden; Android-/Geräteabnahme bleibt eigenes Gate. |
| G2 – Drei Hero-PBR-Sets | Blender/Texture Artist; zuerst Comet, Glider, Phantom, vorhandene `tools/lumo_kart_art/` nutzen | Drei vollständige Quellmodelle/Maps/Masken, zusammengehörige LODs, Materialmanifest, echte Render. | Silhouette erhalten, Reifen/Lichter getrennt, passende LOD-Übergänge und Profilspeicher. |
| G3 – Garagenregie | UX + Godot; `kart_spatial_menu.gd`, `kart_garage_menu.gd`, Showroom/Track/Parts-Module | Eine kohärente Bühne, klare Aktionen, Kameravorgaben und verbesserte Kontraste. | Fold offen/geschlossen, Tablet, Safe Area, Textskalierung, reduzierte Bewegung, gespeicherte Auswahl. |
| G4 – Rennmaterialien/FX | Tech Art + Gameplay; bestehende Track-/FX-Systeme | Drei abgestimmte Oberflächenfamilien als Pilot, kurze kontrollierte Drift-/Boost-/Zieleffekte. | Gemessene Sichtbarkeit und Profilkosten im gleichen Rennszenario; keine Steuerungs-/Physikänderung im Art-PR. |
| G5 – Wunschflotte Welle 1 | Art + Gameplay nach G2 | Überarbeiteter Koloss/Werkmeister plus priorisierte neue Themen; keine ungetestete 19er-Welle. | Vollständige zwölfstufige Pipeline je Fahrzeug, verständliche Stats, Save-/Unlock-Kompatibilität. |
| G6 – Spielepolitur | Je Spiel eigener Maintainer; Tabelle in Abschnitt 8 | Kleine abgeschlossene Pakete mit Einstieg, Inhalt, Hilfe, Ergebnis und Fortsetzen. | Hostzuständigkeit, Belohnungsdedup, Touch und Wiederaufnahme je Spiel. |
| G7 – Appintegration | Flutter/Godot-Integration | Godot-Quellpin, nachweislich daraus erzeugte Exportartefakte, gemeinsame APK. | Exakter Quell-/Engine-/Artefakthash, Tests, Installation, Start-/Rückkehrmatrix. |

Empfohlene Folgebranches sind `refresh/kart-material-candidate`, `art/kart-hero-pbr`, `refresh/kart-garage-flow`, `refresh/kart-surface-feedback` und ein Branch pro abgeschlossenem Spielpaket. Das sind Arbeitsvorschläge, keine Behauptung bereits angelegter Remote-Branches. Der aktuelle Sammelzweig dient Review und Sicherung. G1 darf unabhängig von G3 geprüft und bei fehlendem Mehrwert verworfen werden. G2 ist eine richtige Assetproduktion und bleibt auch sinnvoll, wenn der Zwischenadapter nicht übernommen wird.

Jeder PR nennt Ausgangsproblem, konkrete geänderte Darstellung, betroffene Dateien, erhaltene Zuständigkeiten, echte Prüfergebnisse und offene Gates. Produktionsbranches werden nicht direkt beschrieben oder ungeprüft gemergt. Der Integrations-PR ändert den Godot-Pin erst auf einen überprüften Commit; kein beliebiger neuerer Branch ersetzt den vom Nutzer genannten Ausgangspunkt.

### Präziser Blender-Arbeitsauftrag für die ersten drei Fahrzeuge

**Input:** Die exakten drei Meshy-Quellhüllen, die jeweiligen mechanischen Aurora-Plattformen, vorhandene Fahrer-/Ankermodelle, Originalfarbpalette und bestehende Flottenhüllen mit LODs. Vorhandene originale Achsen, Markernamen und die Maße der Plattform sind verbindlich. Kein Markentausch, keine stilistische Neuausrichtung ohne Vergleich mit dem Original.

**Output pro Design:** Bearbeitbare `.blend`-Quelle, dokumentierter Export, finale GLBs/LODs, Texturquellen und Laufzeittexturen, Lack-/Materialmaske, numerischer Maß-/Dreiecks-/Materialbericht, neutrale Vergleichsansichten und tatsächliche Godot-Bilder. Die Ablage folgt den vorhandenen Produktionsverzeichnissen; neue Dateipfade werden vor Import im Manifest registriert. Das endgültige `.blend`-Archiv wird nicht unnötig in die APK exportiert.

**Konkrete Arbeit:** Comet erhält kontrollierte Karosseriekanten und saubere Materialtrennung bei Erhalt von Nase, weißen Streifen und orangefarbenen Akzenten. Glider wird zum Referenzfall für sehr hellen Lack und erhält klare Kontraste zwischen Weiß, Glas, Gummi und Schmuckflächen. Phantom wird zum Referenzfall für dunklen Lack, dessen Form auch unter schwächerem Licht lesbar bleibt. Bei allen dreien werden Cockpitkante, Reifenhausöffnung, Übergänge zu mechanischen Teilen, Fahrerfreiraum, Lichtmodule und Nah-/Fernkonsistenz gezielt geprüft.

**Reject-Kriterien:** Sichtbar abgeschnittener Fahrer, kollidierende Hände/Lenkrad, veränderte Fahrphysik ohne getrennten Auftrag, lackierte Reifen, rein texturierte falsche Mechanik, UV-Nähte an wichtigen Flächen, deutlich wechselnde Silhouette beim LOD, fehlende Source-/Hashangaben oder ausschließlich Offline-Render ohne Spielintegration.

## 10. Geräte- und Qualitätsgates

`project.godot` sieht unterschiedliche Rendererpfade vor. `performance_manager.gd` besitzt LOW/MEDIUM/HIGH sowie einen gesonderten ULTRA-Zustand, gespeicherte manuelle Wahl und Einschränkungen teurer Effekte nach Renderer/Plattform. Dieses vorhandene System ist der Ansatzpunkt für Skalierung. Desktop-Forward+-Bilder sind kein automatischer Nachweis für den Android-Mobile-Renderer.

**Ziel, noch nicht gemessen:** Stabile 60 Hz auf dem Referenzgerät in der tatsächlich freigegebenen Rennkonfiguration. Dabei sind Framezeitverteilung, thermischer Verlauf und wahrnehmbare Stotterer zu bewerten, nicht nur ein FPS-Mittelwert. Als Ausgangsgate wird ein 15-minütiger Lauf mit P95-Framezeit nahe oder unter 16,7 ms angestrebt. Ladespitzen, Shaderkompilation und Hintergrund-/Vordergrundwechsel werden separat ausgewiesen. Für schwächere Geräte werden reduzierte LOD-/Textur-/Partikelprofile tatsächlich gefahren; ein 30-Hz-Modus wäre eine bewusste Produktentscheidung, keine heimliche Erfüllung des 60-Hz-Ziels.

Die Abnahmematrix umfasst Fold7 offen und geschlossen, mindestens ein schwächeres Android-Gerät und ein Tablet. Jedes Gerät durchläuft Garage, Fahrzeug-/Fahrerwechsel, Tuning, Strecke/Modus, Rennstart, Drift/Boost, mehrere Rivalen, Pause, Hintergrund, Wiederaufnahme, Ziel und Rückkehr zur Flutter-App. Beim Falten dürfen Fokus, Auswahl und Spielstand nicht verloren gehen. Ein kalter und ein warmer Lauf werden getrennt protokolliert.

Vor einem gemeinsamen APK-Pin sind außerdem die vorhandenen relevanten Regressionen auszuführen: `kart_meshy_assets_regression.gd` für Fit/Mechanik/LODs, Fahrer-/Arm-/Garagentests für die gewählten Modelle, Workshop-/Flottenprüfungen und je betroffenem Spiel Host-/Session-/Return-Tests. Der Meshy-Produktionsworkflow wurde inzwischen tatsächlich ausgeführt: unter anderem 404 Fit-/LOD-Checks, 1.663 Dyno-Parts-Checks und 333 zusätzliche Fahrerchecks ohne Fehler. Testläufe prüfen jeweils ihren exakten Quellstand. Weitere Prüfumfänge bleiben anhand des gemeinsamen Prüfberichts zu unterscheiden.

## 11. Quellen und Nachweispaket

Alle nachstehenden Repositorybezüge gelten für die oben genannte Basis, außer die ausdrücklich als neuer Kandidat benannten Dateien:

- **Aktiver Aufruf und Garage:** `scripts/games/kart_island.gd::_show_garage`, `kart_spatial_menu.gd`, `kart_garage_menu.gd`, `kart_garage_showroom.gd::build/studio_sky/apply_reflections`, `kart_neon_hub.gd`.
- **Flotte und Technik:** `scripts/games/kart_fleet.gd::_build`, `kart_catalog.gd::_all_tracks/MODES/DRIVERS`, `kart_production_vehicle.gd::BODY_OF/_install_meshy_close_shell/update_distance`, `kart_vehicle_finish.gd::apply_paint`, `kart_production_driver.gd`, `scripts/games/lumo_opponent_roster.gd`.
- **Assets:** Exakter Gitbaum unter `assets/kart/production/{karts,fleet,meshy,drivers,garage,details}` und drei tatsächlich geladene GLBs; binäre Ergebnisse in `evidence/meshy-source-audit.json`.
- **Spieleinstiege:** `scripts/app/scene_router.gd::SCENES`, `scripts/games/game_hub_routes.gd::ENTRIES`, die jeweils in Abschnitt 8 genannten Spielquellen.
- **World-Inhalte:** `assets/creative/lumo_world/open_world_content.json`, `sonnenhafen/sonnenhafen_quests.json`, `sternenstadt/auftraege.json`, `waldheim/auftraege.json`; zugehörige regionale Loader und Questvalidierung.
- **Skalierung:** `project.godot`, `scripts/systems/performance_manager.gd`, Fahrzeug- und Fahrerprofilpfade.
- **Neue technische Evidenz:** `evidence/material-regression-godot-4.6.3.log`, `evidence/renderer-status.md`, `evidence/source-hashes.json`, `evidence/comet-original-blender-cpu.png` samt reproduzierbarem CPU-Render-Skript.

Für die Shader-/Material-API wurde ausschließlich die offizielle Godot-Dokumentation herangezogen: [Spatial shader, Godot 4.6](https://docs.godotengine.org/en/4.6/tutorials/shaders/shader_reference/spatial_shader.html) und [BaseMaterial3D, Godot 4.6](https://docs.godotengine.org/en/4.6/classes/class_basematerial3d.html). Diese Dokumentation begründet API-Semantik, keine Qualitätsbehauptung über das konkrete Produkt.

**Ergebnis dieser Arbeitsstufe:** belegter Quellaudit, tatsächlicher Assetaudit, ausführbarer begrenzter Materialkandidat mit bestandenen Import-/Adapterprüfungen, tatsächliche Rendervergleiche, ein produzierter eigener Drei-LOD-Fahrzeugpilot und konkrete Produktionsaufträge. Die umfangreiche Art-, Inhalte- und Geräteproduktion ist in diesem Bericht präzise beauftragt, aber noch nicht als ausgeliefert ausgewiesen.
