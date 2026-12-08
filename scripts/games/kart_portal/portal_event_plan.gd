extends RefCounted
## Pure, deterministic Portal-Expedition schedule. No scenes or collisions are
## instantiated here; consumers must turn the records into race gameplay.

const LENGTH_METERS := 4000
const LAP_COUNT := 3
const LEFT_LANE := 1
const SAFE_LANE := 2
const RIGHT_LANE := 4
const MIN_WARNING_METERS := 110
const WORLD_SPANS := [
	{"id": "city", "start_m": 0, "end_m": 600},
	{"id": "dino", "start_m": 600, "end_m": 1200},
	{"id": "ocean", "start_m": 1200, "end_m": 1800},
	{"id": "sky", "start_m": 1800, "end_m": 2400},
	{"id": "crystal", "start_m": 2400, "end_m": 3000},
	{"id": "space", "start_m": 3000, "end_m": 3600},
	{"id": "finale", "start_m": 3600, "end_m": 4000},
]
const LAP_THEMES := ["clear", "weather", "twilight"]
# One station per 100 m; finish is a closing marker, not a forty-first challenge.
# Entries contain a stable ID and role. Only "hazard" may block a lane.
const STATIONS := [
	["city_start", "start"], ["city_turbo", "boost"], ["city_fountains", "hazard"],
	["city_traffic", "hazard"], ["city_crane", "fork"], ["city_rooftop", "jump"],
	["dino_portal", "portal"], ["dino_herd", "hazard"], ["dino_rex", "hazard"],
	["dino_bridge", "hazard"], ["dino_volcano", "hazard"], ["dino_waterfall", "fork"],
	["ocean_portal", "portal"], ["ocean_coral", "scenery"], ["ocean_whale", "scenery"],
	["ocean_current", "hazard"], ["ocean_wreck", "fork"], ["ocean_octopus", "hazard"],
	["sky_portal", "portal"], ["sky_islands", "scenery"], ["sky_airship", "jump"],
	["sky_storm", "hazard"], ["sky_rainbow", "fork"], ["sky_fall", "jump"],
	["crystal_portal", "portal"], ["crystal_notes", "music"], ["crystal_tunnel", "hazard"],
	["crystal_gravity", "motion"], ["crystal_golem", "fork"], ["crystal_chain", "scenery"],
	["space_portal", "portal"], ["space_earth", "scenery"], ["space_asteroids", "hazard"],
	["space_saturn", "scenery"], ["space_lens", "boost"], ["space_wormhole", "motion"],
	["finale_portal", "portal"], ["finale_platforms", "hazard"], ["finale_decision", "fork"],
	["finale_jump", "jump"], ["finale_finish", "finish"],
]


static func world_at(distance_m: float) -> String:
	if not is_finite(distance_m) or distance_m < 0.0 or distance_m > LENGTH_METERS:
		return ""
	if distance_m == LENGTH_METERS:
		return "finale"
	for span in WORLD_SPANS:
		if distance_m >= span.start_m and distance_m < span.end_m:
			return span.id
	return ""


static func events_for_lap(lap: int, race_seed: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if lap < 1 or lap > LAP_COUNT:
		return events
	var stable_seed := posmod(race_seed, 1000003)
	for index in STATIONS.size():
		var at_m := index * 100
		var role: String = STATIONS[index][1]
		var side := posmod(stable_seed + index * 7919, 2)
		var blocked := 0
		if role == "hazard":
			if lap == 1:
				blocked = LEFT_LANE if side == 0 else RIGHT_LANE
			elif lap == 2:
				blocked = RIGHT_LANE if side == 0 else LEFT_LANE
			else:
				blocked = LEFT_LANE | RIGHT_LANE
		var routes: Array[String] = ["safe"]
		if role == "fork":
			routes.append("speed")
			if index == 38 or (lap > 1 and (lap + side) % 2 == 0):
				routes.append("expert")
		events.append({
			"id": STATIONS[index][0],
			"kind": role,
			"at_m": at_m,
			"world": world_at(at_m),
			"lap": lap,
			"theme": LAP_THEMES[lap - 1],
			"blocked_lanes": blocked,
			"warning_at_m": at_m - MIN_WARNING_METERS if blocked != 0 else -1,
			"routes": routes,
		})
	return events


## Checks schedule invariants only. Whether a route actually fits a kart,
## provides enough warning at measured speeds, or has physics awaits integration QA.
static func validate_lap(events: Array) -> PackedStringArray:
	var errors := PackedStringArray()
	if events.size() != STATIONS.size():
		errors.append("missing or extra stations")
	var seen := {}
	var lap := 0
	for index in mini(events.size(), STATIONS.size()):
		if not events[index] is Dictionary:
			errors.append("non-dictionary event at %d" % index)
			continue
		var event: Dictionary = events[index]
		if index == 0:
			var maybe_lap: Variant = event.get("lap")
			if maybe_lap is int:
				lap = maybe_lap
		var at_m := index * 100
		var role: String = STATIONS[index][1]
		var id: Variant = event.get("id")
		if not id is String or id != STATIONS[index][0] or seen.has(id):
			errors.append("invalid or duplicate station id at %d m" % at_m)
		elif id is String:
			seen[id] = true
		if not is_same(event.get("at_m"), at_m) or not is_same(event.get("world"), world_at(at_m)) or not is_same(event.get("kind"), role):
			errors.append("wrong station position, world, or kind at %d m" % at_m)
		if lap < 1 or lap > LAP_COUNT or not is_same(event.get("lap"), lap) or not is_same(event.get("theme"), LAP_THEMES[lap - 1]):
			errors.append("invalid lap preset at %d m" % at_m)
		var blocked: Variant = event.get("blocked_lanes")
		if not blocked is int or (blocked & ~(LEFT_LANE | RIGHT_LANE)) != 0:
			errors.append("safe lane blocked or invalid mask at %d m" % at_m)
		elif (role == "hazard") != (blocked != 0):
			errors.append("unexpected hazard mask at %d m" % at_m)
		var warning_m: Variant = event.get("warning_at_m")
		if not warning_m is int:
			errors.append("invalid warning at %d m" % at_m)
		elif (role == "hazard" and (warning_m < 0 or at_m - warning_m < MIN_WARNING_METERS)) or (role != "hazard" and warning_m != -1):
			errors.append("insufficient or spurious warning at %d m" % at_m)
		var routes: Variant = event.get("routes")
		if not routes is Array or routes.is_empty() or not is_same(routes[0], "safe"):
			errors.append("no safe route at %d m" % at_m)
		elif (role != "fork" and routes != ["safe"]) or (role == "fork" and routes != ["safe", "speed"] and routes != ["safe", "speed", "expert"]) or (index == 38 and routes.size() != 3):
			errors.append("invalid route set at %d m" % at_m)
	return errors
