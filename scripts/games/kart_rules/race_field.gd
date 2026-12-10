extends RefCounted
## Fahrerfeld je Leistungsprofil (Bot 3). Bis zu zwölf Fahrer; niedrige
## Profile fahren dasselbe Rennen (gleiche Strecke, Runden, Gates, Seed) mit
## weniger KI-Fahrern. "classic" ist das bisherige Regelwerk (6 Fahrer, 2 Runden)
## und bleibt Standard im normalen Menü, bis Heinz die Umstellung freigibt.
const MAX_DRIVERS := 12
const CLASSIC_DRIVERS := 6
const PROFILE_DRIVERS := {"low": 6, "medium": 8, "high": 12, "ultra": 12}
const GRID_ROW_METERS := 3.0
const GRID_FIRST_METERS := -4.0


static func driver_count(rules: String, profile: String, mode: String) -> int:
	if mode in ["time_trial", "training"]:
		return 1
	# Cup standings (cup_points, CUP_POINTS) cover exactly six drivers. The
	# Portal-Expedition round inside a cup therefore keeps the classic field.
	if mode in ["arena", "cup"] or rules != "grand_prix":
		return CLASSIC_DRIVERS
	return clampi(int(PROFILE_DRIVERS.get(profile, CLASSIC_DRIVERS)), 2, MAX_DRIVERS)


static func rival_count(rules: String, profile: String, mode: String) -> int:
	return driver_count(rules, profile, mode) - 1


## Startaufstellung der KI hinter dem Spieler: versetzt in drei Spuren, kein
## Startplatz außerhalb der befahrbaren Breite. Gleich für alle Profile (die
## ersten N Plätze), damit ein Rennen mit 6 Fahrern ein Präfix des 12er-Felds ist.
static func grid(rivals: int, road_width: float) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	var lane_span: float = clampf(road_width * 0.5 - 2.2, 1.6, 3.6)
	var lanes: Array[float] = [-lane_span, 0.0, lane_span]
	for i in clampi(rivals, 0, MAX_DRIVERS - 1):
		slots.append({
			"distance": GRID_FIRST_METERS - GRID_ROW_METERS * float(i),
			"lane": lanes[i % 3] + (0.35 if (i / 3) % 2 == 1 else -0.35) * signf(lanes[i % 3]),
		})
	return slots


## Eigene Ideallinie pro KI-Fahrer innerhalb der Fahrbahn (statt -2.8 + i*1.35,
## das ab dem sechsten Fahrer neben die Straße zeigen würde).
static func home_lane(index: int, rivals: int, road_width: float) -> float:
	var span: float = clampf(road_width * 0.5 - 1.8, 1.2, 3.4)
	if rivals <= 1:
		return 0.0
	var slot: int = index % mini(rivals, 6)
	return lerpf(-span, span, float(slot) / float(mini(rivals, 6) - 1))
