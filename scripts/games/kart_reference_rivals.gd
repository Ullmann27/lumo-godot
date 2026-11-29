extends RefCounted
## Reference-course planning and one physical flight owner per computer kart.
## The normal driving controller still owns throttle, braking and steering.
## Flight uses the same launch vector, landing plane and gravity as the hint.

const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const CRAFT = preload("res://scripts/games/kart_rival_racecraft.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
const STATE_KEY: StringName = &"lumo_ballistic_flight"
const BEFORE_KEY: StringName = &"reference_ground_step"
const PLAN_KEY: StringName = &"reference_jump_plan"
const CONTACT_KEY: StringName = &"lumo_last_road_contact"
const ROAD_CLEARANCE: float = 0.035


## Call after the active loop/flight owners, before this tick's road movement.
## INF means that the existing AI keeps its own decision. Apply lane before
## aiming, speed before obstacle/traffic/stun limits and the drivetrain envelope.
static func update_before_drive(game: Variant, opponent: int, _delta: float) -> Dictionary:
	var plan: Dictionary = {"lane": INF, "speed": INF, "look_ahead": INF,
		"kicker": {}, "mandatory_loop": false}
	if not RULES.applies(game.world):
		return plan
	var rival: Node3D = game.opponents[opponent]
	var progress: float = float(game.opponent_distances[opponent])
	var local: float = fposmod(progress, float(game.track_length))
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
	var loop: Dictionary = game.world.loop_layout
	if not loop.is_empty() and bool(loop.get("mandatory", false)):
		var lead: float = float(loop.start) - local
		if lead >= -maxf(2.0, speed * 0.1) and lead < maxf(160.0, speed * 1.4):
			plan.lane = float(loop.get("lane", 0.0))
			plan.mandatory_loop = true
	return plan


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
	var value: Variant = rival.get_meta(STATE_KEY, null)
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
