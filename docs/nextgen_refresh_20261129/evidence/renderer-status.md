# Render- und Prüfstatus – 29. November 2026

## Freigegebene Aussage

Der isolierte Import-/Materialadapter-Test besteht unter `4.6.3.stable.official.7d41c59c4`: **90 Prüfungen, 0 Fehler, 3 tatsächliche Quellassets**. Er prüft Shaderparameter und Ressourcenverhalten. Ein Headless-Lauf mit Dummy-Renderer bestätigt weder Shaderkompilation auf einer GPU noch sichtbare Bildqualität.

Der Test lief in einer kleinen temporären Kopie mit genau dem Materialadapter, dem Shader und dem Testskript. Dadurch wurden die großen Produktionsassets und das Hauptprojekt nicht versehentlich neu importiert. Die tatsächlichen Comet-/Glider-/Phantom-GLBs kamen unverändert aus dem geprüften Basiscommit; ihre Hashes stehen in `meshy-source-audit.json`.

Ausgeführter Prüfbefehl in dieser Sitzung:

```sh
/tmp/lumo-nextgen-godot-4.6.3/Godot_v4.6.3-stable_linux.x86_64 --headless --path /tmp/lumo-material-refresh-20261129 --script scripts/tests/kart_meshy_material_regression.gd -- --asset-dir=/tmp/lumo-material-refresh-20261129/assets
```

## Blockierter visueller Nachweis

Für die echte Godot-Aufnahme wurde ein eigenes isoliertes Xvfb-Display mit deaktiviertem TCP vorgesehen. Lokale Unix-Sockets waren in der ausführenden Umgebung nicht erlaubt; Xvfb konnte deshalb keinen verwendbaren X11-Transport anlegen. Die einmalige Anforderung `sandbox_permissions=require_escalated` wurde von der automatischen Freigabe abgewiesen: Sandbox-Eskalation ist in dieser Sitzung nicht zugelassen. Der Versuch wurde nicht über einen anderen Ausführungskanal umgangen.

Das Capture-Skript `scripts/tests/kart_meshy_material_capture.gd` verweigert im Headlessmodus die Aufnahme mit Exit 2. Es gibt **keine** erzeugten Godot-Vorher/Nachher-PNGs und keinen gültigen Godot-Renderbericht für diesen Kandidaten. Auch kein Android-/Fold7-Lauf ist Bestandteil dieses Teilnachweises.

## Ergänzende Originalansicht

`comet-original-blender-cpu.png` wurde in Blender 4.3.2 / Cycles CPU erzeugt. Gezeigt wird ausschließlich die unveränderte Comet-Außenhülle mit Originalmaterial, ohne das mechanische Chassis, Räder oder Fahrer. Die Modellkoordinaten wurden nicht für eine angebliche Ingame-Präsentation verändert. Das Bild ist ein Artprüfbild des Ausgangsassets; es prüft den neuen Godot-Shader nicht.

Der erste CPU-Versuch scheiterte, weil der Blender-Build keinen OpenImageDenoise-Support enthielt. Danach wurde Denoising deaktiviert; der zweite CPU-Render wurde gespeichert und visuell angesehen. Das kleine Bildrauschen gehört zu dieser Diagnose und ist keine Produktdarstellung.

## Produktionsaktivierung

Der Materialkandidat bleibt Draft. Bevor er die gemeinsame App erreicht, müssen gleiche Licht-/Kameravergleiche, tatsächliche Garage, eigene Lackfarben, LOD-Übergänge und Android-Mobile-Renderer geprüft werden. Der vorhandene gemeinsame Godot-Pin `76e9da9c572ddfdb050a7e5f7da3479cf8086515` wird durch diesen Nachweis nicht ersetzt.
