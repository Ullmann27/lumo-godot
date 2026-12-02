# Sternenretter – bearbeitbare Quelle

Blender4.3.2, eigener Produktionspilot mit drei LODs. Die Quelle enthält die drei exportierbaren LOD-Wurzeln sowie die separate Vorschau-Bühne. Das Verzeichnis ist durch `.gdignore` vom Godot-Import ausgeschlossen.

Der reproduzierbare Builder liegt unter `tools/art/build_sternenretter_pilot.py`; die tatsächlich getesteten GLBs unter `assets/kart/prototypes/sternenretter/`. Die Speichen verwenden dieselbe geneigte Ebene wie der Lenkradkranz.

Neu erzeugen in einem eigenen Blender-Prozess:

```sh
blender -b --threads 4 --python tools/art/build_sternenretter_pilot.py -- --output /tmp/sternenretter
```

Der Stand ist keine Renn-/Chassis-/Android-Serienfreigabe. Der genaue Prüfumfang steht unter `docs/nextgen_refresh_20261129/STERNENRETTER_PILOT.md`.
