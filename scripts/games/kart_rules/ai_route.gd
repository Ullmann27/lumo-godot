extends RefCounted
## KI-Pfade (Bot 3): Routenwahl an Abzweigungen, Ausweichen vor gemeldeten
## Hindernissen, Mindesttempo vor Sprüngen und Anti-Teleport-Begrenzung.
## Rein deterministisch aus Renn-Seed, Fahrerindex und Ereignis – kein
## gemeinsamer RNG-Zustand, damit niedrige Profile dieselben Entscheidungen
## treffen wie hohe.
const RACE_SEED = preload("res://scripts/games/kart_rules/race_seed.gd")
## Spurmitten der Portal-Fahrbahn (Bitmasken wie portal_event_plan.gd).
const LANE_BITS := {1: -4.2, 2: 0.0, 4: 4.2}
const DEFAULT_ROUTE_LANES := {"safe": 0.0, "speed": -4.2, "expert": 4.2}
const LOOKAHEAD_METERS := 130.0
const JUMP_MIN_SPEED := 15.0
const JUMP_APPROACH_METERS := 60.0
const MAX_LATERAL_SPEED := 4.5


## Routenwahl an einer Abzweigung. skill 0..1 (Schwierigkeit/Fahrer).
## Niedriges Können nimmt fast immer "safe"; "expert" nur bei hohem Können.
static func choose_route(event: Dictionary, racer: int, skill: float, race_seed: int) -> String:
	var routes: Array = event.get("routes", ["safe"])
	if routes.size() <= 1:
		return "safe"
	var roll := RACE_SEED.sub_seed(race_seed, "ai-routes|%s|%d|%d" % [str(event.get("id", "")), int(event.get("lap", 1)), racer]) % 1000
	var p := float(roll) / 1000.0
	if routes.has("expert") and skill >= 0.7 and p < 0.35 * skill:
		return "expert"
	if routes.has("speed") and p < 0.25 + 0.5 * skill:
		return "speed"
	return "safe"


static func route_lane(event: Dictionary, route: String) -> float:
	var lanes: Dictionary = event.get("route_lanes", DEFAULT_ROUTE_LANES)
	return float(lanes.get(route, 0.0))


## Ist die Spur (Lateralwert) von der Maske gesperrt?
static func lane_blocked(lateral: float, blocked_mask: int) -> bool:
	for bit in LANE_BITS:
		if (blocked_mask & int(bit)) != 0 and absf(lateral - float(LANE_BITS[bit])) < 2.1:
			return true
	return false


## Nächste freie Spur zur Wunschspur; die sichere Mittelspur ist nie gesperrt.
static func free_lane(desired: float, blocked_mask: int) -> float:
	if not lane_blocked(desired, blocked_mask):
		return desired
	var best := 0.0
	var best_cost := INF
	for bit in LANE_BITS:
		if (blocked_mask & int(bit)) != 0:
			continue
		var cost := absf(float(LANE_BITS[bit]) - desired)
		if cost < best_cost:
			best_cost = cost
			best = float(LANE_BITS[bit])
	return best


## Plan für einen KI-Fahrer an seiner Rundenposition. events = Ereignisse der
## aktuellen Runde (portal_event_plan.events_for_lap). Rückgabe:
## {"lane": Ziel-Lateral, "min_speed": Mindesttempo (Sprung), "route": String,
##  "event": id oder ""}
static func plan(events: Array, lap_distance: float, home_lane: float, racer: int, skill: float, race_seed: int) -> Dictionary:
	var result := {"lane": home_lane, "min_speed": 0.0, "route": "", "event": ""}
	var blocked := 0
	for event in events:
		var at := float(event.at_m)
		var ahead := at - lap_distance
		if ahead < -20.0 or ahead > LOOKAHEAD_METERS:
			continue
		var kind := str(event.get("kind", ""))
		if kind == "fork" and result.route.is_empty() and ahead > -10.0:
			result.route = choose_route(event, racer, skill, race_seed)
			result.lane = route_lane(event, result.route)
			result.event = str(event.id)
		elif kind == "jump" and ahead > 0.0 and ahead < JUMP_APPROACH_METERS:
			result.min_speed = maxf(result.min_speed, float(event.get("min_speed", JUMP_MIN_SPEED)))
			result.lane = float(event.get("jump_lane", 0.0))
			result.event = str(event.id)
		var mask := int(event.get("blocked_lanes", 0))
		if mask != 0:
			# Warnung ist ab warning_at_m sichtbar; die KI reagiert erst dann
			# (gleiche Information wie der Spieler, kein Vorwissen).
			var warn := float(event.get("warning_at_m", at - 110.0))
			if lap_distance >= warn and lap_distance <= at + 15.0:
				blocked |= mask
	result.lane = free_lane(float(result.lane), blocked)
	result["blocked"] = blocked
	return result


## Seitliche Bewegung begrenzt (kein Spur-Teleport).
static func steer_lane(current: float, target: float, delta: float) -> float:
	return move_toward(current, target, MAX_LATERAL_SPEED * delta)


## Fortschritt pro Tick höchstens Tempo * dt (plus kleine Toleranz).
static func clamp_progress(before: float, after: float, speed: float, delta: float) -> float:
	var cap := maxf(0.0, speed) * delta * 1.05 + 0.05
	return clampf(after, before - cap, before + cap)
