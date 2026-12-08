extends SceneTree
## Bot-4-Abnahme: Inventar aller Strecken (inkl. Varianten-Felder), Fahrzeuge,
## Modi und Schwierigkeiten. Der Runner vergleicht es mit dem Basis-Inventar:
## jede fehlende ID ist ein Befund (nichts ausblenden, damit Tests grün werden).
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")


func _initialize() -> void:
	var tracks: Array = []
	for t in CATALOG.TRACKS:
		var row := {"id": str(t.get("id", ""))}
		for key in t.keys():
			if str(key).findn("variant") >= 0 or str(key) in ["hidden", "visible", "release", "unlock"]:
				row[str(key)] = t[key]
		tracks.append(row)
	var inv := {"tracks": tracks,
		"karts": FLEET.KARTS.map(func(k): return str(k.id)),
		"modes": CATALOG.MODES.map(func(m): return str(m.id)),
		"difficulties": CATALOG.DIFFICULTIES.map(func(d): return str(d.id))}
	print("[KartInventar] ", JSON.stringify(inv))
	quit(0)
