extends RefCounted
const FORK = preload("res://scripts/games/kart_fork.gd")
## Shared deterministic rules for the two reference circuits. Presentation and
## race contact query these same states; graphics quality never changes a cue.

const META: StringName = &"reference_course"
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const MAX_SPATIAL_STEP_M: float = 1.8
const MAX_SIMULATION_STEP: float = 1.0 / 60.0
const CONTACT_RADIUS: float = 0.85


static func data(world: Variant) -> Dictionary:
	return world.get_meta(META, {}) if is_instance_valid(world) else {}


static func applies(world: Variant) -> bool:
	return not data(world).is_empty()


static func reference_speed(factors: Dictionary) -> float:
	return POWERTRAIN.top_speed(factors, POWERTRAIN.race_pace())


## The speed multiplier acts on the real drivetrain target. The full-speed
## interval is long enough to settle, then an authored braking runout returns
## the same kart to its ordinary top speed before the next tight corner.
static func speed_factor(world: Variant, distance: float) -> float:
	var zone: Dictionary = data(world).get("speed_zone", {})
	if zone.is_empty():
		return 1.0
	var d: float = fposmod(distance, float(world.length))
	var start: float = float(zone.start)
	var full: float = float(zone.full_start)
	var end: float = float(zone.get("runout_start", zone.get("full_end", zone.end)))
	var runout: float = float(zone.get("runout_end", zone.end))
	var factor: float = float(zone.get("factor", 5.0))
	if d < start or d >= runout:
		return 1.0
	if d < full:
		return lerpf(1.0, factor, smoothstep(start, full, d))
	if d <= end:
		return factor
	return lerpf(factor, 1.0, smoothstep(end, runout, d))


static func speed_target(world: Variant, distance: float, factors: Dictionary, fallback: float) -> float:
	var factor: float = speed_factor(world, distance)
	# Items cannot make a purported x5 measurement into x7.1. Their timer keeps
	# running and their effects resume after the bounded reference section.
	return reference_speed(factors) * factor if factor > 1.00001 else fallback


static func simulation_step(maximum_speed: float) -> float:
	return minf(MAX_SIMULATION_STEP, MAX_SPATIAL_STEP_M / maxf(1.0, maximum_speed))


static func water_state(zone: Dictionary, seconds: float, lane_index: int) -> Dictionary:
	if zone.is_empty():
		return {"phase": "clear", "active": false, "warn": false, "wet": false}
	var cycle: float = maxf(1.0, float(zone.get("cycle", 8.4)))
	var phase: float = fposmod(seconds + float(lane_index) * cycle / 3.0, cycle)
	var warning: float = float(zone.get("warn_s", 1.6))
	var active: float = minf(float(zone.get("active_s", 1.8)), cycle / 3.0 - 0.12)
	var recovery: float = float(zone.get("recover_s", 1.4))
	var name: String = "clear"
	if phase < warning:
		name = "warning"
	elif phase < warning + active:
		name = "active"
	elif phase < warning + active + recovery:
		name = "recovery"
	return {"phase": name, "active": name == "active", "warn": name == "warning",
		"wet": name in ["active", "recovery"], "local_time": phase}


static func water_lane(world: Variant, distance: float, lateral: float) -> int:
	var half: float = float(world.road_width_at(distance)) * 0.5
	return clampi(floori((lateral + half) / maxf(0.01, half * 2.0 / 3.0)), 0, 2)


static func water_grip(world: Variant, distance: float, lateral: float, seconds: float) -> float:
	# The waterfall's visibly wet inner strip has the same persistent grip
	# rule for every actor; moving jets add their temporary wet lane below.
	var result: float = 1.0
	for tunnel: Dictionary in data(world).get("tunnels", []):
		if str(tunnel.get("kind", "")) == "waterfall" and distance >= float(tunnel.start) and distance <= float(tunnel.end) and lateral < 1.0:
			result = 0.78
	var zone: Dictionary = data(world).get("water_window", {})
	if zone.is_empty() or distance < float(zone.start) or distance > float(zone.end):
		return result
	var state: Dictionary = water_state(zone, seconds, water_lane(world, distance, lateral))
	return minf(result, 0.74) if bool(state.wet) else result


## Shared splitter envelope, also used by the visible mesh.
static func divider_half_width(world: Variant, distance: float) -> float:
	var fork: Dictionary = data(world).get("fork", {})
	var edges: Vector2 = COURSES.fork_island(fork, distance)
	return (edges.y - edges.x) * 0.5


## Tunnel/camera collision follows the same road frame and half-ellipse as
## the authored shell. Ground motion is already substepped to <=1.8m.
static func constrain_motion(world: Variant, from: Vector3, desired: Vector3,
		radius: float = CONTACT_RADIUS, height: float = 2.0, splitters: bool = true, hint: float = -1.0) -> Dictionary:
	var start: Dictionary = world.sample_road(from, hint)
	var road: Dictionary = world.sample_road(desired, float(start.distance))
	var d: float = float(road.distance)
	var basis: Basis = road.basis
	var position: Vector3 = desired
	var normal: Vector3 = Vector3.ZERO
	var kind: String = ""
	if splitters:
		if world.track_id == "tiefenrausch" and world.get_meta("crane_lift", 0.0) < 1.0:
			var hall: float = data(world).segment_ends[4]
			if absf(d - hall - 78.0) < 2.6 and absf(road.lateral + 4.7) < 2.6:
				var bound := -7.3 if start.lateral < -4.7 else -2.1
				var correction: float = bound - road.lateral
				return {"position": position + basis.x * correction, "normal": basis.x * signf(correction), "collided": true, "kind": "crane"}
		var fork_hit := FORK.constrain(world, start, road, radius)
		if not fork_hit.is_empty():
			return {"position": position + fork_hit.shift, "normal": fork_hit.normal, "collided": true, "kind": "branch"}
		if FORK.outside(world, d, road.lateral):
			return {"position": position, "normal": normal, "collided": false, "kind": ""}
		var fork: Dictionary = data(world).get("fork", {})
		var edges: Vector2 = COURSES.fork_island(fork, d)
		var previous_edges: Vector2 = COURSES.fork_island(fork, float(start.distance))
		var lateral: float = float(road.lateral)
		var old_lateral: float = float(start.lateral)
		var old_mid: float = (previous_edges.x + previous_edges.y) * 0.5
		var side: float = -1.0 if old_lateral < old_mid else 1.0
		var boundary: float = edges.x - radius if side < 0.0 else edges.y + radius
		var crossed: bool = lateral > boundary if side < 0.0 else lateral < boundary
		if edges.y - edges.x > 0.04 and crossed:
			position += basis.x * (boundary - lateral)
			normal = basis.x * side
			kind = "harbor_island"
	for tunnel: Dictionary in data(world).get("tunnels", []):
		if d < float(tunnel.start) or d > float(tunnel.end):
			continue
		var centre: Vector3 = world.position_at(d)
		var local: Vector3 = basis.inverse() * (position - centre)
		var half: float = float(world.road_width_at(d)) * 0.5 + 2.5 - radius
		var ceiling: float = float(tunnel.height) - height
		var q := Vector2(local.x / half, maxf(0.0, local.y) / maxf(1.0, ceiling))
		if q.length_squared() > 1.0:
			q = q.normalized()
			var clamped := Vector3(q.x * half, q.y * ceiling, local.z)
			normal = (basis * (clamped - local)).normalized()
			position = centre + basis * clamped
			kind = "tunnel"
		break
	return {"position": position, "normal": normal, "collided": normal.length_squared() > 0.01, "kind": kind}


static func camera_position(world: Variant, anchor: Vector3, desired: Vector3, hint: float = -1.0) -> Vector3:
	# A camera can be many metres behind the racer. Sweep from the focus to
	# the desired position; stopping at the first shell keeps it inside.
	var start: Dictionary = world.sample_road(anchor, hint)
	var local: float = float(start.distance)
	var span: float = anchor.distance_to(desired) + 4.0
	var nearby: bool = false
	for tunnel: Dictionary in data(world).get("tunnels", []):
		if local >= float(tunnel.start) - span and local <= float(tunnel.end) + span:
			nearby = true
			break
	if not nearby:
		return desired
	var steps: int = maxi(1, ceili(span / 1.2))
	var previous: Vector3 = anchor
	for index in range(1, steps + 1):
		var next: Vector3 = anchor.lerp(desired, float(index) / float(steps))
		var constrained: Dictionary = constrain_motion(world, previous, next, 0.3, 0.3, false, local)
		if bool(constrained.collided):
			return constrained.position
		previous = next
	return desired


static func shark_state(zone: Dictionary, seconds: float) -> Dictionary:
	if zone.is_empty():
		return {"phase": "rest", "active": false, "rise": 0.0, "jaw": 0.0}
	var prepare: float = float(zone.get("prepare_s", 2.0))
	var warning: float = float(zone.get("warn_s", 1.5))
	var attack: float = float(zone.get("active_s", 1.15))
	var recovery: float = float(zone.get("recover_s", 2.5))
	var cycle: float = maxf(prepare + warning + attack + recovery, float(zone.get("cycle", 9.0)))
	var phase: float = fposmod(seconds, cycle)
	var name: String = "rest"
	var rise: float = 0.0
	var jaw: float = 0.0
	if phase < prepare:
		name = "prepare"
	elif phase < prepare + warning:
		name = "warning"
		jaw = 0.25 * (phase - prepare) / warning
	elif phase < prepare + warning + attack:
		name = "active"
		var u: float = (phase - prepare - warning) / attack
		rise = sin(PI * u)
		jaw = 0.85 + 0.15 * rise
	elif phase < prepare + warning + attack + recovery:
		name = "recovery"
	return {"phase": name, "active": name == "active", "rise": rise, "jaw": jaw,
		"local_time": phase, "cycle": cycle}


## Minimum distance of the relative swept segment from the origin. Both kart
## and shark move, so checking only their end-frame positions misses contacts.
static func swept_contact(kart_from: Vector3, kart_to: Vector3, mouth_from: Vector3, mouth_to: Vector3, radii: Vector3) -> bool:
	if radii.x <= 0.0 or radii.y <= 0.0 or radii.z <= 0.0:
		return false
	var start: Vector3 = (kart_from - mouth_from) / radii
	var finish: Vector3 = (kart_to - mouth_to) / radii
	var travel: Vector3 = finish - start
	var t: float = clampf(-start.dot(travel) / maxf(travel.length_squared(), 0.000001), 0.0, 1.0)
	return (start + travel * t).length_squared() <= 1.0


static func ring_crossing(from: Vector3, to: Vector3, ring: Transform3D, radius: float) -> bool:
	var a: Vector3 = ring.affine_inverse() * from
	var b: Vector3 = ring.affine_inverse() * to
	# The local forward direction is -Z. Only a forward passage counts.
	if a.z < 0.0 or b.z >= 0.0 or a.z - b.z < 0.000001:
		return false
	var t: float = a.z / (a.z - b.z)
	var crossing: Vector3 = a.lerp(b, t)
	return Vector2(crossing.x, crossing.y).length() <= maxf(0.0, radius - CONTACT_RADIUS)


static func landing_frame(world: Variant, kicker: Dictionary) -> Transform3D:
	var centre: float = float(kicker.take_off) + (float(kicker.landing_min) + float(kicker.landing_max)) * 0.5
	var basis: Basis = world.frame(centre)
	return Transform3D(basis, world.position_at(centre) + Vector3.UP * 0.035)


static func jump_prediction(world: Variant, kicker: Dictionary, current_position: Vector3, planar_velocity: Vector3) -> Dictionary:
	var lip: float = float(kicker.take_off)
	var basis: Basis = world.frame(lip)
	var ramp_forward: Vector3 = -basis.z
	var flat_forward := Vector3(ramp_forward.x, 0.0, ramp_forward.z).normalized()
	var flat_velocity := Vector3(planar_velocity.x, 0.0, planar_velocity.z)
	var remaining: float = (world.position_at(lip) - current_position).dot(flat_forward)
	var along: float = flat_velocity.dot(flat_forward)
	var approach_time: float = maxf(0.0, remaining) / maxf(0.001, along)
	var predicted_lateral: float = (current_position + flat_velocity * approach_time - world.position_at(lip)).dot(basis.x)
	var launch: Vector3 = world.position_at(lip, predicted_lateral) + Vector3.UP * (float(kicker.height) + 0.035)
	var velocity: Vector3 = PRECISION.spatial_launch_velocity(flat_velocity, basis, kicker)
	var result: Dictionary = PRECISION.spatial_prediction(launch, velocity, float(kicker.flight_gravity),
		landing_frame(world, kicker), float(kicker.get("landing_half_width", world.road_width_at(lip) * 0.5)),
		(float(kicker.landing_max) - float(kicker.landing_min)) * 0.5)
	if along < 0.1 or absf(predicted_lateral) > world.road_width_at(lip) * 0.5 - CONTACT_RADIUS:
		result.reachable = false
		result.status = PRECISION.STATUS_SIDE
		result.classification = PRECISION.LANDING_SIDE
	result["launch_origin"] = launch
	result["launch_velocity"] = velocity
	return result
