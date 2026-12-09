# LUMO Weltraum: Toneinstellung darf den Start nicht abbrechen

Die echte Szene brach in Godot 4.6.3 beim Aufbau ab, wenn der Host
`soundEnabled` als Text oder Zahl statt als JSON-Bool lieferte.
Der Vergleich eines solchen Werts mit `false` löste einen Laufzeitfehler
aus; Filmsteuerung und Cockpit wurden dann nicht fertig aufgebaut.
Das belegt einen konkreten möglichen Ausfall, nicht die Ursache jedes
beobachteten leeren Android-Bildschirms.

Cockpit, Unterrichtsfilm und optionale Startvorschau verwenden jetzt
dieselbe ausdrückliche Auswertung. Fehlende Option behält den bisherigen
Normalwert; ausdrücklich stumme oder unbekannte Werte bleiben stumm.
Ein stummer Film bleibt abspielbar. Die globale Lautstärkeeinstellung wird
nicht verändert. Keine Stimmaufnahmen oder Videos hinzugefügt.

Godot 4.6.3: 36 neue Prüfungen (vorher vier reproduzierte
Aufbauabbrüche), 86 Audioprüfungen und 14 Prüfungen des echten
Szenenwegs Film/Atlas/Labor. Die Szene, Skripte und Tonassets stammen
vom geprüften Quellstand, die drei Filmdateien entsprechen den
Git-Blobs. Ein kleiner Test-Router liefert nur die Startoptionen,
wie sie später vom Android-Host kommen. Für den Vorschauplayer
nutzt der Test den vorhandenen Erdfilm statt eines neuen Startfilms.
Geprüft sind Playerstatus, Lautstärkewert und Übergang, nicht
Lautheit nach Gehör oder Grafik auf Android. Keine neue APK.
