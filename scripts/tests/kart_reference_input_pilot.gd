extends RefCounted
## Shared test driver: only gas, brake, steering and the existing drift button.
## It uses the authored preview and the same landing predictor as the player.
## This is not a second production physics owner and never writes a kart pose.
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")


static func drive(game: Variant, controls: Dictionary = {}) -> Dictionary:
	var fixture_speed: float = float(controls.get("speed", -1.0))
	var fixture_lane: float = float(controls.get("lane", INF))
	var fixture_lane_switch_time: float = float(controls.get("lane_switch_time", INF))
	var fixture_lane_after: float = float(controls.get("lane_after", INF))
	var fixture_ignore_shark: bool = bool(controls.get("ignore_shark", false))
	var fixture_drift_requested: bool = bool(controls.get("drift_requested", false))
	var fixture_drift_release_time: float = float(controls.get("drift_release_time", INF))
	var fixture_drift_release_distance: float = float(controls.get("drift_release_distance", INF))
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
			if not bay.is_empty() and not fixture_ignore_shark and lead > 16.0 and lead < 52.0:
				var eta: float = (lead + float(bay.attack_distance) - float(kicker.take_off)) / maxf(12.0, game.speed)
				var attack: Dictionary = RULES.shark_state(bay, game.elapsed + eta)
				if bool(attack.active):
					desired = 0.0
		var loop: Dictionary = data.get("loop", {})
		if not loop.is_empty() and absf(d - float(loop.start)) < 120.0:
			target_lane = float(loop.lane)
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
		fixture_drift_requested = false
		fixture_drift_release = {"time": float(game.elapsed), "road_distance": float(game.previous_road_distance), "charge": charged,
			"boost_before": boost_before, "boost_after": float(game.boost_time),
			"tier_counts": game.drift_tier_count.duplicate(), "source": "production drift button release"}
	elif not fixture_drift_requested:
		game.drifting = false
	return fixture_drift_release
