extends RefCounted
## Shared acceptance driver for authored reference-course hazards.
## Writes only steering, brake and drift inputs. The real controller owns every
## movement, collision, launch, landing and rescue; this helper never places a kart.
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
var game: Variant
var decisions: Array[Dictionary] = []
var shark_committed_lap: int = -1
var shark_wait_started: float = -1.0


func _init(race: Variant) -> void:
	game = race


func drive(options: Dictionary = {}) -> Dictionary:
	var fixture_speed: float = float(options.get("speed", -1.0))
	var fixture_lane: float = float(options.get("lane", INF))
	var fixture_lane_switch_time: float = float(options.get("lane_switch_time", INF))
	var fixture_lane_after: float = float(options.get("lane_after", INF))
	var fixture_ignore_shark: bool = bool(options.get("ignore_shark", false))
	var fixture_drift_requested: bool = bool(options.get("drift_requested", false))
	var fixture_drift_release_time: float = float(options.get("drift_release_time", INF))
	var fixture_drift_release_distance: float = float(options.get("drift_release_distance", INF))
	var fixture_drift_release: Dictionary = {}
	if not game.spatial_flight.is_empty() or game.loop_state.active:
		game.steering = 0.0
		game.brake = 0.0
		return {}
	var world: Variant = game.world
	var d: float = float(game.previous_road_distance)
	var target_lane: float = 0.0
	var factor: float = RULES.speed_factor(world, d)
	var base: float = POWERTRAIN.top_speed(game.kart_factors, float(game.CATALOG.entry(game.CATALOG.DIFFICULTIES, game.difficulty).speed))
	var desired: float = base * factor
	var look: float = clampf(absf(game.speed) * 0.32, 8.0, 34.0)
	# Curvature preview gives real braking distances; the authored x5 sweep
	# has an explicit arcade lateral envelope, unlike the low-speed hairpins.
	for ahead: float in [8.0, 20.0, 40.0, 70.0]:
		var heading_a: float = game._heading(d + ahead)
		var heading_b: float = game._heading(d + ahead + 8.0)
		var curvature: float = absf(angle_difference(heading_a, heading_b)) / 8.0
		var corner: float = sqrt((155.0 if factor > 1.2 else 25.0) / maxf(curvature, 0.00001))
		var allowed: float = sqrt(corner * corner + 2.0 * POWERTRAIN.acceleration(game.kart_factors, true) * maxf(0.0, ahead - 6.0))
		desired = minf(desired, allowed)
	var data: Dictionary = RULES.data(world)
	if not data.is_empty():
		var fork: Dictionary = data.get("fork", {})
		if not fork.is_empty() and d > float(fork.start) - 55.0 and d < float(fork.end) + 5.0:
			target_lane = float(fork.safe_lane)
		var water: Dictionary = data.get("water_window", {})
		if not water.is_empty() and d >= float(water.start) - 65.0 and d < float(water.end):
			var eta: float = maxf(0.0, float(water.plane) - d) / maxf(8.0, game.speed)
			for lane_index in [1, 0, 2]:
				var state: Dictionary = RULES.water_state(water, game.elapsed + eta, lane_index)
				if not bool(state.active):
					target_lane = (float(lane_index) - 1.0) * world.road_width_at(d) / 3.0
					break
		for kicker: Dictionary in world.action.get("kickers", []):
			var lead: float = float(kicker.take_off) - d
			if not bool(kicker.get("spatial_jump", false)) or lead < -2.0 or lead > 110.0:
				continue
			target_lane = 0.0
			# Find a centre landing using the shared predictor, then drive that
			# speed through actual pedals. This is an informed test driver.
			var best_speed: float = 38.0
			var best_error: float = INF
			for candidate in range(25, 56):
				var predicted: Dictionary = RULES.jump_prediction(world, kicker,
					world.position_at(d), -world.frame(d).z * float(candidate))
				if bool(predicted.get("reachable", false)) and absf(float(predicted.longitudinal)) < best_error:
					best_speed = float(candidate)
					best_error = absf(float(predicted.longitudinal))
			desired = minf(desired, sqrt(best_speed * best_speed + 2.0 * 55.0 * maxf(0.0, lead - 30.0)))
			var bay: Dictionary = data.get("shark_bay", {})
			if not bay.is_empty() and not fixture_ignore_shark and d >= float(bay.warning_start) and lead > 0.0:
				desired = minf(desired, _shark_approach_speed(kicker, bay, d, best_speed))
		var loop: Dictionary = data.get("loop", {})
		if not loop.is_empty() and absf(d - float(loop.start)) < 120.0:
			target_lane = float(loop.lane)
	if options.get("alternate", false) and world.has_meta("kart_route"):
		var edge: Dictionary = world.get_meta("kart_route")
		if d >= edge.start - 42 and d < edge.end:
			look = 13
			target_lane = game.FORK.aim(world, edge, minf(edge.end, d + look))
			desired = minf(base, 34.0 if edge.layer < 0 else 41.0)
	if fixture_speed >= 0.0:
		desired = fixture_speed
	if fixture_lane < INF:
		target_lane = fixture_lane
	if game.elapsed >= fixture_lane_switch_time and fixture_lane_after < INF:
		target_lane = fixture_lane_after
	var aim: Vector3 = world.position_at(d + look, target_lane)
	var offset: Vector3 = aim - game.player.position
	var heading: float = atan2(-offset.x, -offset.z)
	game.steering = clampf(-angle_difference(game.player_heading, heading) * 2.4, -1.0, 1.0)
	var engine_target: float = base * factor
	if factor <= 1.00001 and game.boost_time > 0.0 and game.precision_kicker.is_empty():
		engine_target *= POWERTRAIN.boost_scale(game.kart_factors)
	game.brake = clampf(1.0 - desired / maxf(1.0, engine_target), 0.0, 1.0)
	if game.speed > desired + 3.0:
		game.brake = 1.0
	if fixture_drift_requested and (game.elapsed >= fixture_drift_release_time or game.previous_road_distance >= fixture_drift_release_distance):
		var charged: float = float(game.drift_charge)
		var boost_before: float = float(game.boost_time)
		game._release_drift()
		fixture_drift_release = {"time": float(game.elapsed), "road_distance": float(game.previous_road_distance), "charge": charged,
			"boost_before": boost_before, "boost_after": float(game.boost_time),
			"tier_counts": game.drift_tier_count.duplicate(), "source": "production drift button release"}
	elif not fixture_drift_requested:
		game.drifting = false
	return fixture_drift_release


func _shark_approach_speed(kicker: Dictionary, bay: Dictionary, distance: float,
		launch_speed: float) -> float:
	var lap: int = floori(float(game.distance) / float(game.track_length))
	if shark_committed_lap == lap:
		return INF
	# A cautious test driver stops before the ramp, reads the visible cycle,
	# then commits once. A constant-speed ETA was invalid after its own brake
	# decisions and launched the slower-accelerating Koloss into the next attack.
	var acceleration: float = maxf(1.0, POWERTRAIN.acceleration(game.kart_factors, false))
	var braking: float = maxf(1.0, POWERTRAIN.acceleration(game.kart_factors, true))
	var run_up: float = maxf(26.0, launch_speed * launch_speed / (2.0 * acceleration) + 10.0)
	var stop_at: float = minf(float(kicker.start) - 8.0, float(kicker.take_off) - run_up)
	var remaining: float = stop_at - distance
	if shark_wait_started < 0.0:
		shark_wait_started = float(game.elapsed)
	var state: Dictionary = RULES.shark_state(bay, float(game.elapsed))
	var recovery_start: float = float(bay.prepare_s) + float(bay.warn_s) + float(bay.active_s)
	if remaining < 1.0 and absf(float(game.speed)) < 1.0 and str(state.phase) == "recovery" \
			and float(state.local_time) < recovery_start + 0.6:
		shark_committed_lap = lap
		decisions.append({"action": "release_shark_wait", "lap": lap,
			"time": game.elapsed, "wait_started": shark_wait_started,
			"road_distance": distance, "actual_speed_mps": game.speed,
			"visible_phase": state.phase, "visible_phase_time": state.local_time,
			"run_up_metres": float(kicker.take_off) - distance})
		shark_wait_started = -1.0
		return INF
	return sqrt(2.0 * braking * maxf(0.0, remaining))


