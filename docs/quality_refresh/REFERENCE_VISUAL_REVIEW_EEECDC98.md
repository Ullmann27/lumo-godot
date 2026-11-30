# Referenzstrecken: tatsächliche Bildprüfung des Stands eeecdc98

## Quelle und Aussagegrenze

Geprüfter Spielstand: `eeecdc98c296a49179db259e8b8ec3f3ed176db4`, GitHub-Actions-Run `46299415541`.
Originalartefakt `15326292315`, 138.757.911 Bytes; ZIP-SHA256
`1421f636bcf6f9a29f210d4e78b675b8f5163d3b5af0d4924e6eebb2056d225d`.

Das vollständige ZIP wurde vor dem Lesen der PNGs gegen diese Prüfsumme geprüft. Die unten genannten Bilder sind unveränderte Engineaufnahmen aus dem Artefaktverzeichnis `states/`; ihre Frame-Dateien tragen denselben Namen mit `_frame.json`. Tatsächlich angesehen wurden die Start-, Hafen-, Sprung-, Looping- und Wasseransichten. Es handelt sich um normale Rennkamera beziehungsweise gezielt angefahrene Mechanikzustände, nicht um neue Konzeptbilder.

Renderbedingungen: Godot 4.6.3, Compatibility, Profil high, 1280 × 720. Der CI-Softwarerenderer ist kein Android-Zielgerät. Drawcalls und Primitive-Zähler sind Zähler des jeweils abgebildeten Frames, keine gemessenen Bilder pro Sekunde. Die isolierten Zustandsbilder bilden keine vollständige Runde ab.

**Grafischer Status: nicht abgenommen.** Der mechanische Erfolg der Zustandsprüfung und die bislang erfolgreichen Fahrnachweise ersetzen weder die Referenzbildprüfung noch eine menschliche Fahrprobe oder eine Fold7-Messung.

## Beobachtungen an den tatsächlichen Bildern

| Originalbild | Sichtbarer Befund | Drawcalls / Primitive |
|---|---|---:|
| apex_lagune_start.png | Asphalt, Lumo und Fahrtrichtung sind deutlich erkennbar; Himmel und Schatten sind gegenüber dem älteren 699-Stand verbessert. Die Boxenfront wirkt noch wie eine durchgehende helle Wand mit blauen Rechtecken. Die Zuschauerreihen liegen hinter dieser Wand, statt sichtbar über den Garagen zu sitzen. Palmenkronen sind dünn; die rechte Landschaft ist eine weitgehend ungegliederte Ebene. | 705 / 783.186 |
| harbor_inner_route_before.png | Straße und Küstenhafen sind lesbar. Die linke Böschung besteht aus einer sehr großen braunen Schräge. Villen und Hafengebäude zeigen einfache Kastenformen; die vorhandenen texturierten Palmenstämme sind erkennbar, ihre Kronen verlieren sich jedoch in dünnen Blattlinien. | 572 / 538.569 |
| shark_ring_success_before.png | Der neue Ring ist räumlich erkennbar; seine Spielmechanik wird getrennt beurteilt. Hinter und neben der Bucht fehlen eine ausreichend gegliederte Felsküste und räumlich überzeugende Vegetationsschichten. | 543 / 446.680 |
| loop_complete_with_100ms_hitch_loop_04.png | Die Fahrbahn, das Kart und Lumo sind nun sichtbar beleuchtet. Die zuvor dunkle Loopingkrone und die massive Wandverdeckung sind in diesem Bild deutlich verbessert. Höhlenhülle und Holzstruktur bleiben einfach und flächig. Das H05-Referenzniveau ist damit nicht erreicht. | 288 / 382.653 |
| precision_valid_event_002_spatial_landing.png | Landefahrbahn, Fahrzeug und nächste Fahrtrichtung sind lesbar. Große blaue Wandflächen und rechteckige Laternenflächen vermitteln noch zu wenig Material- und Formtiefe. | 530 / 540.686 |
| water_active_before.png | Die Anfahrt ist lesbar, die Umgebung zeigt dieselben breiten unmodellierten Küstenflächen. Die reine Vorheransicht belegt für sich keinen Wasser-Treffer oder dessen zeitliche Fairness. | 543 / 448.290 |

Die Haikontakt-, Ringdurchflug- und aktiven Wasserbilder wurden dem Gameplay-Verantwortlichen mit ihren originalen Frame-Metadaten zur getrennten visuellen und mechanischen Prüfung bereitgestellt.

## Konkrete Korrekturen aus diesen Befunden

Die nachfolgenden Änderungen sind ein neuer **Kandidat nach eeecdc98**. Sie sind in den oben bewerteten PNGs noch nicht enthalten:

- Der Küstenquerschnitt verwendet gemeinsame Fels- und Grasterrassen statt der früheren sechs Punkte mit einer langen braunen Schräge. Alle Nachbarstreifen teilen ihre Randpunkte. Die straßennahe freie Fläche, die flachen Bauplätze und die abgesenkte Innenseite enger Kehren bleiben erhalten.
- Ferne Landzungen bekommen eine abgestufte, unregelmäßige gemeinsame Geometrie; die Platzierung prüft weiterhin den Abstand zur tatsächlichen Straße. Es entstehen keine zusätzlichen Kollisionen oder unsichtbaren Hindernisse.
- Die Villen werden aus vorhandenen Sonnenhafen-Wänden, Fensterrahmen, Fensterläden, Balkonen, Gesimsen und Ziegeldächern zusammengesetzt. Der vorhandene Leuchtturm ersetzt die gestapelten primitiven Zylinder. Es werden keine fremden Assets eingeführt.
- Die Teile einer Villa werden zu einer Oberfläche mit erhaltenen Normalen, UVs, Atlas-Kacheln und relativen Vertexfarben zusammengeführt. Drei echte geometrische LODs reduzieren das Modell in der Entfernung. Das gemeinsame originale Dorfmaterial bleibt zuständig; ein Fenster erzeugt keinen eigenen Drawcall.
- Die Boxen besitzen offene Vorderseiten, echte Seiten- und Rückwände, Werkbänke und Werkzeugwagen. Die Starttribünen sitzen auf der Garagendachkonstruktion. Der frühere Aufbau versteckte ihre vorderen Sitzreihen hinter den Boxenwänden.
- Nur die Referenzpalmen erhalten eine breitere Blattdeckung. Ihre vorhandenen gebogenen Stämme, gefalteten Wedel, Windanimation und drei Modell-LOD-Stufen bleiben erhalten. Der neue Shaderparameter ist für alle anderen Verwendungen null.
- Die Höhlenlaternen erhalten sichtbare Gehäuse und Käfigstreben. Ein dezentes, nach Pixelgröße ausgeblendetes Steinrelief ergänzt die vorhandenen geometrischen Facetten. Es gibt keine zusätzliche globale Belichtungsanhebung.

Die Fahrbahndaten, Hafenregeln, Hai-/Ringzustände, Checkpoints, Kamera und Geschwindigkeiten werden durch diesen Formpass nicht verändert. Kunstplatzierungen werden aus den aktuellen Kursdaten und ihren Segmentankern ermittelt; Meterzahlen historischer Frames sind keine neuen Platzierungskoordinaten.

## Verfügbare Prüfungen des neuen Kandidaten

Die echten vorhandenen GLBs wurden lokal mit Godot 4.6.3 importiert. Der Architekturvertrag prüft die resultierenden Gebäude statt eines Ersatzmodells: pro Farbvariante 4.908 Dreiecke, eine Oberfläche, drei geometrische LODs, erhaltene Attribute und Abmessungen von 13,82 × 13,50 × 11,51 Metern einschließlich Gesimsen, Kamin und Balkonen.

Die neue Landzungengeometrie besitzt 1.176 Dreiecke; ihre tatsächlichen Flächen wurden auf endliche Koordinaten und entartete Dreiecke geprüft. Beide Quellenprüfungen haben unter 4.6.3 mit Erfolgsmarker, Exitcode null und ohne Parser-/Skriptfehler bestanden. Originale Rohdaten: [art_geometry_source_checks_20261129.json](evidence/art_geometry_source_checks_20261129.json).

Diese Nachweise belegen **keinen** vollständigen Weltaufbau, keine Shaderdarstellung, keine Fahrprobe, keine Zielgeräte-Leistung und keinen Grafikpass dieses neuen Kandidaten. Für die Freigabe folgen der echte Welt-/Sichtbarkeitscheck und neue Bilder derselben Rennansichten in der regulären QA. Insbesondere sind Garagen-/Tribünenanschlüsse, Blattdeckung, Terrassenkanten, das Licht auf den Atlasgebäuden und die tatsächlich sichtbaren Renderkosten zu prüfen.

## Bild-Prüfsummen

| Bild | PNG-SHA256 |
|---|---|
| apex_lagune_start.png | 772fc9576ed2b6ace26166a137e55a4976c76c221ff820d4d3a7b78edad63339 |
| harbor_inner_route_before.png | 748110cbb3d72405ebb63c6c7674e7cd920f2185448c67dc9e9a281f7e06fbb8 |
| shark_ring_success_before.png | 5dcc428ba403f3de446046d69ad4299198dc6a5e8252d84e8f0e49c63bfc8aca |
| loop_complete_with_100ms_hitch_loop_04.png | f81d31a9933420223a2b90bfb5a49407a7278dcc978edee60453699eab8197d9 |
| precision_valid_event_002_spatial_landing.png | 2029dab885d8f9ef35dbe30ec4258a6f6686dba94e1ac622634b409877f41e7f |
| water_active_before.png | 7879dd5eb3a593eaf8665f35502e9540f15aab80e2f8680b1785c3b4d4ab2803 |

Originaler Zustandsbericht `runtime_states.json`: SHA256 `45d08404de763736fc7ee6987e538484c1face208017b38422d4a0e4367a2475`.
Die Dateinamen und Prüfsummen erlauben den erneuten Vergleich mit dem unveränderten GitHub-Artefakt.
