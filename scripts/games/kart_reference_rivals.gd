extends RefCounted
const FORK = preload("res://scripts/games/kart_fork.gd")
## Reference-course planning and one physical flight owner per computer kart.
## The normal driving controller still owns throttle, braking and steering.
## Flight uses the same launch vector, landing plane and gravity as the hint.

const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const CRAFT = preload("res://scripts/games/kart_rival_racecraft.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
const LOOP = preload("res://scripts/games/kart_physical_loop.gd")
const STATE_KEY: StringName = &"lumo_ballistic_flight"
const BEFORE_KEY: StringName = &"reference_ground_step"
const PLAN_KEY: StringName = &"reference_jump_plan"
const CONTACT_KEY: StringName = &"lumo_last_road_contact"
const LOOP_KEY: StringName = &"lumo_physical_loop"
const FORK_KEY: StringName = &"reference_harbor_route"
const SHARK_WAIT_KEY: StringName = &"reference_shark_wait"
const ROAD_CLEARANCE: float = 0.035


## Call after the active loop/flight owners, before this tick's road movement.
## INF means that the existing AI keeps its own decision. Apply lane before
## aiming, speed before obstacle/traffic/stun limits and the drivetrain envelope.
static func update_before_drive(game: Variant, opponent: int, _delta: float, road: Dictionary = {}) -> Dictionary:
	var plan: Dictionary = {"lane": INF, "speed": INF, "look_ahead": INF,
		"kicker": {}, "mandatory_loop": false}
	if not RULES.applies(game.world):
		return plan
	var rival: Node3D = game.opponents[opponent]
	var progress: float = float(game.opponent_distances[opponent])
	# Read the actual 3D road contact when the race supplies it. Cumulative
	# progress can differ slightly after banking/ramp ground-height alignment;
	# that bookkeeping must never suppress a real ramp-plane crossing.
	var local: float = float(road.get("distance", fposmod(progress, float(game.track_length))))
	rival.set_meta(BEFORE_KEY, {"position": rival.position, "progress": progress,
		"distance": local, "world": game.world.get_instance_id()})
	var factors: Dictionary = CRAFT.factors(rival.kart_style, opponent, game.difficulty)
	var speed: float = absf(float(rival.motion_speed))
	var multiplier: float = RULES.speed_factor(game.world, local)
	if multiplier > 1.00001:
		plan.speed = RULES.speed_target(game.world, local, factors, speed)
		plan.lane = 0.0
		plan.look_ahead = maxf(24.0, speed * 0.45)
	var course: Dictionary = RULES.data(game.world)
	_plan_visible_water(game, opponent, local, factors, course.get("water_window", {}), plan)
	_plan_harbor_route(game, opponent, local, course.get("fork", {}), plan)
	var kicker: Dictionary = course.get("precision_jump", {})
	if not kicker.is_empty() and bool(kicker.get("spatial_jump", false)):
		var remaining: float = float(kicker.take_off) - local
		var brake: float = maxf(1.0, POWERTRAIN.acceleration(factors, true))
		var approach: float = maxf(110.0, speed * speed / (2.0 * brake) + speed * 0.5 + 12.0)
		if remaining >= -maxf(3.0, speed * 0.1) and remaining < approach:
			plan.kicker = kicker
			plan.lane = 0.0
			plan.look_ahead = 12.0
			plan.speed = _planned_jump_speed(game.world, rival, kicker, factors)
			_plan_shark_wait(game, opponent, local, factors, course.get("shark_bay", {}), kicker, plan)
	FORK.plan_rival(game.world, rival, local, plan, factors)
	var loop: Dictionary = game.world.loop_layout
	if not loop.is_empty() and bool(loop.get("mandatory", false)):
		var lead: float = float(loop.start) - local
		if lead >= -maxf(2.0, speed * 0.1) and lead < maxf(160.0, speed * 1.4):
			plan.lane = float(loop.get("lane", 0.0))
			plan.mandatory_loop = true
	return plan


## These choices read only the currently shown lane symbols inside the authored
## warning approach. They do not query a future hazard phase or another racer
## around an unseen corner. The normal steering/envelope performs every change.
static func _plan_visible_water(game: Variant, opponent: int, local: float, factors: Dictionary,
		zone: Dictionary, plan: Dictionary) -> void:
	if zone.is_empty():
		return
	var plane: float = float(zone.get("plane", (float(zone.start) + float(zone.end)) * 0.5))
	if local < float(zone.get("warning_start", float(zone.start) - 65.0)) or local > plane:
		return
	var rival: Node3D = game.opponents[opponent]
	var speed: float = absf(float(rival.motion_speed))
	var current: float = float(game.opponent_lanes[opponent])
	var lead: float = plane - local
	var best_lane: float = current
	var best_cost: float = INF
	var found: bool = false
	for lane_index: int in range(3):
		var state: Dictionary = RULES.water_state(zone, float(game.elapsed), lane_index)
		if bool(state.active) or bool(state.warn):
			continue
		var centres: Array = zone.get("lane_centres", [])
		var candidate: float = float(centres[lane_index]) if centres.size() == 3 else (float(lane_index) - 1.0) * float(game.world.road_width_at(plane)) / 3.0
		var change: float = absf(candidate - current)
		var needed: float = speed * (0.28 + change / maxf(8.0, speed * 0.35))
		if change > 0.65 and lead < needed:
			continue
		if not _visible_lane_open(game, opponent, local, candidate, maxf(12.0, speed * 0.75)):
			continue
		var cost: float = change + (1.0 if bool(state.wet) else 0.0)
		if cost < best_cost:
			found = true
			best_lane = candidate
			best_cost = cost
	if found:
		plan.lane = best_lane
		plan.look_ahead = maxf(10.0, minf(20.0, lead * 0.45))
	else:
		# If the indicated escape lane is occupied or too late to reach, brake
		# before the water plane. A genuinely late reaction can still be hit.
		plan.lane = current
		var brake: float = maxf(1.0, POWERTRAIN.acceleration(factors, true))
		plan.speed = minf(RULES.reference_speed(factors), sqrt(2.0 * brake * maxf(0.0, lead - 4.0)))


static func _plan_harbor_route(game: Variant, opponent: int, local: float,
		fork: Dictionary, plan: Dictionary) -> void:
	if fork.is_empty() or local < float(fork.start) - 60.0 or local > float(fork.end) + 6.0:
		return
	var rival: Node3D = game.opponents[opponent]
	var lap: int = floori(float(game.opponent_distances[opponent]) / float(game.track_length))
	var choice: Dictionary = rival.get_meta(FORK_KEY, {})
	if int(choice.get("world", -1)) != game.world.get_instance_id() or int(choice.get("lap", -1)) != lap:
		var safe: float = float(fork.safe_lane)
		var fast: float = float(fork.fast_lane)
		var preferred: float = safe if game.difficulty == "gemuetlich" or opponent % 3 == 0 else fast
		var other: float = fast if is_equal_approx(preferred, safe) else safe
		if not _visible_lane_open(game, opponent, local, preferred, 28.0) and _visible_lane_open(game, opponent, local, other, 28.0):
			preferred = other
		choice = {"world": game.world.get_instance_id(), "lap": lap, "lane": preferred}
	# Once beside the physical island, keep the route actually reached. A late
	# approach cannot make an AI drive laterally through the stone divider.
	if local >= float(fork.start) and local <= float(fork.end):
		var current: float = float(game.opponent_lanes[opponent])
		var edges: Vector2 = RULES.COURSES.fork_island(fork, local)
		if current < edges.x or current > edges.y:
			choice.lane = float(fork.safe_lane) if current > edges.y else float(fork.fast_lane)
	rival.set_meta(FORK_KEY, choice)
	plan.lane = float(choice.lane)
	plan.look_ahead = 16.0


static func _plan_shark_wait(game: Variant, opponent: int, local: float,
		factors: Dictionary, bay: Dictionary, kicker: Dictionary, plan: Dictionary) -> void:
	var rival: Node3D = game.opponents[opponent]
	if bay.is_empty() or local < float(bay.warning_start) or local >= float(kicker.take_off):
		rival.set_meta(SHARK_WAIT_KEY, false)
		return
	var state: Dictionary = RULES.shark_state(bay, float(game.elapsed))
	var visibly_unsafe: bool = str(state.phase) in ["warning", "active"]
	if not visibly_unsafe:
		rival.set_meta(SHARK_WAIT_KEY, false)
		return
	var desired: float = float(plan.speed)
	var acceleration: float = maxf(1.0, POWERTRAIN.acceleration(factors, false))
	var brake: float = maxf(1.0, POWERTRAIN.acceleration(factors, true))
	# Leave enough real road after the waiting line to regain the forecast's
	# launch speed. The waiting line always lies before the ramp itself.
	var run_up: float = maxf(26.0, desired * desired / (2.0 * acceleration) + 10.0)
	var stop_at: float = minf(float(kicker.start) - 8.0, float(kicker.take_off) - run_up)
	var remaining: float = stop_at - local
	var was_waiting: bool = bool(rival.get_meta(SHARK_WAIT_KEY, false))
	if remaining < 0.0 and not was_waiting:
		return  # Already committed: preserve real launch momentum and risk.
	rival.set_meta(SHARK_WAIT_KEY, true)
	plan.speed = minf(desired, sqrt(2.0 * brake * maxf(0.0, remaining)))
	plan.lane = 0.0


static func _visible_lane_open(game: Variant, opponent: int, local: float,
		lane: float, horizon: float) -> bool:
	var rival: Node3D = game.opponents[opponent]
	for index: int in range(game.opponents.size()):
		if index != opponent and _visible_actor_blocks(game.world, rival, game.opponents[index], local, lane, horizon):
			return false
	if is_instance_valid(game.player) and _visible_actor_blocks(game.world, rival, game.player, local, lane, horizon):
		return false
	return true


static func _visible_actor_blocks(world: Variant, rival: Node3D, other: Node3D,
		local: float, lane: float, horizon: float) -> bool:
	var relative: Vector3 = other.position - rival.position
	if absf(relative.y) > 3.0 or relative.length_squared() > (horizon + 8.0) * (horizon + 8.0):
		return false
	var road: Dictionary = world.sample_road(other.position, local)
	var ahead: float = _signed_distance(float(road.distance), local, float(world.length))
	return ahead >= -5.0 and ahead <= horizon and absf(float(road.lateral) - lane) < 2.0


## Evaluate speed through the shared 3D predictor, including the real landing
## height and tilt. This is a throttle target, never a velocity assignment.
static func _planned_jump_speed(world: Variant, rival: Node3D, kicker: Dictionary,
		factors: Dictionary) -> float:
	var top: float = RULES.reference_speed(factors)
	var cached: Dictionary = rival.get_meta(PLAN_KEY, {})
	if int(cached.get("world", -1)) == world.get_instance_id() \
			and is_equal_approx(float(cached.get("lip", -1.0)), float(kicker.take_off)) \
			and is_equal_approx(float(cached.get("top", -1.0)), top):
		return float(cached.speed)
	var ramp: Basis = world.frame(float(kicker.take_off))
	var forward := Vector3(-ramp.z.x, 0.0, -ramp.z.z).normalized()
	var origin: Vector3 = world.position_at(float(kicker.take_off))
	origin += Vector3.UP * (float(kicker.height) + ROAD_CLEARANCE)
	var landing: Transform3D = RULES.landing_frame(world, kicker)
	var half_width: float = float(kicker.get("landing_half_width", world.road_width_at(float(kicker.take_off)) * 0.5))
	var half_length: float = (float(kicker.landing_max) - float(kicker.landing_min)) * 0.5
	var low: float = 0.0
	var high: float = top
	for _iteration: int in range(48):
		var middle: float = (low + high) * 0.5
		var velocity: Vector3 = PRECISION.spatial_launch_velocity(forward * middle, ramp, kicker)
		var result: Dictionary = PRECISION.spatial_prediction(origin, velocity, float(kicker.flight_gravity),
			landing, half_width, half_length)
		if float(result.time) <= 0.0 or float(result.longitudinal) < 0.0:
			low = middle
		else:
			high = middle
	var desired: float = (low + high) * 0.5
	rival.set_meta(PLAN_KEY, {"world": world.get_instance_id(), "lip": kicker.take_off,
		"top": top, "speed": desired})
	return desired


## Call before the existing RIVAL_STUNTS.update_loop. A valid entry remains
## owned by that exact loop solver. A failed entry returns to its acceleration
## corridor instead of permitting a drive through the unavailable base route.
static func guard_loop_entry(game: Variant, opponent: int, delta: float) -> bool:
	var layout: Dictionary = game.world.loop_layout
	if layout.is_empty() or not bool(layout.get("mandatory", false)):
		return false
	var rival: Node3D = game.opponents[opponent]
	var loop_state: Variant = rival.get_meta(LOOP_KEY) if rival.has_meta(LOOP_KEY) else null
	if loop_state != null:
		if bool(loop_state.active):
			return false
		if bool(loop_state.failed):
			_reset_loop_entry(game, opponent, layout, "contact_failure")
			return true
	var flight: Variant = rival.get_meta(STATE_KEY) if rival.has_meta(STATE_KEY) else null
	if flight != null and bool(flight.active):
		return false
	var local: float = fposmod(float(game.opponent_distances[opponent]), float(game.track_length))
	var offset: float = local - float(layout.start)
	var speed: float = absf(float(rival.motion_speed))
	var crossing_window: float = maxf(float(layout.get("entry_window", 1.6)), speed * maxf(0.0, delta) + 0.2)
	if offset < 0.0:
		return false
	if offset > crossing_window:
		if offset < LOOP.advance_of(layout) - 0.08:
			_reset_loop_entry(game, opponent, layout, "missed_entry")
			return true
		return false
	var road: Dictionary = game.world.sample_road(rival.position, local)
	var lateral: float = float(road.lateral) - float(layout.get("lane", 0.0))
	if absf(lateral) > float(layout.get("lane_tolerance", 0.9)):
		_reset_loop_entry(game, opponent, layout, "wrong_lane")
		return true
	if speed < float(layout.get("min_entry_speed", 16.0)):
		_reset_loop_entry(game, opponent, layout, "low_speed")
		return true
	return false


static func _reset_loop_entry(game: Variant, opponent: int, layout: Dictionary, reason: String) -> void:
	var rival: Node3D = game.opponents[opponent]
	var target: float = maxf(0.0, float(layout.get("fail_distance", float(layout.start) - 160.0)))
	var lane: float = float(layout.get("fail_lane", 0.0))
	var entry_speed: float = absf(float(rival.motion_speed))
	var progress: float = float(game.opponent_distances[opponent])
	game.opponent_distances[opponent] = progress - fposmod(progress, float(game.track_length)) + target
	game.opponent_lanes[opponent] = lane
	game.opponent_headings[opponent] = game._heading(target)
	game.opponent_stuns[opponent] = maxf(float(game.opponent_stuns[opponent]), 0.9)
	rival.transform = game.world.reset_transform(target, lane)
	rival.set_motion(8.0, 0.0, false, false)
	rival.set_meta(CONTACT_KEY, target)
	rival.set_meta(&"racecraft_drift_charge", 0.0)
	rival.set_meta(&"reference_loop_failures", int(rival.get_meta(&"reference_loop_failures", 0)) + 1)
	if rival.has_meta(LOOP_KEY):
		rival.remove_meta(LOOP_KEY)
	_evidence(game, {"event": "rival_mandatory_loop_reset", "actor": opponent,
		"reason": reason, "entry_speed_mps": entry_speed, "distance": target})


## Call after actual road displacement, before ground snapping or legacy
## try_launch. It only starts when that displacement crosses the physical lip.
## Passing plan.kicker every approach tick also covers a 3D road projection
## crossing its distance marker slightly before the kart reaches the ramp lip.
static func prepare_spatial_launch(game: Variant, opponent: int, kicker: Dictionary,
		delta: float) -> bool:
	if not bool(kicker.get("spatial_jump", false)) or not is_finite(delta) or delta <= 0.0:
		return false
	var rival: Node3D = game.opponents[opponent]
	var before: Dictionary = rival.get_meta(BEFORE_KEY, {})
	if before.is_empty() or int(before.get("world", -1)) != game.world.get_instance_id():
		return false
	var start: Vector3 = before.position
	var actual_velocity: Vector3 = (rival.position - start) / delta
	var lip: float = float(kicker.take_off)
	var ramp: Basis = game.world.frame(lip)
	var flat_forward := Vector3(-ramp.z.x, 0.0, -ramp.z.z).normalized()
	var centre: Vector3 = game.world.position_at(lip)
	var from_lip: float = (start - centre).dot(flat_forward)
	var to_lip: float = (rival.position - centre).dot(flat_forward)
	if from_lip > 0.0001 or to_lip < 0.0 or to_lip - from_lip < 0.000001:
		return false
	var fraction: float = clampf(-from_lip / (to_lip - from_lip), 0.0, 1.0)
	var at_lip: Vector3 = start.lerp(rival.position, fraction)
	# The ramp cross-section supplies height; the actual crossing supplies lane.
	var lateral: float = (at_lip - centre).dot(ramp.x)
	var origin: Vector3 = game.world.position_at(lip, lateral)
	origin += Vector3.UP * (float(kicker.height) + ROAD_CLEARANCE)
	var velocity: Vector3 = PRECISION.spatial_launch_velocity(actual_velocity, ramp, kicker)
	var landing: Transform3D = RULES.landing_frame(game.world, kicker)
	var half_width: float = float(kicker.get("landing_half_width", game.world.road_width_at(lip) * 0.5))
	var half_length: float = (float(kicker.landing_max) - float(kicker.landing_min)) * 0.5
	var forecast: Dictionary = PRECISION.spatial_prediction(origin, velocity, float(kicker.flight_gravity),
		landing, half_width, half_length)
	var entry: float = float(before.progress) + _signed_distance(lip, float(before.distance), float(game.track_length))
	var state: Dictionary = {"active": true, "spatial": true, "kicker": kicker,
		"speed": Vector2(velocity.x, velocity.z).length(), "vertical_speed": velocity.y,
		"elapsed": 0.0, "launch_lane": lateral, "entry_progress": entry,
		"velocity": velocity, "landing": landing, "forecast": forecast, "origin": origin,
		"half_width": half_width, "half_length": half_length}
	rival.set_meta(STATE_KEY, state)
	rival.set_meta(CONTACT_KEY, lip)
	rival.set_meta(&"racecraft_drift_charge", 0.0)
	rival.position = origin
	game.opponent_distances[opponent] = entry
	game.opponent_lanes[opponent] = lateral
	rival.set_motion(float(state.speed), 0.0, false, false)
	_evidence(game, {"event": "rival_spatial_takeoff", "actor": opponent,
		"origin": origin, "velocity": velocity, "forecast": forecast})
	var remainder: float = (1.0 - fraction) * delta
	if remainder > 0.000001:
		advance_spatial_flight(game, opponent, remainder)
	return true


## Returns true for a tick owned by this flight, including its landing/reset.
## No lane target changes velocity in the air: an off-axis launch really misses.
static func advance_spatial_flight(game: Variant, opponent: int, delta: float) -> bool:
	var rival: Node3D = game.opponents[opponent]
	var value: Variant = rival.get_meta(STATE_KEY) if rival.has_meta(STATE_KEY) else null
	if not value is Dictionary:
		return false
	var state: Dictionary = value
	if not bool(state.get("spatial", false)) or not bool(state.get("active", false)):
		return false
	if not is_finite(delta) or delta <= 0.0:
		return true
	game._update_rival_item_tactics(opponent, game.player.position - rival.position, delta)
	game.opponent_stuns[opponent] = maxf(0.0, float(game.opponent_stuns[opponent]) - delta)
	var kicker: Dictionary = state.kicker
	var velocity: Vector3 = state.velocity
	var gravity: float = float(kicker.flight_gravity)
	var landing: Transform3D = state.landing
	var impact: Dictionary = PRECISION.spatial_prediction(rival.position, velocity, gravity,
		landing, float(state.half_width), float(state.half_length))
	var contact: bool = float(impact.time) > 0.0 and float(impact.time) <= delta
	var consumed: float = float(impact.time) if contact else delta
	rival.position = PRECISION.spatial_position(rival.position, velocity, gravity, consumed)
	velocity.y -= gravity * consumed
	state.velocity = velocity
	state.vertical_speed = velocity.y
	state.elapsed = float(state.elapsed) + consumed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = horizontal.length()
	state.speed = speed
	var local: float = fposmod(float(game.opponent_distances[opponent]), float(game.track_length))
	var road: Dictionary = game.world.sample_road(rival.position, local)
	var next_distance: float = float(road.distance)
	var travel: float = _signed_distance(next_distance, local, float(game.track_length))
	if absf(travel) <= maxf(3.0, velocity.length() * consumed * 2.5):
		game.opponent_distances[opponent] += travel
	game.opponent_lanes[opponent] = float(road.lateral)
	var heading: float = atan2(-velocity.x, -velocity.z)
	game.opponent_headings[opponent] = heading
	var right := Vector3(cos(heading), 0.0, -sin(heading))
	rival.basis = Basis(Vector3.UP, heading).rotated(right, clampf(velocity.y * 0.025, -0.32, 0.32))
	rival.set_motion(speed, 0.0, false, false)
	if contact:
		state.active = false
		var classification: String = str(impact.classification)
		var predicted: Vector3 = state.forecast.position
		rival.set_meta(&"lumo_flight_result", classification)
		rival.set_meta(&"lumo_flight_distance", _signed_distance(next_distance, float(kicker.take_off), float(game.track_length)))
		rival.set_meta(&"reference_forecast_error_m", rival.position.distance_to(predicted))
		_evidence(game, {"event": "rival_spatial_landing", "actor": opponent,
			"classification": classification, "actual_position": rival.position,
			"forecast": state.forecast, "error_m": rival.position.distance_to(predicted)})
		if classification != PRECISION.LANDING_ZONE:
			_rescue(game, opponent, kicker, classification)
		else:
			# Contact was physically reached. This removes the sub-centimetre
			# contact offset and aligns the wheels to the same sampled 3D deck.
			rival.position = game.world.position_at(next_distance, float(road.lateral)) + Vector3.UP * ROAD_CLEARANCE
			rival.basis = game.world.frame(next_distance)
			rival.set_meta(CONTACT_KEY, next_distance)
			rival.set_meta(&"lumo_flight_landings", int(rival.get_meta(&"lumo_flight_landings", 0)) + 1)
	elif float(state.elapsed) > 8.0 or rival.position.y < landing.origin.y - 20.0:
		state.active = false
		_rescue(game, opponent, kicker, PRECISION.LANDING_SHORT)
	return true


static func _rescue(game: Variant, opponent: int, kicker: Dictionary, classification: String) -> void:
	var rival: Node3D = game.opponents[opponent]
	var target: float = float(kicker.take_off) + float(kicker.landing_max) + 12.0
	var bay: Dictionary = RULES.data(game.world).get("shark_bay", {})
	if not bay.is_empty():
		target = maxf(target, float(bay.respawn))
	var progress: float = float(game.opponent_distances[opponent])
	game.opponent_distances[opponent] = progress - fposmod(progress, float(game.track_length)) + target
	game.opponent_lanes[opponent] = 0.0
	game.opponent_headings[opponent] = game._heading(target)
	game.opponent_stuns[opponent] = maxf(float(game.opponent_stuns[opponent]), 0.9)
	rival.transform = game.world.reset_transform(target)
	rival.set_motion(8.0, 0.0, false, false)
	rival.set_meta(CONTACT_KEY, target)
	rival.set_meta(&"lumo_flight_result", classification)
	rival.set_meta(&"lumo_flight_rescues", int(rival.get_meta(&"lumo_flight_rescues", 0)) + 1)
	var runtime: Variant = game.get("reference_runtime")
	if is_instance_valid(runtime):
		runtime.contact_cooldowns[opponent] = float(game.elapsed) + 3.0
	_evidence(game, {"event": "rival_spatial_reset", "actor": opponent,
		"classification": classification, "distance": target})


static func _signed_distance(next: float, previous: float, length: float) -> float:
	return fposmod(next - previous + length * 0.5, length) - length * 0.5


static func _evidence(game: Variant, event: Dictionary) -> void:
	var runtime: Variant = game.get("reference_runtime")
	if is_instance_valid(runtime):
		event.time = float(game.elapsed)
		runtime.evidence.append(event)
