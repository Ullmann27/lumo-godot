extends Node3D
## Runtime of the forty Portal-Expedition stations (portal_event_plan.gd).
## Builds every station on the real 4 km PortalRoad, re-arms blockers, signs
## and routes per lap from the seeded plan, and records each trigger so QA can
## prove what a real drive actually crossed. Physics stays with the race
## controller: this node only reports outcomes; jumps are ordinary kickers.
const PLAN = preload("res://scripts/games/kart_portal/portal_event_plan.gd")
const ROAD = preload("res://scripts/games/kart_portal/portal_road.gd")
const ASTRO = preload("res://scripts/learning/weltraum/astronomy_appearance.gd")

const LANE_EDGE := 2.4
const OUTER_LATERAL := 4.6
const MAX_SWEEP_M := 85.0
const DRIFT_BEFORE_M := 25.0
const DRIFT_AFTER_M := 55.0
const DRIFT_SPEED := [1.6, 2.2, 2.8]
const MUSIC_PITCH := [1.0, 1.26, 1.5]
const ROUTE_LATERAL := {"safe": 0.0, "speed": -4.6, "expert": 4.6}
const ROUTE_BOOST := {"safe": 0.0, "speed": 0.9, "expert": 1.4}
const SPEED_POSTS := [-2.7, -6.3]
const EXPERT_POSTS := [3.2, 6.0]
const POST_RADIUS := 0.55

const TITLES := {
	"city_start": "Startbogen LUMO City", "city_turbo": "City-Turbo",
	"city_fountains": "Fontänenplatz", "city_traffic": "Lufttaxi-Verkehr",
	"city_crane": "Hafenkran-Abzweig", "city_rooftop": "Dachsprung",
	"dino_portal": "Dschungelportal", "dino_herd": "Basaltsäulen",
	"dino_rex": "Umgestürzte Tempelsäule", "dino_bridge": "Felsabbruch an der Brücke",
	"dino_volcano": "Lavageysire", "dino_waterfall": "Tempel-Abzweig",
	"ocean_portal": "Tauchportal", "ocean_coral": "Korallenbogen",
	"ocean_whale": "Windwal", "ocean_current": "Versunkene Säule",
	"ocean_wreck": "Wrack-Abzweig", "ocean_octopus": "Riffbank",
	"sky_portal": "Himmelsportal", "sky_islands": "Schwebeinseln",
	"sky_airship": "Luftschiff-Sprung", "sky_storm": "Windböen",
	"sky_rainbow": "Turm-Abzweig", "sky_fall": "Gleitflug",
	"crystal_portal": "Kristallportal", "crystal_notes": "Musikplatten",
	"crystal_tunnel": "Wechselnde Kristallsperren", "crystal_gravity": "Kristallschwerkraft",
	"crystal_golem": "Kristallwächter-Abzweig", "crystal_chain": "Kristallkette",
	"space_portal": "Orbitportal", "space_earth": "Erdblick",
	"space_asteroids": "Asteroiden", "space_saturn": "Saturn",
	"space_lens": "Gravitationslinse", "space_wormhole": "Sog (Schwarzes Loch)",
	"finale_portal": "Finalportal", "finale_platforms": "Schwebeplattformen",
	"finale_decision": "Drei Routen", "finale_jump": "Schlusssprung",
	"finale_finish": "Ziel",
}

## Physical jump stations: these join world.action.kickers, so the race
## controller (player and rival arcs) uses its normal ramp/flight physics.
const KICKERS := {
	"city_rooftop": {"length": 14.0, "height": 1.8, "gravity": 30.0, "lift": 2.0, "max": 6.0, "hero": false},
	"sky_airship": {"length": 16.0, "height": 2.2, "gravity": 24.0, "lift": 3.0, "max": 7.0, "hero": true},
	"sky_fall": {"length": 16.0, "height": 2.0, "gravity": 9.0, "lift": 4.0, "max": 8.0, "hero": true},
	"finale_jump": {"length": 18.0, "height": 2.6, "gravity": 16.0, "lift": 4.0, "max": 9.0, "hero": true},
}

## Lane blockers per hazard: only original project models. Stations without a
## matching high-quality model (T-Rex, herd, octopus, rope bridge) use an
## honest original prop and keep their missing figure listed as open.
## astro:rock = the existing Weltraum asteroid geometry (astronomy_appearance).
const BLOCKERS := {
	"city_fountains": "res://assets/kart/signature/kristallflut/fountain.glb",
	"city_traffic": "res://assets/kart/signature/wolkensturm/air_taxi.glb",
	"dino_herd": "res://assets/kart/signature/vulkanexpress/basalt_columns.glb",
	"dino_rex": "res://assets/kart/signature/kristallflut/ruin_column.glb",
	"dino_bridge": "res://assets/kart/signature/vulkanexpress/basalt_columns.glb",
	"dino_volcano": "res://assets/kart/signature/vulkanexpress/geyser_vent.glb",
	"ocean_current": "res://assets/kart/signature/kristallflut/ruin_column.glb",
	"ocean_octopus": "res://assets/kart/signature/kristallflut/coral.glb",
	"sky_storm": "res://assets/kart/signature/wolkensturm/wind_rotor.glb",
	"crystal_tunnel": "res://assets/kart/signature/vulkanexpress/crystal_cluster.glb",
	"space_asteroids": "astro:rock",
	"finale_platforms": "res://assets/kart/signature/wolkensturm/floating_platform.glb",
}

## Roadside dressing: label, path, distance, lateral, height, max span.
const DRESSING := [
	["Kran", "res://assets/creative/lumo_world/sonnenhafen/kit/crane.glb", 400.0, 15.0, 16.0, 12.0],
	["Vulkan", "res://assets/kart/scenery/landmarks/volcano_night.glb", 1010.0, -34.0, 24.0, 40.0],
	["Haengebrueckenturm", "res://assets/kart/signature/vulkanexpress/bridge_tower.glb", 880.0, 10.5, 12.0, 4.0],
	["Haengebrueckenturm2", "res://assets/kart/signature/vulkanexpress/bridge_tower.glb", 880.0, -10.5, 12.0, 4.0],
	["Schwebeinsel1", "res://assets/skypost/models/insel_1.glb", 1890.0, -30.0, 14.0, 30.0],
	["Schwebeinsel2", "res://assets/skypost/models/insel_2.glb", 1915.0, 28.0, 12.0, 26.0],
	["Schwebeinsel3", "res://assets/skypost/models/insel_3.glb", 1950.0, -26.0, 10.0, 22.0],
	["Felsinsel", "res://assets/kart/signature/wolkensturm/island_rock.glb", 2150.0, 26.0, 12.0, 20.0],
	["Himmelsturm", "res://assets/kart/signature/wolkensturm/sky_tower.glb", 2260.0, -24.0, 26.0, 18.0],
	["KristallSpitze1", "res://assets/kart/signature/kristallflut/crystal_spire.glb", 2460.0, 12.0, 9.0, 6.0],
	["KristallSpitze2", "res://assets/kart/signature/kristallflut/crystal_spire.glb", 2540.0, -12.0, 10.0, 6.0],
	["Kristallwaechter", "res://assets/kart/signature/vulkanexpress/crystal_cluster.glb", 2800.0, 16.0, 14.0, 14.0],
	["KristallKette1", "res://assets/kart/signature/vulkanexpress/crystal_cluster.glb", 2880.0, -14.0, 7.0, 9.0],
	["KristallKette2", "res://assets/kart/signature/kristallflut/crystal_spire.glb", 2905.0, 12.0, 8.0, 6.0],
	["KristallKette3", "res://assets/kart/signature/vulkanexpress/crystal_cluster.glb", 2930.0, -13.0, 8.0, 9.0],
	["Kristallschlucht", "res://assets/kart/scenery/landmarks/crystal_canyon.glb", 2700.0, 40.0, 26.0, 46.0],
	["Sternturm", "res://assets/kart/signature/wolkensturm/star_tower.glb", 3450.0, -22.0, 22.0, 14.0],
	["Finalhalle", "res://assets/kart/signature/wolkensturm/lobby_hall.glb", 3760.0, 30.0, 16.0, 30.0],
	["Holosaeule", "res://assets/kart/signature/wolkensturm/holo_pylon.glb", 3860.0, -10.0, 8.0, 3.0],
]
const DRESSING_LOW_COUNT := 10

const PORTALS := {
	"sky_portal": "res://assets/kart/production/tracks/candy_cloud/portal_entry",
	"crystal_portal": "res://assets/kart/production/tracks/crystal_canyon/portal_entry",
	"space_portal": "res://assets/kart/production/tracks/galaxy_ringway/portal_entry",
	"finale_portal": "res://assets/kart/production/tracks/zauberwald/portal_entry",
}
const PORTAL_CLEAR_WIDTH_M := 11.8

var lap_length := float(PLAN.LENGTH_METERS)
var low_profile := false
var race_seed := PLAN.TIME_TRIAL_SEED
var descriptor: Dictionary = {}
var _curve: Curve3D
var _plans := {}
var _done := {}
var _warned := {}
var _log: Array = []
var _hits := {}
var _warnings := {}
var _armed_lap := 0
var _blockers := {}
var _signs := {}
var _expert := {}
var _plates := {}
var _animated: Array = []
var _time := 0.0


static func build_for(curve: Curve3D, low: bool) -> Node3D:
	var node = load("res://scripts/games/kart_portal/portal_events.gd").new()
	node.build(curve, low)
	return node


static func title(id: String) -> String:
	return str(TITLES.get(id, id))


static func kickers() -> Array:
	var result: Array = []
	for index in PLAN.STATIONS.size():
		var id: String = PLAN.STATIONS[index][0]
		if not KICKERS.has(id):
			continue
		var spec: Dictionary = KICKERS[id]
		var take_off := float(index * 100)
		result.append({
			"start": take_off - float(spec.length), "take_off": take_off,
			"length": float(spec.length), "height": float(spec.height),
			"angle": atan2(float(spec.height), float(spec.length)),
			"flight_gravity": float(spec.gravity), "lift_bonus": float(spec.lift),
			"max_lift": float(spec.max), "hero_flight": bool(spec.hero),
			"portal_station": id, "landing_road_end": take_off + 80.0,
		})
	return result


func build(curve: Curve3D, low: bool) -> void:
	name = "PortalEreignisse"
	_curve = curve
	low_profile = low
	lap_length = curve.get_baked_length()
	var events := PLAN.events_for_lap(1, 0)
	for event in events:
		var id: String = event.id
		var d := float(event.at_m)
		match str(event.kind):
			"hazard":
				_build_hazard(id, d)
			"fork":
				_build_fork(id, d)
			"jump":
				_build_ramp(id, d)
			"boost":
				if id != "city_turbo":
					_build_lens(id, d)
			"music":
				_build_plates(id, d)
			"motion":
				_build_motion(id, d)
			"portal":
				if PORTALS.has(id):
					_build_portal(id, d)
			"scenery":
				_build_scenery(id, d)
	var count := DRESSING_LOW_COUNT if low else DRESSING.size()
	for index in count:
		var row: Array = DRESSING[index]
		var model := _attach(self, str(row[0]), str(row[1]), float(row[2]), float(row[3]))
		if model != null:
			_fit(model, float(row[4]), float(row[5]))
	configure(PLAN.schedule_descriptor(PLAN.TIME_TRIAL_SEED, true))


## Seed binding. Invalid descriptors fall back to the fixed time-trial run.
func configure(new_descriptor: Dictionary) -> void:
	var time_trial: bool = str(new_descriptor.get("mode", "")) == "time_trial"
	var parsed: Variant = PLAN.seed_from_descriptor(new_descriptor, time_trial)
	if parsed == null:
		new_descriptor = PLAN.schedule_descriptor(PLAN.TIME_TRIAL_SEED, true)
		parsed = PLAN.TIME_TRIAL_SEED
	descriptor = new_descriptor.duplicate()
	race_seed = int(parsed)
	_plans.clear()
	_done.clear()
	_warned.clear()
	_log.clear()
	_hits.clear()
	_warnings.clear()
	_armed_lap = 0
	arm_lap(1)


func plan_for_lap(lap: int) -> Array:
	if lap < 1 or lap > PLAN.LAP_COUNT:
		return []
	if not _plans.has(lap):
		var events := PLAN.events_for_lap(lap, race_seed)
		for event in events:
			event["title"] = title(str(event.id))
		_plans[lap] = events
	return _plans[lap]


## Shows exactly the blockers, signs and routes of this lap.
func arm_lap(lap: int) -> void:
	if lap < 1 or lap > PLAN.LAP_COUNT or lap == _armed_lap:
		return
	_armed_lap = lap
	for event in plan_for_lap(lap):
		var id: String = event.id
		if _blockers.has(id):
			var mask := int(event.blocked_lanes)
			_blockers[id][PLAN.LEFT_LANE].visible = (mask & PLAN.LEFT_LANE) != 0
			_blockers[id][PLAN.RIGHT_LANE].visible = (mask & PLAN.RIGHT_LANE) != 0
			_blockers[id][PLAN.LEFT_LANE].set_meta("armed_lap", lap)
			_blockers[id][PLAN.RIGHT_LANE].set_meta("armed_lap", lap)
		if _signs.has(id):
			var sign: Node3D = _signs[id]
			sign.visible = int(event.warning_at_m) >= 0 or str(event.kind) == "motion"
			var label := sign.get_node_or_null("Text") as Label3D
			if label != null:
				var both := int(event.blocked_lanes) == (PLAN.LEFT_LANE | PLAN.RIGHT_LANE)
				if str(event.kind) == "motion":
					label.text = "%s!\nZIEHT %s" % [title(id).to_upper(), "NACH LINKS" if _drift_sign(id, lap) < 0.0 else "NACH RECHTS"]
				else:
					label.text = "%s!\n%s" % [title(id).to_upper(), "NUR MITTE FREI" if both else "MITTE FREI"]
		if _expert.has(id):
			_expert[id].visible = (event.routes as Array).has("expert")
		if _plates.has(id):
			var target := _music_target(lap)
			for lane in 3:
				var plate: MeshInstance3D = _plates[id][lane]
				var material := plate.material_override as StandardMaterial3D
				material.emission_energy_multiplier = 2.4 if lane == target else 0.5


func armed_lap() -> int:
	return _armed_lap


static func lane_bit(lateral: float) -> int:
	if lateral < -LANE_EDGE:
		return PLAN.LEFT_LANE
	if lateral > LANE_EDGE:
		return PLAN.RIGHT_LANE
	return PLAN.SAFE_LANE


func safe_lateral() -> float:
	return 0.0


func lateral_for_route(route: String) -> float:
	return float(ROUTE_LATERAL.get(route, 0.0))


## Mask of the next hazard within 150 m ahead (for AI lane choice), else 0.
func blocked_lanes_at(global_distance: float) -> int:
	var lap := clampi(floori(global_distance / lap_length) + 1, 1, PLAN.LAP_COUNT)
	var local := global_distance - float(lap - 1) * lap_length
	for event in plan_for_lap(lap):
		var ahead := float(event.at_m) - local
		if ahead >= -3.0 and ahead <= 150.0 and int(event.blocked_lanes) != 0:
			return int(event.blocked_lanes)
	return 0


## Lateral drift (m/s) of wind, gravity well or black hole at a road distance.
## The safe middle lane stays reachable: drift is capped below normal steering.
func drift_at(global_distance: float) -> float:
	var lap := floori(global_distance / lap_length) + 1
	if lap < 1 or lap > PLAN.LAP_COUNT:
		return 0.0
	var local := global_distance - float(lap - 1) * lap_length
	for event in plan_for_lap(lap):
		if str(event.kind) != "motion":
			continue
		var at := float(event.at_m)
		if local >= at - DRIFT_BEFORE_M and local <= at + DRIFT_AFTER_M:
			return _drift_sign(str(event.id), lap) * float(DRIFT_SPEED[lap - 1])
	return 0.0


func _drift_sign(id: String, lap: int) -> float:
	var key := "%s|%d|%s|drift-%d" % [PLAN.RULES_REVISION, race_seed, id, lap]
	return -1.0 if (int(key.sha256_buffer()[0]) & 1) == 0 else 1.0


func _music_target(lap: int) -> int:
	var key := "%s|%d|crystal_notes|melody-%d" % [PLAN.RULES_REVISION, race_seed, lap]
	return int(key.sha256_buffer()[0]) % 3


## Forward drive step from the race controller. A respawn, reset or any jump
## larger than one physics sweep passes discontinuous=true and triggers nothing.
func step(before: float, after: float, lateral_before: float, lateral_after: float,
		discontinuous: bool = false, airborne: bool = false) -> Array:
	var results: Array = []
	if discontinuous or not is_finite(before) or not is_finite(after):
		return results
	if not is_finite(lateral_before) or not is_finite(lateral_after):
		return results
	var travel := after - before
	if travel <= 0.0 or travel > MAX_SWEEP_M:
		return results
	for lap_index in range(maxi(0, floori(before / lap_length)), floori(after / lap_length) + 1):
		var lap := lap_index + 1
		if lap > PLAN.LAP_COUNT:
			break
		var base := float(lap_index) * lap_length
		if after >= base:
			arm_lap(lap)
		for event in plan_for_lap(lap):
			var id: String = event.id
			var warning := int(event.warning_at_m)
			if warning >= 0:
				var w := base + float(warning)
				if before < w and after >= w and not _warned.has("%d:%s" % [lap, id]):
					_warned["%d:%s" % [lap, id]] = true
					_warnings[lap] = int(_warnings.get(lap, 0)) + 1
					var warn := {"kind": "warning", "id": id, "lap": lap, "at_m": warning,
						"global_m": w, "safe_lane": "Mitte", "blocked_lanes": int(event.blocked_lanes),
						"message": "Achtung %s – Mitte frei!" % title(id)}
					_log.append(warn)
					results.append(warn)
			var at := float(event.at_m)
			# The start line counts one metre after the lap line (karts start on it).
			var g := base + (1.0 if str(event.kind) == "start" else at)
			if before >= g or after < g:
				continue
			var key := "%d:%s" % [lap, id]
			if _done.has(key):
				continue
			var lateral := lerpf(lateral_before, lateral_after, (g - before) / travel)
			var result := _resolve(event, lateral, lap, airborne)
			result["global_m"] = g
			result["lateral"] = lateral
			_done[key] = true
			_log.append(result)
			results.append(result)
	return results


func _resolve(event: Dictionary, lateral: float, lap: int, airborne: bool) -> Dictionary:
	var id: String = event.id
	var kind := str(event.kind)
	var result := {"kind": kind, "id": id, "lap": lap, "at_m": int(event.at_m),
		"world": str(event.world), "title": title(id), "outcome": "seen",
		"boost": 0.0, "spin": 0.0, "message": "", "sound": "", "pitch": 1.0}
	match kind:
		"start":
			result.outcome = "start"
			result.message = "Runde %d · %s" % [lap, ["Klar", "Wetter", "Dämmerung"][lap - 1]]
		"finish":
			result.outcome = "finish"
			result.message = "Ziel der Runde %d" % lap
		"portal":
			result.outcome = "portal"
			result.message = "Portal: %s" % str(event.world).capitalize()
		"scenery":
			result.outcome = "seen"
			result.message = title(id)
		"boost":
			if absf(lateral) <= 3.2:
				result.outcome = "boost"
				# The city turbo pads already apply their own boost.
				result.boost = 0.0 if id == "city_turbo" else 1.1
				result.sound = "" if id == "city_turbo" else "boost"
				result.message = title(id) + "!"
			else:
				result.outcome = "missed"
		"hazard":
			var bit := lane_bit(lateral)
			if airborne:
				result.outcome = "dodged"
				result.message = "%s überflogen!" % title(id)
			elif (int(event.blocked_lanes) & bit) != 0:
				result.outcome = "hit"
				result.spin = 0.7
				result.sound = "collision"
				result.message = "%s erwischt! Mitte ist frei." % title(id)
				_hits[lap] = int(_hits.get(lap, 0)) + 1
			else:
				result.outcome = "dodged"
				result.message = "%s ausgewichen!" % title(id)
		"fork":
			var route := "safe"
			if lateral < -LANE_EDGE:
				route = "speed"
			elif lateral > LANE_EDGE and (event.routes as Array).has("expert"):
				route = "expert"
			var posts: Array = SPEED_POSTS if route == "speed" else (EXPERT_POSTS if route == "expert" else [])
			var clipped := false
			for post in posts:
				if absf(lateral - float(post)) < POST_RADIUS + 0.35:
					clipped = true
			result.outcome = "route:" + route
			result["clipped"] = clipped
			if clipped:
				result.spin = 0.45
				result.sound = "collision"
				result.message = "Pfosten gestreift – %s" % title(id)
			else:
				result.boost = float(ROUTE_BOOST[route])
				result.sound = "boost" if result.boost > 0.0 else ""
				result.message = "%s: %s" % [title(id), {"safe": "sichere Route", "speed": "Tempo-Route", "expert": "Profi-Route"}[route]]
		"jump":
			result.outcome = "jump"
			result.message = title(id) + "!"
		"music":
			var note := [PLAN.LEFT_LANE, PLAN.SAFE_LANE, PLAN.RIGHT_LANE].find(lane_bit(lateral))
			result.outcome = "note:%d" % note
			result.sound = "roulette_tick"
			result.pitch = float(MUSIC_PITCH[note])
			if note == _music_target(lap):
				result.boost = 0.8
				result.message = "Richtige Note! Turbo."
			else:
				result.message = "Musikplatte %d" % (note + 1)
		"motion":
			result.outcome = "drift"
			result.message = "%s zieht %s – gegenlenken!" % [title(id), "nach links" if _drift_sign(id, lap) < 0.0 else "nach rechts"]
	return result


func triggered_count(lap: int) -> int:
	var count := 0
	for entry in _log:
		if int(entry.lap) == lap and str(entry.kind) != "warning":
			count += 1
	return count


func triggered_ids(lap: int) -> PackedStringArray:
	var ids := PackedStringArray()
	for entry in _log:
		if int(entry.lap) == lap and str(entry.kind) != "warning":
			ids.append(str(entry.id))
	return ids


func event_log() -> Array:
	return _log


func warnings_shown(lap: int) -> int:
	return int(_warnings.get(lap, 0))


func hits(lap: int) -> int:
	return int(_hits.get(lap, 0))


## Animates the figures; the race passes animate=false while paused or with
## reduced motion, which keeps every pose frozen.
func advance(delta: float, animate: bool) -> void:
	if not animate or not is_finite(delta) or delta <= 0.0:
		return
	_time = fposmod(_time + minf(delta, 0.2), 600.0)
	for entry in _animated:
		var node: Node3D = entry[0]
		if not is_instance_valid(node) or not node.is_visible_in_tree():
			continue
		var base: Transform3D = entry[2]
		var phase := _time * float(entry[3]) + float(entry[4])
		match str(entry[1]):
			"bob":
				node.transform = base.translated_local(Vector3(0, 0.6 * sin(phase), 0))
			"stomp":
				node.transform = base.translated_local(Vector3(0, absf(sin(phase)) * 0.5, 0)).rotated_local(Vector3.RIGHT, 0.08 * sin(phase * 2.0))
			"swim":
				node.transform = base.translated_local(Vector3(6.0 * sin(phase), 1.5 * sin(phase * 2.0), 0)).rotated_local(Vector3.UP, 0.4 * cos(phase))
			"spin":
				node.transform = base.rotated_local(Vector3.UP, phase)
			"sway":
				node.transform = base.rotated_local(Vector3.FORWARD, 0.18 * sin(phase))
			"drift":
				node.transform = base.translated_local(Vector3(9.0 * sin(phase), 0, 0))


func pose(name_path: String) -> Transform3D:
	var node := get_node_or_null(name_path) as Node3D
	return node.transform if node != null else Transform3D.IDENTITY


# ------------------------------------------------------------------ Aufbau

func _placement(distance: float, lateral: float = 0.0) -> Transform3D:
	var d := fposmod(distance, lap_length)
	var center := _curve.sample_baked(d, true)
	var tangent := (_curve.sample_baked(fposmod(d + 0.5, lap_length), true) -
		_curve.sample_baked(fposmod(d - 0.5, lap_length), true)).normalized()
	var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
	var up := side.cross(tangent).normalized()
	return Transform3D(Basis(side, up, -tangent), center + side * lateral)


func _attach(parent: Node3D, label: String, path: String, distance: float, lateral: float) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("[PortalEvents] Fehlendes Originalmodell: " + path)
		return null
	var visual := scene.instantiate() as Node3D
	if visual == null:
		return null
	var marker := Node3D.new()
	marker.name = label
	marker.set_meta("model_path", path)
	marker.set_meta("road_metres", distance)
	marker.set_meta("road_lateral", lateral)
	marker.transform = _placement(distance, lateral)
	parent.add_child(marker)
	visual.name = "Originalmodell"
	marker.add_child(visual)
	return visual


static func _bounds(node: Node, transform: Transform3D) -> AABB:
	var here := transform
	if node is Node3D:
		here = transform * (node as Node3D).transform
	var result := AABB()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		result = here * (node as MeshInstance3D).mesh.get_aabb()
	for child in node.get_children():
		var addition := _bounds(child, here)
		if addition.has_volume():
			result = result.merge(addition) if result.has_volume() else addition
	return result


static func _fit(model: Node3D, height: float, span: float) -> void:
	var bounds := _bounds(model, Transform3D.IDENTITY)
	if not bounds.has_volume():
		return
	var factor := minf(height / bounds.size.y, span / maxf(bounds.size.x, bounds.size.z))
	var center := bounds.get_center()
	model.scale = Vector3.ONE * factor
	model.position = Vector3(-center.x, -bounds.position.y, -center.z) * factor
	model.get_parent().set_meta("width_m", bounds.size.x * factor)
	model.get_parent().set_meta("height_m", bounds.size.y * factor)


func _material(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


func _mesh(parent: Node3D, label: String, mesh: Mesh, at: Transform3D, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.transform = at
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if low_profile else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node


func _station(id: String, d: float) -> Node3D:
	var root := Node3D.new()
	root.name = id
	root.set_meta("road_metres", d)
	root.set_meta("title", title(id))
	add_child(root)
	return root


func _animate(node: Node3D, mode: String, rate: float, offset: float) -> void:
	_animated.append([node, mode, node.transform, rate, offset])


func _build_hazard(id: String, d: float) -> void:
	var root := _station(id, d)
	var lanes := {}
	for bit in [PLAN.LEFT_LANE, PLAN.RIGHT_LANE]:
		var lateral := -OUTER_LATERAL if bit == PLAN.LEFT_LANE else OUTER_LATERAL
		var holder := Node3D.new()
		holder.name = "Links" if bit == PLAN.LEFT_LANE else "Rechts"
		holder.transform = _placement(d, lateral)
		holder.set_meta("lane_bit", bit)
		root.add_child(holder)
		var source: String = BLOCKERS[id]
		if source == "astro:rock":
			var rock_material := StandardMaterial3D.new()
			rock_material.albedo_color = Color("#797778")
			rock_material.roughness = 1.0
			for i in 2:
				var rock := MeshInstance3D.new()
				rock.name = "Asteroid%d" % i
				rock.mesh = ASTRO._rock(1.3 + 0.4 * i, 24)
				rock.material_override = rock_material
				rock.position = Vector3(-0.6 + 1.2 * i, 1.6 + 1.1 * i, -1.0 + 2.0 * i)
				holder.add_child(rock)
				_animate(rock, "spin", 0.5 + 0.3 * i, float(i))
			holder.set_meta("model_path", "astronomy_appearance._rock")
		else:
			var scene := load(source) as PackedScene
			if scene != null:
				var model := scene.instantiate() as Node3D
				model.name = "Originalmodell"
				holder.add_child(model)
				_fit(model, 4.2 if id != "finale_platforms" else 3.0, 4.4)
				holder.set_meta("model_path", source)
				if id == "finale_platforms":
					model.position.y += 0.3
					_animate(holder, "bob", 1.3, 0.0)
				elif id == "sky_storm":
					_animate(model, "spin", 2.5, 0.0)
		# Red warning stripe on the blocked lane in the 22 m before the obstacle.
		lanes[bit] = holder
	_blockers[id] = lanes
	_build_sign(id, d - float(PLAN.MIN_WARNING_METERS))


func _build_sign(id: String, d: float) -> void:
	# Warning gantry: the original Windwerk signal gate spanning the road.
	var sign := Node3D.new()
	sign.name = id + "_Warnung"
	sign.transform = _placement(d, 0.0)
	sign.set_meta("road_metres", d)
	add_child(sign)
	var scene := load("res://assets/kart/production/windwerk/signal_gate.glb") as PackedScene
	if scene != null:
		var gate := scene.instantiate() as Node3D
		gate.name = "Originalmodell"
		sign.add_child(gate)
		# 22.4 m authored span -> 17 m, clear of the 14 m road.
		gate.scale = Vector3(17.0 / 22.38, 1.0, 1.0)
		sign.set_meta("model_path", "res://assets/kart/production/windwerk/signal_gate.glb")
	var text := Label3D.new()
	text.name = "Text"
	text.text = title(id).to_upper()
	text.font_size = 96
	text.pixel_size = 0.011
	text.outline_size = 22
	text.modulate = Color("ffd166")
	text.outline_modulate = Color("1a1a1a")
	text.position = Vector3(0, 7.9, 0.0)
	text.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.add_child(text)
	_signs[id] = sign


func _build_fork(id: String, d: float) -> void:
	var root := _station(id, d)
	for lateral in SPEED_POSTS:
		_pylon(root, "TempoPfosten%s" % lateral, d, float(lateral))
	_marking(root, "TempoStreifen", d - 15.0, -4.6, Vector2(2.8, 30.0), Color("24dfff"))
	var expert := Node3D.new()
	expert.name = "ProfiRoute"
	root.add_child(expert)
	for lateral in EXPERT_POSTS:
		_pylon(expert, "ProfiPfosten%s" % lateral, d, float(lateral))
	_marking(expert, "ProfiStreifen", d - 15.0, 4.6, Vector2(2.0, 30.0), Color("ffc954"))
	_expert[id] = expert


func _pylon(parent: Node3D, label: String, d: float, lateral: float) -> void:
	var model := _attach(parent, label, "res://assets/kart/signature/wolkensturm/holo_pylon.glb", d, lateral)
	if model != null:
		_fit(model, 3.2, 1.1)


## Flat emissive road marking, same construction as the existing City turbo pads.
func _marking(parent: Node3D, label: String, d: float, lateral: float, size: Vector2, color: Color) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	var at := _placement(d, lateral)
	at.origin += at.basis.y * 0.08
	var node := _mesh(parent, label, plane, at, _material(color, 0.62 if low_profile else 0.95))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _build_ramp(id: String, d: float) -> void:
	var root := _station(id, d)
	var spec: Dictionary = KICKERS[id]
	var length := float(spec.length)
	var height := float(spec.height)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 8
	var world_surface: Dictionary = ROAD.surface_for_chunk(int(d / ROAD.CHUNK_M))
	for row in range(rows + 1):
		var t := float(row) / float(rows)
		var at := _placement(d - length + length * t, 0.0)
		for lateral in [-ROAD.HALF_WIDTH, ROAD.HALF_WIDTH]:
			surface.set_normal(at.basis.y)
			if world_surface.is_empty():
				surface.set_uv(Vector2(float(lateral), t * length) / 4.0)
			else:
				surface.set_uv(Vector2(float(lateral), d - length + t * length))
				surface.set_uv2(Vector2(ROAD.HALF_WIDTH, float(world_surface.surface)))
			surface.add_vertex(at.origin + at.basis.x * float(lateral) + at.basis.y * (0.04 + height * t))
	for row in rows:
		var n := row * 2
		for index in [n, n + 2, n + 1, n + 1, n + 2, n + 3]:
			surface.add_index(index)
	# Same asphalt as PortalRoad; only the lip carries a light marking.
	# Outer worlds: the ramp carries the world's own signature road surface.
	var asphalt: Material
	if world_surface.is_empty():
		var plain := _material(Color("4a566d"))
		plain.roughness = 0.87
		asphalt = plain
	else:
		asphalt = ROAD._signature_material(world_surface)
	_mesh(root, "Schanze", surface.commit(), Transform3D.IDENTITY, asphalt)
	# Solid side cheeks so the ramp reads as a built wedge, not a floating sheet.
	var cheeks := SurfaceTool.new()
	cheeks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for row in rows:
			var a := _placement(d - length + length * float(row) / rows, 0.0)
			var b := _placement(d - length + length * float(row + 1) / rows, 0.0)
			var ha := 0.04 + height * float(row) / rows
			var hb := 0.04 + height * float(row + 1) / rows
			var edge_a: Vector3 = a.origin + a.basis.x * side * ROAD.HALF_WIDTH
			var edge_b: Vector3 = b.origin + b.basis.x * side * ROAD.HALF_WIDTH
			var quad := [edge_a, edge_b, edge_b + b.basis.y * hb, edge_a + a.basis.y * ha]
			for index in [0, 1, 2, 0, 2, 3]:
				cheeks.set_normal(a.basis.x * side)
				cheeks.add_vertex(quad[index])
		var lip_at := _placement(d, 0.0)
		var lip_edge: Vector3 = lip_at.origin + lip_at.basis.x * side * ROAD.HALF_WIDTH
		var lip_quad := [lip_edge, lip_edge - lip_at.basis.x * side * ROAD.HALF_WIDTH * 2.0,
			lip_edge - lip_at.basis.x * side * ROAD.HALF_WIDTH * 2.0 + lip_at.basis.y * (0.04 + height), lip_edge + lip_at.basis.y * (0.04 + height)]
		if side > 0.0:
			for index in [0, 1, 2, 0, 2, 3]:
				cheeks.set_normal(lip_at.basis.z)
				cheeks.add_vertex(lip_quad[index])
	var cheek_material := _material(Color("262a36"))
	cheek_material.metallic = 0.6
	cheek_material.roughness = 0.4
	cheek_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cheek_node := _mesh(root, "SchanzeFlanken", cheeks.commit(), Transform3D.IDENTITY, cheek_material)
	cheek_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lip := _placement(d, 0.0)
	var edge := _marking(root, "Absprungkante", d - 0.3, 0.0, Vector2(ROAD.HALF_WIDTH * 2.0, 0.6), Color("ffffff"))
	edge.position += lip.basis.y * height
	match id:
		"sky_airship":
			var airship := _attach(root, "Luftschiff", "res://assets/kart/parcours/landmarks/airship.glb", d + 30.0, -6.0)
			if airship != null:
				_fit(airship, 9.0, 26.0)
				airship.position.y += 12.0
				_animate(airship.get_parent(), "drift", 0.25, 0.0)


func _build_lens(id: String, d: float) -> void:
	var root := _station(id, d)
	_marking(root, "Linsenfeld", d, 0.0, Vector2(6.4, 8.0), Color("b388ff"))
	var ring := _attach(root, "Linsenring", "res://assets/kart/signature/kristallflut/tunnel_ring.glb", d, 0.0)
	if ring != null:
		ring.position.y = 5.2 + 1.2


func _build_plates(id: String, d: float) -> void:
	var root := _station(id, d)
	var colours := [Color("4dd0e1"), Color("ba68c8"), Color("ffd54f")]
	var plates: Array = []
	for lane in 3:
		var lateral: float = [-4.6, 0.0, 4.6][lane]
		plates.append(_marking(root, "Musikplatte%d" % (lane + 1), d, lateral, Vector2(4.0, 6.0), colours[lane]))
	for side in [-1.0, 1.0]:
		var spire := _attach(root, "Klangkristall%s" % ("L" if side < 0.0 else "R"), "res://assets/kart/signature/kristallflut/crystal_spire.glb", d, side * 11.0)
		if spire != null:
			_fit(spire, 7.0, 5.0)
	_plates[id] = plates


func _build_motion(id: String, d: float) -> void:
	var root := _station(id, d)
	if id == "crystal_gravity":
		for i in 4:
			var crystal := _attach(root, "Schwerkraftkristall%d" % i, "res://assets/kart/signature/kristallflut/crystal_spire.glb", d - DRIFT_BEFORE_M + 24.0 * i, (-1.0 if i % 2 == 0 else 1.0) * 11.0)
			if crystal != null:
				_fit(crystal, 8.0, 5.5)
				_animate(crystal.get_parent(), "bob", 1.2, float(i))
	# space_wormhole: the pull is playable; a high-quality black-hole visual is
	# still missing in the project and is reported open (no primitive stand-in).
	_build_sign(id, d - float(PLAN.MIN_WARNING_METERS))


func _build_portal(id: String, d: float) -> void:
	var base: String = PORTALS[id]
	var path: String = base + ("_lod1.glb" if low_profile else ".glb")
	var gate := _attach(self, id, path, d, 0.0)
	if gate != null:
		gate.scale.x = (ROAD.HALF_WIDTH * 2.0 + 1.0) / PORTAL_CLEAR_WIDTH_M
		gate.get_parent().set_meta("width_m", ROAD.HALF_WIDTH * 2.0 + 1.0)


func _build_scenery(id: String, d: float) -> void:
	var root := _station(id, d)
	var sun := Vector3(0.4, 0.6, 0.7).normalized()
	if id in ["space_earth", "space_saturn"]:
		# Planets belong to the orbit sky only; PortalWelten hides them elsewhere.
		root.set_meta("world_only", "space")
		root.set_meta("cull_radius", 2000.0)
	match id:
		"ocean_whale":
			var whale := _attach(root, "Wal", "res://assets/kart/production/windwerk/wind_whale.glb", d, 14.0)
			if whale != null:
				_fit(whale, 7.0, 22.0)
				whale.position.y += 9.0
				_animate(whale.get_parent(), "swim", 0.35, 0.0)
		"space_earth":
			var earth := MeshInstance3D.new()
			earth.name = "Erde"
			earth.mesh = ASTRO.planet(2, 26.0, sun)
			earth.transform = _placement(d, -70.0).translated_local(Vector3(0, 30.0, 0))
			root.add_child(earth)
		"space_saturn":
			var saturn := Node3D.new()
			saturn.name = "Saturn"
			saturn.transform = _placement(d, 80.0).translated_local(Vector3(0, 34.0, 0))
			root.add_child(saturn)
			var ball := MeshInstance3D.new()
			ball.name = "Kugel"
			ball.mesh = ASTRO.planet(5, 24.0, sun)
			saturn.add_child(ball)
			saturn.add_child(ASTRO.saturn_rings(24.0, sun))
			_animate(saturn, "spin", 0.05, 0.0)
		"crystal_chain", "sky_islands", "ocean_coral":
			pass
