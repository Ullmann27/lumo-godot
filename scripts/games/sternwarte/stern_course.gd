extends RefCounted
## Sternwarten-Gipfel – Bergstrecke im Abendlicht (Arbeitspaket LUMO-KART-B, 03.12.2026).
## Fahrautorität der Strecke: Mittellinie, Höhen, Breiten, Beläge, Schluchtsprung, Serpentinen,
## Sternenstollen (Tunnel), Gratweg (schwierige Abkürzung mit offener Kante), Kuppen und
## Turbofelder. Bild, Klang, Licht und Ereignisse: stern_environment.gd.
##
## Ablauf einer Runde (≈ 50 m/s, eine Stelle etwa alle 4–7 s):
##   0 s Talstation · 4 s weiter Linksbogen · 7 s Schluchtsprung über den Wildbach ·
##   12 s Almkurve · 15 s drei Serpentinen bergauf (eng, mit Steilkurve) · 20 s Sternenstollen
##   mit Turbo (schnell) · 24 s die Sternwarte liegt voraus · 26 s Gipfelkurve um den
##   Sternenkessel: außen breit und sicher, innen der schmale Gratweg ohne Geländer (kürzer und
##   mit Turbofeldern, ein Fahrfehler führt in den Kessel und kostet Zeit) · 32 s Gipfelkuppe ·
##   36 s lange Abfahrt mit Turbo und Talblick-Kuppe (schnell) · 43 s Hüttenkurve ·
##   46 s Wiesen-Schikane · 51 s Zielkurve und Zielgerade.
const ID: String = "sternwarte_2700"
const NAME: String = "Sternwarten-Gipfel"
const CATALOG_ENTRY: Dictionary = {
	"id": ID,
	"name": NAME,
	"tag": "BERGE · STERNE · GRATWEG · 2,7 KM",
	"color": Color("ffc86b"),
	"description":
	"Über die Schlucht, durch den Sternenstollen und hinauf zur großen Sternwarte am Gipfel.",
}
## Gemessene Rundenlänge (Curve3D.get_baked_length, Test prüft ±0,5 m).
const LENGTH: float = 2735.6
const BASE_WIDTH: float = 13.0
const START_HEIGHT: float = 20.0
const ENVIRONMENT: String = "res://scripts/games/sternwarte/stern_environment.gd"
## Eigene Klänge gibt es noch nicht: die Windinseln nutzen die vorhandene Wind-/Summ-Synthese.
const AUDIO_DIR: String = "wolkensturm"
const SEGMENTS: Array = [
	{"s": 140.0, "h": 20.0},
	{"turn": 45.0, "r": 130.0, "ramp": 25.0, "h": 22.0},
	{"s": 230.0, "h": 30.0},
	{"turn": 75.0, "r": 75.0, "ramp": 20.0, "h": 33.0},
	{"s": 80.0, "h": 36.0},
	{"turn": -55.0, "r": 60.0, "ramp": 20.0, "h": 40.0},
	{"turn": 70.0, "r": 55.0, "ramp": 20.0, "h": 44.0},
	{"turn": -55.0, "r": 60.0, "ramp": 20.0, "h": 48.0},
	{"s": 170.0, "h": 54.0},
	{"turn": 20.0, "r": 160.0, "ramp": 20.0, "h": 57.0},
	{"s": 50.0, "h": 58.0},
	{"turn": 150.0, "r": 85.0, "ramp": 25.0, "h": 58.0},
	{"s": 150.0, "h": 50.0},
	{"turn": -40.0, "r": 90.0, "ramp": 20.0, "h": 46.0},
	{"s": 260.0, "h": 32.0},
	{"turn": 60.0, "r": 80.0, "ramp": 20.0, "h": 28.0},
	{"s": 90.0, "h": 25.0},
	{"turn": -32.0, "r": 100.0, "ramp": 20.0, "h": 23.0},
	{"turn": 64.0, "r": 85.0, "ramp": 20.0, "h": 21.0},
	{"turn": -32.0, "r": 100.0, "ramp": 20.0, "h": 20.0},
	{"free": true, "h": 20.0},
	{"turn": 90.0, "r": 75.0, "ramp": 25.0, "h": 20.0},
	{"free": true, "h": 20.0},
]
const SECTIONS: Array[Dictionary] = [
	{"id": "talstation", "name": "Talstation", "start": 0.0, "end": 268.0},
	{"id": "schlucht", "name": "Schluchtsprung", "start": 268.0, "end": 498.0},
	{"id": "alm", "name": "Almkurve", "start": 498.0, "end": 696.0},
	{"id": "serpentinen", "name": "Serpentinen", "start": 696.0, "end": 940.0},
	{"id": "stollen", "name": "Sternenstollen", "start": 940.0, "end": 1112.0},
	{"id": "gipfel", "name": "Gipfelkurve und Gratweg", "start": 1112.0, "end": 1486.0},
	{"id": "kuppe", "name": "Gipfelkuppe", "start": 1486.0, "end": 1720.0},
	{"id": "abfahrt", "name": "Lange Abfahrt", "start": 1720.0, "end": 1982.0},
	{"id": "huette", "name": "Hüttenkurve", "start": 1982.0, "end": 2176.0},
	{"id": "schikane", "name": "Wiesen-Schikane", "start": 2176.0, "end": 2512.0},
	{"id": "ziel", "name": "Zielkurve und Ziel", "start": 2512.0, "end": LENGTH},
]
const WIDTH_KEYS: Array = [
	[0.0, 16.0],
	[100.0, 16.0],
	[160.0, 13.0],
	[1196.0, 13.0],
	[1236.0, 24.0],
	[1470.0, 24.0],
	[1504.0, 13.0],
	[2620.0, 13.0],
	[2680.0, 16.0],
	[2736.0, 16.0],
]
## Beläge (kart_signature_road.gdshader): 0 Asphalt, 1 Steinbrücke, 6 heller Stein.
const SURFACES: Array = [
	[0.0, 0],
	[334.0, 1],
	[398.0, 0],
	[1200.0, 6],
	[1500.0, 0],
]
const ROAD_LOOK: Dictionary = {
	"asphalt": Color("3b3d47"),
	"kerb_a": Color("f2a23a"),
	"kerb_b": Color("f6f1e4"),
	"accent": Color("ffd98a"),
	"accent_glow": 1.3,
}
## Gratweg: Felsgrat als Trennwand; links davon (innen) die schmale Spur am Kesselrand.
const SPLITS: Array = [
	{"id": "gratweg", "start": 1252.0, "end": 1462.0, "lateral": -5.0, "half": 1.0, "wedge": 9.0},
]
## Offene Kante des Gratwegs (kein Geländer zum Sternenkessel): kart_signature_world trägt sie
## nach dem Bau der Rennelemente in world.action.edges ein (Sturz und Rücksetzer wie überall).
const OPEN_EDGES: Array = [
	{"start": 1262.0, "end": 1452.0, "side": -1.0, "signature": "gratweg"},
]
const TUNNELS: Array = [
	{"id": "sternenstollen", "start": 962.0, "end": 1098.0, "ceiling": 9.0},
]
const GORGE_KICKER: Vector2 = Vector2(318.0, 330.0)
## Der Wildbach fließt unter der Steinbrücke hindurch (Gelände dort abgesenkt).
const GORGE: Vector2 = Vector2(338.0, 394.0)
## Hier beginnt die Gipfelkurve; die Sternwarte steht in Verlängerung der Anfahrt.
const SUMMIT: Vector2 = Vector2(1236.0, 1484.0)
const GRAT_LANE: float = -9.0
const METEOR_CALL: float = 1110.0
## Bildstellen für Rennbilder (kart_signature_race_regression --shots).
const SHOT_MARKS: Array = [300.0, 800.0, 1040.0, 1190.0, 1330.0, 1540.0, 1900.0, 2300.0]
const THRILL_SPECS: Array = [
	{
		"kind": "bank",
		"id": "serpentine",
		"at": 816.0,
		"length": 80.0,
		"window": 12.0,
		"name": "Serpentinen-Steilkurve",
	},
	{"kind": "turbo", "id": "stollenturbo", "at": 990.0, "name": "Stollen-Turbo"},
	{"kind": "crest", "id": "gipfelkuppe", "at": 1512.0, "name": "Gipfelkuppe"},
	{"kind": "crest", "id": "talblick", "at": 1860.0, "name": "Talblick-Kuppe", "hero": true},
]
const AMBIENCE: Array = [
	{"kind": "wind", "metres": 360.0, "side": 0.0, "radius": 170.0, "db": -24.0},
	{"kind": "wind", "metres": 820.0, "side": 30.0, "radius": 180.0, "db": -26.0},
	{"kind": "hum", "metres": 1030.0, "side": 0.0, "radius": 120.0, "db": -24.0},
	{"kind": "wind", "metres": 1360.0, "side": -40.0, "radius": 200.0, "db": -21.0},
	{"kind": "hum", "metres": 1300.0, "side": 110.0, "radius": 150.0, "db": -27.0},
	{"kind": "wind", "metres": 1880.0, "side": 30.0, "radius": 190.0, "db": -25.0},
]


static func definition() -> Dictionary:
	var names: Array[String] = []
	for section in SECTIONS:
		names.append(str(section.name))
	return {
		"id": ID,
		"name": NAME,
		"subtitle": "Bergstrecke im Abendlicht · 2,7 Kilometer",
		"accent": Color("ffc86b"),
		"asphalt": Color("3b3d47"),
		"sky": Color("3a4f9a"),
		"horizon": Color("ffc59a"),
		"fog": Color("c9b9d6"),
		"sun": Color("ffe2b8"),
		"ground": Color("6f9a5a"),
		"seed": 27001203,
		"points": PackedVector3Array(),
		"length_m": LENGTH,
		"road_width_m": BASE_WIDTH,
		"section_names": names,
	}


static func action_plan(_world: Node3D) -> Dictionary:
	var result: Dictionary = {"pads": [], "gates": [], "kickers": [], "dives": [], "edges": []}
	# Schluchtsprung: über den Wildbach; darunter trägt die Steinbrücke die Fahrbahn weiter,
	# jedes Tempo landet sicher.
	(
		result
		. kickers
		. append(
			{
				"start": GORGE_KICKER.x,
				"take_off": GORGE_KICKER.y,
				"length": GORGE_KICKER.y - GORGE_KICKER.x,
				"height": 2.2,
				"angle": atan2(2.2, GORGE_KICKER.y - GORGE_KICKER.x),
				"flight_gravity": 14.0,
				"lift_bonus": 5.0,
				"max_lift": 11.0,
				"hero_flight": true,
				"landing_road_end": 470.0,
				"signature": "schluchtsprung",
			}
		)
	)
	for pad in [[208.0, 2.6], [560.0, -2.6], [650.0, 2.6]]:
		result.pads.append({"start": pad[0], "end": pad[0] + 6.0, "lateral": pad[1]})
	# Gratweg: drei Turbofelder auf der schmalen Spur am Kesselrand.
	for start in [1296.0, 1346.0, 1396.0]:
		result.pads.append({"start": start, "end": start + 6.0, "lateral": GRAT_LANE})
	# Lange Abfahrt und Zielgerade.
	for pad in [[1750.0, -2.4], [1790.0, 2.4], [2470.0, 0.0], [2660.0, -2.4]]:
		result.pads.append({"start": pad[0], "end": pad[0] + 6.0, "lateral": pad[1]})
	return result


static func item_hazards() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"start": GORGE_KICKER.x - 50.0, "end": 474.0, "kind": "stern_schlucht"},
	]
	for split in SPLITS:
		result.append(
			{
				"start": float(split.start) - 40.0,
				"end": float(split.end) + 20.0,
				"kind": "stern_" + str(split.id)
			}
		)
	for tunnel in TUNNELS:
		result.append(
			{
				"start": float(tunnel.start) - 20.0,
				"end": float(tunnel.end) + 10.0,
				"kind": "stern_" + str(tunnel.id)
			}
		)
	return result

## The scenic road passes the lake lookout. Ease into its posted pace on
## approach; the separate, unguarded ridge has no lookout traffic.
static func lookout_speed(track: String, distance: float, lateral: float, target: float) -> float:
	if track != ID or lateral <= float(SPLITS[0].lateral):
		return target
	var d := fposmod(distance, LENGTH)
	var weight := smoothstep(1225.0, 1260.0, d) * (1.0 - smoothstep(1440.0, 1470.0, d))
	return lerpf(target, minf(target, 35.0), weight)
