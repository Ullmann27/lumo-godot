extends RefCounted
## LUMO-Passage des Sternwarten-Gipfels (reine Daten, gelesen von kart_passage_specs.gd).
## Gratweg als "flow" mit Bögen: Rivalen wählen die Öffnung, die ihnen näher ist (links der
## schmale Gratweg am Sternenkessel, rechts die breite Gipfelstraße). Der Felsgrat steht bei
## quer −5,0 m: narrow_width = halbe Breite 12,0 − 0,5 − 5,0.
const SPECS: Array = [
	{
		"kind": "flow",
		"id": "gratweg",
		"name": "Gratweg",
		"theme": "signature",
		"zone_start": 1236.0,
		"zone_end": 1466.0,
		"narrow_width": 6.5,
		"arches":
		[
			[1240.0, -1.0],
			[1262.0, -1.0],
			[1284.0, -1.0],
			[1306.0, -1.0],
			[1328.0, -1.0],
			[1350.0, -1.0],
			[1372.0, -1.0],
			[1394.0, -1.0],
			[1416.0, -1.0],
			[1438.0, -1.0],
			[1458.0, -1.0]
		],
		"sign": "GRATWEG\nLinks schmal ohne Geländer – rechts breit",
		"approach_text":
		"Die Gipfelkurve! Links der schmale Gratweg mit Turbo, aber ohne Geländer – rechts breit und sicher.",
	},
]
