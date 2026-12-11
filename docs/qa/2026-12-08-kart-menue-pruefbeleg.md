# LUMO Kart: neues Hauptmenü, Arbeitsbündel 08.12.2026
Basis: Godot-Komponenten des Build 2134, GitLab 88341388, Commit
b004b1e10034ceff9371d441ef0797b5e5b010a4. SHA-256 der 2 Basisdateien und des
tatsächlich gestarteten kart_island.gd wurden gegen GitLab abgeglichen.
Die Prüf-Overlay-Umgebung verwendet vorhandene importierte Assets. Kein
Nachweis eines vollständigen neuen Checkouts oder APK-Baus.

Fertige Änderungen: eigenständige Bühne für das echte Kart, daneben auf
Fold- und Querformat oder darunter auf schmalen Displays die ausgewählte
Strecke. Großes Streckenbild öffnet die Streckenwahl; der goldene
Rennstart startet genau die angezeigte Strecke. Turnier, Abenteuer,
Wochenrennen, Garage, Einstellungen, Belohnungen, Sternenpfad und
Spielarten bleiben erreichbar. Kleine Displays zeigen knappe, aber
mindestens 48 dp erreichbare Bedienelemente. Der Start bleibt mindestens
64 dp, die wesentlichen Aktionen behalten Tastaturfokus und zugängliche
Beschriftung.

Lokale Prüfung: Godot 4.6.3, showcase-candidate-routes.log, 101/101
Prüfungen. 320×568, 390×844, Fold hoch/quer mit 2,25× Dichte, 640×320 mit
asymmetrischem Sicherheitsbereich, Desktop. Godot-Eingabeereignisse
öffnen Spielarten, Turnier, Streckenwahl, Garage und Belohnungen. Eine
neue Strecke (Bergwelt) wurde ausgewählt und über Start im echten
Rennmodus geladen. Der unveränderte Stand scheitert an allen sechs
neuen Hierarchieprüfungen, siehe showcase-baseline.log.
Portabler Patch: kart-hub-2134.patch; git apply --check und Rundlauf
gegen die Basis erfolgreich. Patch enthält nur zwei Menüdateien und
den neuen Test. Die anderen Reparaturen an Kart-Vorschau und Fahrer
gehören nicht zu diesem Patch.

Der Test unterstützt echte PNG-Aufnahmen mit einem Grafik-Display
über LUMO_KART_HUB_PHOTOS. Hier gibt es keinen nutzbaren Grafikserver:
Xvfb konnte wegen verweigertem lokalem Socket nicht starten. Deshalb
keine erfundenen Nachher-Bilder, kein GPU-/Android- oder Fold7-Nachweis.
