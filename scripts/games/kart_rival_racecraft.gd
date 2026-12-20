extends RefCounted
## Local, deterministic driving decisions. No place, player lead or race outcome
## enters the speed policy: rivals win by road awareness and their actual kart.
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
const PART_CATALOG = preload("res://scripts/games/kart_part_catalog.gd")
const LANES: Array[float] = [-3.4, -2.55, -1.7, -0.85, 0.0, 0.85, 1.7, 2.55, 3.4]
const STATIC_LOOK_AHEAD: float = 45.0
const STYLES: Array[Dictionary] = [
	{"id": "precise", "clearance": 1.85, "line": 0.65, "corner": 1.02},
	{"id": "attacker", "clearance": 1.65, "line": 0.85, "corner": 1.05},
	{"id": "patient", "clearance": 2.10, "line": 0.40, "corner": 0.93},
	{"id": "flow", "clearance": 1.80, "line": 0.95, "corner": 1.00},
	{"id": "defender", "clearance": 1.95, "line": 0.50, "corner": 0.97},
]
## Preferred apex, clearance and how far ahead to commit to an overtake.
## These belong to the driver, independently of grid order and engine parts.
const DRIVERS := {
	"apex_guest": {"line":0.93,"clearance":1.76,"preview":1.29,"bias":-0.18},
	"fox":      {"line":0.65,"clearance":1.85,"preview":1.00,"bias":0.00},
	"rabbit":   {"line":0.98,"clearance":1.72,"preview":1.13,"bias":0.22},
	"otter":    {"line":0.38,"clearance":2.09,"preview":1.08,"bias":-0.18},
	"frog":     {"line":0.56,"clearance":1.82,"preview":0.92,"bias":0.32},
	"badger":   {"line":0.47,"clearance":1.96,"preview":1.04,"bias":0.00},
	"cat":      {"line":0.92,"clearance":1.76,"preview":0.94,"bias":-0.25},
	"lion":     {"line":0.80,"clearance":1.65,"preview":1.02,"bias":0.35},
	"owl":      {"line":0.70,"clearance":2.05,"preview":1.22,"bias":0.05},
	"squirrel": {"line":0.84,"clearance":1.71,"preview":0.89,"bias":-0.34},
	"turtle":   {"line":0.28,"clearance":2.15,"preview":1.18,"bias":0.08}
}
static var _kart_factors: Dictionary = {}


static func style(index: int) -> Dictionary:
	return STYLES[posmod(index, STYLES.size())]


## Fahrfaktoren eines Rivalen: Grundwerte seines Karts plus seine Leistungsteile
## (kart_part_catalog.rival_parts, ab „Abenteuer“). index < 0: nur Grundwerte.
static func factors(kart_id: String, index: int = -1, difficulty: String = "") -> Dictionary:
	var key: String = "%s|%d|%s" % [kart_id, index, difficulty]
	if not _kart_factors.has(key):
		_kart_factors[key] = PART_CATALOG.apply(
			FLEET.multipliers(FLEET.base_stats(kart_id), FLEET.entry(kart_id).traits),
			PART_CATALOG.rival_parts(index, difficulty)
		)
	return _kart_factors[key]


## Turbo-Wirkung der Rivalen-Teile relativ zum Grundkart (ohne Teile genau 1,0):
## {"power": Faktor auf den Turbo-Aufschlag, "time": Faktor auf die Turbo-Dauer}.
static func part_boost(kart_id: String, index: int, difficulty: String) -> Dictionary:
	var base: Dictionary = factors(kart_id)
	var tuned: Dictionary = factors(kart_id, index, difficulty)
	return {
		"power": float(tuned.boost_power) / maxf(0.01, float(base.boost_power)),
		"time": float(tuned.boost_time) / maxf(0.01, float(base.boost_time)),
	}


static func cruise_speed(kart_id: String, rules: Dictionary, index: int = -1) -> float:
	return (
		POWERTRAIN.top_speed(factors(kart_id, index, str(rules.get("id", ""))), float(rules.speed))
		* float(rules.rival)
	)


## Signed horizontal curvature over several real road samples, in radians/m.
## The largest upcoming bend is used; a tight bend cannot hide behind an S turn.
static func curvature(world, road_distance: float) -> float:
	var previous: Vector3 = world.forward(road_distance)
	var previous_offset: float = 0.0
	var sharpest: float = 0.0
	for offset in [8.0, 20.0, 36.0]:
		var ahead: Vector3 = world.forward(road_distance + offset)
		var turn: float = (
			angle_difference(atan2(previous.x, previous.z), atan2(ahead.x, ahead.z))
			/ (offset - previous_offset)
		)
		if absf(turn) > absf(sharpest):
			sharpest = turn
		previous = ahead
		previous_offset = offset
	return sharpest


static func corner_speed(bend: float, difficulty: String, kart_id: String, index: int) -> float:
	if absf(bend) < 0.0001:
		return INF
	var grip: float = 19.5 if difficulty == "pro" else 12.5 if difficulty == "flott" else 8.0
	grip *= POWERTRAIN.DYNAMICS_SCALE
	grip *= float(factors(kart_id, index, difficulty).grip) * float(style(index).corner)
	return maxf(7.0, sqrt(grip / absf(bend)))


## Traffic entries are Vector3(forward metres, lateral metres, speed m/s).
## Obstacles have speed zero. Every racer, including the player, is evaluated
## by the same geometry. Cars on another stacked deck are filtered by caller.
static func choose_lane(
	current: float, preferred: float, traffic: PackedVector3Array, look_ahead: float, index: int, driver: String = ""
) -> float:
	var clearance: float = DRIVERS.get(driver, style(index)).clearance
	var best: float = clampf(preferred, -3.4, 3.4)
	var best_cost: float = _lane_cost(best, current, preferred, traffic, look_ahead, clearance)
	for candidate in LANES:
		var cost: float = _lane_cost(candidate, current, preferred, traffic, look_ahead, clearance)
		if cost < best_cost - 0.001:
			best = candidate
			best_cost = cost
	return best


static func _lane_cost(
	candidate: float,
	current: float,
	preferred: float,
	traffic: PackedVector3Array,
	look_ahead: float,
	clearance: float
) -> float:
	var cost: float = absf(candidate - preferred) * 0.26 + absf(candidate - current) * 0.12
	for obstacle in traffic:
		# Standing obstacles (slalom pylons, rocks, a parked kart) are planned for from
		# further away: a rival that reached a pylon on the rail side had no free lane left.
		var reach: float = maxf(look_ahead, STATIC_LOOK_AHEAD) if obstacle.z <= 0.1 else look_ahead
		if obstacle.x < -4.0 or obstacle.x > reach:
			continue
		# Account for the lane-change path, not just its final lane. A rival at
		# our shoulder cannot be crossed while targeting an apparently free lane.
		var lane_at_contact: float = lerpf(current, candidate, clampf(obstacle.x / 9.0, 0.0, 1.0))
		var separation: float = minf(
			absf(candidate - obstacle.y), absf(lane_at_contact - obstacle.y)
		)
		if separation < clearance:
			cost += (clearance - separation) * 22.0 / maxf(absf(obstacle.x), 2.0)
	return cost


static func traffic_speed(current: float, traffic: PackedVector3Array, desired: float) -> float:
	var limit: float = desired
	for obstacle in traffic:
		# A parked cone/pillar (speed 0) only blocks within the same 0.9 m contact radius
		# the child's kart uses (kart_island._track_events) plus 0.1 m. With 1.5 m a rival
		# squeezed between a slalom cone and the verge stopped for good (Volcano, 18.11.2026).
		# A parked obstacle already beside the nose (< 1.2 m ahead) cannot be avoided by
		# stopping either: braking to 0 there froze the rival for good.
		var parked: bool = obstacle.z < 0.1
		var reach: float = 1.0 if parked else 1.5
		if obstacle.x <= (1.2 if parked else 0.0) or absf(obstacle.y - current) >= reach:
			continue
		# Brake while the overtake is still taking shape. The cap permits a
		# smooth approach but reaches the lead car's speed at a two-metre gap.
		var closing: float = sqrt(2.0 * 8.0 * maxf(0.0, obstacle.x - 2.0))
		limit = minf(limit, maxf(0.0, obstacle.z) + closing)
	return limit


## Braking behind a stationary racer must not prevent an already chosen safe
## pass forever. Turn toward the free lane first, then creep through checked
## physical space; never add progress or displace the kart sideways directly.
static func manoeuvre_speed(
	current: float,
	target: float,
	traffic: PackedVector3Array,
	speed: float,
	direction: Vector2,
	delta: float
) -> float:
	if speed >= 2.0 or absf(target - current) < 0.6:
		return speed
	if direction.y * signf(target - current) < 0.75:
		return speed
	var step: Vector2 = direction * 2.0 * delta
	for obstacle in traffic:
		var separation := Vector2(obstacle.x, obstacle.y - current)
		# A kart already inside the safety margin may creep only if its
		# clearance improves. Otherwise the safety check traps it there.
		if (separation - step).length_squared() < minf(1.65 * 1.65, separation.length_squared()):
			return speed
	return 2.0


static func may_boost(
	bend: float,
	heading_error: float,
	current: float,
	traffic: PackedVector3Array,
	cruise: float,
	precision_ahead: bool,
	stunned: bool
) -> bool:
	if precision_ahead or stunned or absf(heading_error) > 0.30 or absf(bend) > 0.012:
		return false
	for obstacle in traffic:
		if obstacle.x > 0.0 and obstacle.x < cruise * 1.6 and absf(obstacle.y - current) < 1.8:
			return false
	return true


## A bump from another kart: the sideways push fades as the tyres catch it again.
static func apply_contact_push(rival: Node3D, delta: float) -> void:
	if not rival.has_meta(&"contact_push"):
		return
	var push: Vector3 = rival.get_meta(&"contact_push")
	rival.position += push * delta
	push *= exp(-14.0 * delta)
	if push.length() < 0.05:
		rival.remove_meta(&"contact_push")
	else:
		rival.set_meta(&"contact_push", push)
