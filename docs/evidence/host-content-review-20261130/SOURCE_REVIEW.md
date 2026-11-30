# Baby Lumo und Lernwerkstatt: tatsächlicher Host-Inhaltsvergleich

Stand der read-only Prüfung: 30.11.2026, 13:09 UTC.

## Ergebnis

Der aktuelle Host [2f8c667041303768eedf3cf308c98bc511a7101e](https://github.com/Ullmann27/lumo-lernen/commit/2f8c667041303768eedf3cf308c98bc511a7101e), Tree `c2825b70a8151a597210f31257bacedbb9753edb`, enthält den vollständigen Produktquellstand aus [PR #558](https://github.com/Ullmann27/lumo-lernen/pull/558). Alle **1.840 Dateien unter lib/, assets/ und test/** haben dieselben Pfade, Git-Blobs und Dateimodi. Es gibt in diesem Bereich auf keiner Seite zusätzliche Dateien. PR558-Kopf `f2ced55480bf893e5422dc5fd10e303be5e67ddc` ist außerdem ein Vorfahr des aktuellen Hosts mit 36 nachfolgenden Commits.

Die Prüfung vergleicht direkt vollständige rekursive Git-Trees mit `truncated=false`. Die GitHub-Compare-Antwort wird ausschließlich für Abstammung verwendet. Sie ersetzt keinen direkten Inhaltsvergleich. Einzelpfade und Identitäten stehen in [source-comparison.json](source-comparison.json).

## Geprüfte Entwicklungsstände

| Stand | Exakter Commit | Inhaltsbefund gegenüber 2f8 |
| --- | --- | --- |
| PR557, ursprüngliches Baby Lumo | `ebffaf2efad0c31fa169c7d9a1d784d94dceb131` | Originalavatar/Rig und zwei Motion-/Lifecycle-Tests identisch; Controller, Header und Header-Test danach weiterentwickelt. |
| PR520, Lernwerkstatt-Relevanz | `fd8b90c9ac4819530164e529462e33d07b9ff464` | Relevanztest identisch; echte Clock-Validierung und task_card-Sperre erhalten. Historischer Einzelworkflow fehlt. |
| PR558, NextGen-Integration | `f2ced55480bf893e5422dc5fd10e303be5e67ddc` | Sämtliche 1.840 Produkt-/Testdateien des ausgewählten Bereichs identisch. |
| Gerettete Modelle | `2f9877b70df442e8e1b0e61bec114356b71df775` | Modellquellen vorhanden und um konkrete Validierungs-/Layoutkorrekturen ergänzt. |
| Geretteter Audioabschluss | `9e7fb15e5f2c85f3cd2511a5d2cf9743bf29fd69` | Aktuelle LumoVoice-Datei ergänzt ausschließlich zwei lastError-Erfolgssperren; aktueller Gesprächscontroller bereits identisch. |

## Tatsächliche Architektur

Baby Lumo wird über `lib/widgets/fox/lumo_baby_conversation_avatar.dart` als vorhandenes `LumoAnimatedFox`-2D-Rig aufgebaut. Die Mundöffnung stammt aus `conversation.avatarMouth`, also der tatsächlich eigenen Audiohüllkurve. Dies ist kein phonemgenauer Visemvertrag und kein neu erstelltes 3D-Skelett. Das Originalrig mit violettem Hoodie ist erhalten.

Der aktuelle Gesprächscontroller bindet die Avatarwiedergabe an `playbackRequestRevision` und den tatsächlichen Audioauftrag. `speakCompleted` verlangt den vollständigen, noch aktuellen Antwortabschluss. Der Agent setzt fortlaufendes Zuhören nur nach ausdrücklichem Einschalten und vollständig erfolgreicher eigener Wiedergabe fort. Das ist ein Quellbefund, kein neu ausgeführter Mikrofon-/Audiotest.

Die sechs vorhandenen Werkstattmodelltypen mit acht Bindungen sind im aktuellen Host enthalten. Gegenüber dem isolierten Modell-Recovery schützt die aktuelle Quelle unter anderem positive Nenner, explizite erreichbare Uhrziele, den Zustand bei erneutem Antippen derselben Bruchteilung und die schmale Uhrbedienung. Eine erneute pauschale Übernahme der älteren Recovery-Dateien würde diese Korrekturen verlieren.

Die historischen PR520-Funktionen zur echten Uhr und zum Abweisen der Universaltafel sind im aktuellen `native_learning_activity.dart` und `lumo3d_launcher.dart` sichtbar. Sein fehlender Einzelworkflow war auf damalige Reparatur-/Basiszweige begrenzt. Ob dieselbe Ausführung in anderen heutigen Workflows läuft, wurde in diesem Inhaltsvergleich nicht neu geprüft.

## Grenzen

Dies ist eine Quelleninventur mit gezielter statischer Lektüre. Es wurde kein Flutter-, Android-, Godot- oder anderer Produktlauf gestartet. Frühere Testzahlen aus PR-Beschreibungen und Dokumenten wurden nicht als aktuelle Nachweise übernommen. Keine neue APK, Bildrate, Gesamtfreigabe, 3D-Baby-Funktion oder Gerätetauglichkeit wird behauptet. Die Branch-/PR-Suche war auf Baby Lumo, Lernwerkstatt/Workshop/Atelier und NextGen sowie die fünf genannten Quellen beschränkt; dies ist keine erneute Vollinventur aller Hostzweige.

Es wurden keine Hostdateien, Pins, Signierer oder laufenden APK-Bauten verändert. Dieser reine Belegzweig basiert auf dem bereits gesicherten nativen9616-Stand und ist kein Produktintegrationszweig.
