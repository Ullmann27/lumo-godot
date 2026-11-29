extends SceneTree
## End-to-end acceptance uses the actual race scene and its normal chase camera.
## Whole-race runs issue steering/brake/gas only. State fixtures are explicitly
## placed at an approach once, then run the same physical race controller.
## Fixed simulation time and software-rendered captures are NOT device FPS.
const TRACKS = preload("res://scripts/games/kart_tracks.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const STEP: float = 1.0 / 60.0
const VIDEO_FPS: int = 15
const MAX_RACE_STEPS: int = 54000
var game: Variant
var failures: Array[String] = []
var reports: Array[Dictionary] = []
var part: String = "states"
var output: String = "user://reference_runtime"
var video: String = ""
var test_kart: String = "comet"
var test_difficulty: String = "flott"
var test_seed: int = 20261129
var video_frame: int = 0
var capture_index: int = 0
var fixture_speed: float = -1.0
var fixture_lane: float = INF
var fixture_lane_switch_time: float = INF
var fixture_lane_after: float = INF
var fixture_ignore_shark: bool = false
var frame_times: Array[float] = []
var rendered_frames: Array[Dictionary] = []
var applied_setup: Dictionary = {}
var _seen_events: int = 0


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
		elif argument.begins_with("--capture="):
			output = argument.trim_prefix("--capture=")
		elif argument.begins_with("--video="):
			video = argument.trim_prefix("--video=")
		elif argument.begins_with("--kart="):
			test_kart = argument.trim_prefix("--kart=")
		elif argument.begins_with("--difficulty="):
			test_difficulty = argument.trim_prefix("--difficulty=")
		elif argument.begins_with("--seed="):
			var requested_seed: String = argument.trim_prefix("--seed=")
			_require(requested_seed.is_valid_int(), "Race seed must be an integer")
			if requested_seed.is_valid_int():
				test_seed = requested_seed.to_int()
				_require(test_seed >= 0, "Race seed must be non-negative for deterministic replay")
	call_deferred("_run")


func _require(condition: bool, detail: String) -> void:
	if not condition:
		failures.append(detail)
		printerr("[ReferenceRuntime] FAIL " + detail)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	if not video.is_empty():
		DirAccess.make_dir_recursive_absolute(video)
	root.size = Vector2i(1280, 720)
	_require(Engine.get_version_info().string.begins_with("4.6.3"), "Pinned Godot 4.6.3")
	_require(video.is_empty() or DisplayServer.get_name() != "headless",
		"Requested whole-race video requires a display renderer")
	_require(FLEET.has(test_kart), "Requested test kart exists in the production fleet: " + test_kart)
	var known_difficulty: bool = false
	for rule: Dictionary in CATALOG.DIFFICULTIES:
		known_difficulty = known_difficulty or str(rule.id) == test_difficulty
	_require(known_difficulty, "Requested test difficulty exists in the production catalog: " + test_difficulty)
	if not failures.is_empty():
		_write(output.path_join("runtime_" + part + ".json"), {"part": part,
			"passed": false, "failures": failures, "requested_setup": _requested_setup(),
			"engine": Engine.get_version_info(), "runs": []})
		print("[ReferenceRuntime] FAIL")
		quit(1)
		return
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	match part:
		"apex_lagune", "tiefenrausch":
			await _race(part)
			await _reference_views(part)
		"tiefenrausch_hitches":
			_require(video.is_empty(), "Variable-step stress runs do not claim a fixed-rate video")
			await _race("tiefenrausch", true)
		"legacy":
			for id: String in TRACKS.IDS:
				if id not in COURSES.IDS:
					await _race(id)
		"states":
			await _states()
		"harbor":
			await _harbor_fixtures()
		"rivals":
			await _rival_approaches()
		_:
			_require(false, "Unknown requested part " + part)
	var report: Dictionary = {
		"part": part, "passed": failures.is_empty(), "failures": failures,
		"requested_setup": _requested_setup(),
		"engine": Engine.get_version_info(), "os": OS.get_name(),
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"project_default_rendering_method": ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(), "resolution": [1280, 720],
		"display_server": DisplayServer.get_name(), "image_capture_available": DisplayServer.get_name() != "headless",
		"graphics_profile": "high", "capture_camera": "gameplay chase; separately labelled reference and rival review views",
		"input_source": "deterministic test driver; no human playtest",
		"simulation_step_seconds": STEP, "video_fps": VIDEO_FPS,
		"device_performance_measured": false, "fold7_60fps": "NOT_MEASURED",
		"runs": reports, "rendered_frame_observations": rendered_frames,
	}
	_write(output.path_join("runtime_" + part + ".json"), report)
	if not video.is_empty():
		_write(video.path_join("video.json"), {"fps": VIDEO_FPS, "width": 1280, "height": 720,
			"frames": video_frame, "image_capture_available": DisplayServer.get_name() != "headless",
			"mode": "deterministic_input_replay" if DisplayServer.get_name() != "headless" else "headless_physics_only",
			"measured_device_fps": false,
			"simulated_seconds": float(video_frame) / VIDEO_FPS, "track": part})
	game.abandoned = true
	game.queue_free()
	await process_frame
	print("[ReferenceRuntime] PASS" if failures.is_empty() else "[ReferenceRuntime] FAIL")
	await create_timer(0.12).timeout
	quit(0 if failures.is_empty() else 1)


func _requested_setup() -> Dictionary:
	return {"kart": test_kart, "difficulty": test_difficulty, "race_seed": test_seed, "driver": "fox"}


func _start(id: String) -> void:
	game.race_seed = test_seed
	game.graphics_profile = "high"
	game.lightweight = false
	game._start_selected_race({"mode": "race", "driver": "fox", "kart": test_kart,
		"track": id, "difficulty": test_difficulty})
	await process_frame
	_verify_applied_setup(id)
	game.countdown = 0.0
	game.preview_left = 0.0
	game.racing = true
	game.auto_gas = true
	game.gas_held = true
	game.save_timer = 0.0
	game.player.set_process(false)
	for rival in game.opponents:
		rival.set_process(false)
	fixture_speed = -1.0
	fixture_lane = INF
	fixture_lane_switch_time = INF
	fixture_lane_after = INF
	fixture_ignore_shark = false
	_seen_events = 0
	frame_times.clear()
	game._update_camera(STEP, true)
	game._update_hud()
	game._update_item_hud(0.0)
	await _capture(id + "_start")


func _verify_applied_setup(id: String) -> void:
	_require(str(game.track_id) == id and str(game.world.track_id) == id,
		"Requested course is the actual built world: " + id)
	_require(str(game.selected_kart) == test_kart and str(game.player.kart_style) == test_kart,
		"Requested kart is the actual player vehicle: " + test_kart)
	_require(str(game.difficulty) == test_difficulty,
		"Requested difficulty is the controller difficulty: " + test_difficulty)
	_require(int(game.race_seed) == test_seed and int(game.rng.seed) == test_seed,
		"Requested seed reached the actual item RandomNumberGenerator")
	var expected_factors: Dictionary = game._ensure_workshop().multipliers(test_kart)
	for key: String in ["speed", "accel", "brake", "turn", "grip"]:
		_require(is_equal_approx(float(game.kart_factors.get(key, -1.0)), float(expected_factors.get(key, -2.0))),
			"Actual drivetrain uses the selected kart's " + key + " factor")
	var rules: Dictionary = game.CATALOG.entry(game.CATALOG.DIFFICULTIES, game.difficulty)
	var rival_policies: Array[Dictionary] = []
	for index in range(game.opponents.size()):
		var kart: String = str(game.opponents[index].kart_style)
		rival_policies.append({"kart": kart,
			"cruise_mps": game.RIVAL_RACECRAFT.cruise_speed(kart, rules, index),
			"factors": game.RIVAL_RACECRAFT.factors(kart, index, game.difficulty).duplicate(true)})
	applied_setup = {"built_track": game.world.track_id, "player_vehicle": game.player.kart_style,
		"controller_difficulty": game.difficulty, "item_rng_seed": str(game.rng.seed),
		"item_rng_state_at_start": str(game.rng.state),
		"player_drivetrain": game.kart_factors.duplicate(true),
		"player_ordinary_top_mps": POWERTRAIN.top_speed(game.kart_factors, float(rules.speed)),
		"rival_speed_multiplier": rules.rival,
		"rival_steering_policy": game._rival_profile().duplicate(true),
		"rivals": rival_policies,
		"scope": "Actual player node, drivetrain, item RNG and production rival-policy inputs; complete movement is recorded separately"}


func _tick(hitch: bool = false) -> void:
	_pilot()
	var dt: float = 0.1 if hitch else STEP
	var began: int = Time.get_ticks_usec()
	game._physics_process(dt)
	# Vehicle animation normally lives in _process. Advance that same owner
	# by simulated time while the accelerated test drives physics manually.
	game.player._process(dt)
	for rival in game.opponents:
		rival._process(dt)
	frame_times.append(float(Time.get_ticks_usec() - began) / 1000.0)


func _pilot() -> void:
	if not game.spatial_flight.is_empty() or game.loop_state.active:
		game.steering = 0.0
		game.brake = 0.0
		return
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
	game.drifting = false


func _race(id: String, recurrent_hitches: bool = false) -> void:
	await _start(id)
	var frame: int = 0
	var path_metres: float = 0.0
	var previous: Vector3 = game.player.position
	var previous_resets: int = 0
	var sections_seen: Dictionary = {}
	var maximum_progress: float = 0.0
	while not game.finished and frame < MAX_RACE_STEPS:
		_tick(recurrent_hitches and frame % 17 == 8)
		frame += 1
		if int(game.reset_count) == previous_resets:
			path_metres += game.player.position.distance_to(previous)
		previous_resets = int(game.reset_count)
		previous = game.player.position
		maximum_progress = maxf(maximum_progress, game.distance)
		if frame % 4 == 0 and not video.is_empty():
			await _video_frame()
		elif frame % 60 == 0:
			await process_frame
		if frame % 120 == 0:
			for section: Dictionary in RULES.data(game.world).get("sections", []):
				if game.previous_road_distance >= float(section.start) and game.previous_road_distance < float(section.end) and not sections_seen.has(section.id):
					var capture_name: String = id + "_" + str(section.id)
					var captured: bool = await _capture(capture_name)
					sections_seen[section.id] = {"elapsed": game.elapsed, "camera_position": game.camera.global_position,
						"road_distance": game.previous_road_distance, "image_captured": captured,
						"screenshot": capture_name + ".png" if captured else ""}
		if frame % 1800 == 0:
			print("[ReferenceRuntime] %s t=%.1f d=%.1f cp=%d speed=%.2f resets=%d" % [id, game.elapsed, game.distance, game.checkpoint_index, game.speed, game.reset_count])
	_require(game.finished, id + ": complete two-lap race")
	_require(int(game.checkpoint_index) == 16, id + ": all sixteen ordered gates")
	if COURSES.has(id):
		_require(game.reset_count == 0, id + ": clean whole race without an unscheduled rescue")
	var report: Dictionary = {"track": id, "kind": "whole_race_input_only", "finished": game.finished,
		"kart": game.selected_kart, "driver": game.selected_driver, "difficulty": game.difficulty,
		"race_seed": game.race_seed, "applied_setup": applied_setup.duplicate(true),
		"vehicle_factors": game.kart_factors.duplicate(true),
		"simulated_seconds": game.elapsed, "steps": frame, "checkpoints": game.checkpoint_index,
		"recurrent_hitch_seconds": 0.1 if recurrent_hitches else 0.0,
		"hitch_step_interval": 17 if recurrent_hitches else 0,
		"physics_owner": "same production controller and bounded internal substeps",
		"resets": game.reset_count, "wall_contacts": game.wall_contacts, "real_movement_metres_excluding_rescues": path_metres,
		"lap_coordinate_length": game.track_length, "maximum_progress": maximum_progress,
		"loops_completed": game.loop_count, "sections": sections_seen, "rivals": [],
		"static_memory_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		"script_step_ms": _timing_summary(), "device_performance": "NOT_MEASURED"}
	for index in range(game.opponents.size()):
		report.rivals.append({"kart": game.opponents[index].kart_style,
			"distance": game.opponent_distances[index], "loops": game.opponents[index].get_meta(&"lumo_completed_loops", 0),
			"landings": game.opponents[index].get_meta(&"lumo_flight_landings", 0),
			"flight_rescues": game.opponents[index].get_meta(&"lumo_flight_rescues", 0)})
	if is_instance_valid(game.reference_runtime):
		var runtime: Variant = game.reference_runtime
		report.events = runtime.evidence.duplicate(true)
		report.measured_reference_mps = runtime.measured_normal_mps
		report.measured_peak_mps = runtime.measured_peak_mps
		report.measured_peak_ratio = runtime.measured_peak_ratio
		report.speed_measurement = {"normal_samples": runtime._reference_samples,
			"normal_speed_sample": runtime.normal_speed_sample.duplicate(true),
			"formula": "maximum real position displacement / simulation delta; peak / measured normal maximum",
			"reference_settle_seconds": runtime.REFERENCE_SETTLE_SECONDS,
			"reference_conditions": "same vehicle and factors; uninterrupted ordinary road; no boost, hit, flight, rescue or authored ramp; settled near normal top speed; straight, near-level surface",
			"peak_zone": RULES.data(game.world).get("speed_zone", {}).duplicate(true),
			"excluded": "rescue, restore and flight displacement"}
		_require(absf(float(runtime.measured_peak_ratio) - float(runtime.measured_peak_mps) / maxf(0.01, float(runtime.measured_normal_mps))) < 0.000001,
			id + ": reported speed ratio equals the final measured numerator and denominator")
		for index in range(game.opponents.size()):
			var attempts: int = 0
			var valid_landings: int = 0
			for event: Dictionary in runtime.evidence:
				if int(event.get("actor", -1)) == index and str(event.event) == "rival_spatial_takeoff":
					attempts += 1
				if int(event.get("actor", -1)) == index and str(event.event) == "rival_spatial_landing" and str(event.get("classification", "")) == PRECISION.LANDING_ZONE:
					valid_landings += 1
			var jump: Dictionary = RULES.data(game.world).precision_jump
			var cleared_landing: float = float(jump.take_off) + float(jump.landing_max) + 2.0
			var passed_jumps: int = maxi(0, floori((game.opponent_distances[index] - cleared_landing) / game.track_length) + 1)
			report.rivals[index]["recorded_spatial_launches"] = attempts
			report.rivals[index]["recorded_valid_landings"] = valid_landings
			_require(attempts >= passed_jumps, id + ": rival %d physically launches on every completed jump passage" % index)
			_require(valid_landings >= passed_jumps, id + ": rival %d reaches the landing deck on every completed jump passage" % index)
		if id == "tiefenrausch":
			_require(int(game.loop_count) >= 2, "Tiefenrausch: continuous loop on both laps")
			_require(float(runtime.measured_normal_mps) > 1.0, "Tiefenrausch: measured ordinary reference speed")
			_require(float(runtime.measured_peak_ratio) >= 4.97 and float(runtime.measured_peak_ratio) <= 5.03,
				"Tiefenrausch: actual movement reaches five times measured reference")
	reports.append(report)
	_write(output.path_join(id + "_race.json"), report)
	await _capture(id + "_finish")
	print("[ReferenceRuntime] race " + JSON.stringify({"track": id, "finished": game.finished, "seconds": game.elapsed, "checkpoints": game.checkpoint_index, "resets": game.reset_count}))


func _pose(at: float, lane: float, speed: float, seconds: float = 0.0) -> void:
	game.distance = at
	game.previous_road_distance = at
	game.checkpoint_index = floori(at / (game.track_length / 8.0))
	game.player.transform = Transform3D(game.world.frame(at), game.world.position_at(at, lane) + game.world.frame(at).y * 0.035)
	game.player.position.y += game.world.ramp_height(at)
	game.player_heading = game._heading(at)
	game.lane = lane
	game.speed = speed
	game.physical_velocity = game.world.surface_velocity(game.world.sample_road(game.player.position, at), -game.player.basis.z, speed)
	game.elapsed = seconds
	game.airborne = false
	game.spatial_flight = {}
	game.precision_kicker = {}
	game.loop_state.active = false
	game.boost_time = 0.0
	game.shield_time = 0.0
	game.player_grace_time = 0.0
	game.reference_runtime.previous_positions.clear()
	game.reference_runtime.previous_sample_valid = false
	game.reference_runtime.last_seconds = seconds
	game.reference_runtime.contact_cooldowns.clear()
	game._update_hud()
	game._update_camera(STEP, true)


func _reference_views(id: String) -> void:
	# Staged review images remain separate from the uninterrupted race video.
	game.finished = false
	game.finish_cine_left = 0.0
	game.racing = true
	game.paused = false
	game.modal.hide()
	var cameras: Array[Dictionary] = []
	for motif: Dictionary in RULES.data(game.world).get("camera_motifs", []):
		var d: float = float(motif.distance)
		_pose(d, 0.0, 0.0, 0.6)
		game.reference_runtime.advance_race(game, STEP)
		await _capture("reference_" + str(motif.ref) + "_race_camera")
		var chase: Transform3D = game.camera.transform
		var frame: Basis = game.world.frame(d)
		var focus: Vector3 = game.player.position + frame.y * 1.0
		game.camera.position = focus + frame.z * 10.0 + frame.x * 6.0 + frame.y * 5.5
		game.camera.look_at(game.race_root.to_global(focus - frame.z * 6.0), frame.y)
		await _capture("reference_" + str(motif.ref) + "_review_camera")
		cameras.append({"ref": motif.ref, "road_distance": d,
			"race_camera": chase, "review_camera": game.camera.transform,
			"classification": "staged engine view; not a driven success-state proof"})
	_write(output.path_join(id + "_reference_cameras.json"), {"views": cameras})


func _states() -> void:
	for entry: Dictionary in [
		{"name": "precision_valid", "speed": 42.0, "lane": 0.0, "expected": PRECISION.LANDING_ZONE},
		{"name": "precision_valid_offset", "speed": 39.0, "lane": -1.6, "expected": PRECISION.LANDING_ZONE},
		{"name": "precision_short", "speed": 18.0, "lane": 0.0, "expected": PRECISION.LANDING_SHORT},
		{"name": "precision_long", "speed": 75.0, "lane": 0.0, "expected": PRECISION.LANDING_LONG},
		{"name": "precision_side", "speed": 42.0, "lane": 6.4, "expected": PRECISION.LANDING_SIDE}]:
		await _start("tiefenrausch")
		var kicker: Dictionary = RULES.data(game.world).precision_jump
		_pose(float(kicker.take_off) - 0.35, float(entry.lane), float(entry.speed))
		fixture_speed = float(entry.speed)
		fixture_lane = float(entry.lane)
		await _fixture(str(entry.name), 300)
		_require(str(game.last_precision_landing) == str(entry.expected), str(entry.name) + ": actual landing classification " + str(entry.expected))
		var expected_valid: bool = str(entry.expected) == PRECISION.LANDING_ZONE
		_require((int(game.reset_count) == 0) == expected_valid, str(entry.name) + ": safe rescue only for invalid landing")
		var events: Array = game.reference_runtime.evidence
		for event: Dictionary in events:
			if str(event.event) == "spatial_landing":
				var predicted: Vector3 = event.launch_forecast.position
				var actual: Vector3 = event.actual_position
				_require(predicted.distance_to(actual) < 0.15, str(entry.name) + ": actual flight matches approach forecast")
	await _start("tiefenrausch")
	var loop: Dictionary = RULES.data(game.world).loop
	_pose(float(loop.start) - 1.0, 0.0, 20.0)
	fixture_speed = 20.0
	await _fixture("loop_insufficient_entry_speed", 90)
	_require(game.reset_count > 0, "Loop insufficient entry speed has a safe restart")
	await _start("tiefenrausch")
	loop = RULES.data(game.world).loop
	_pose(float(loop.start) - 1.0, 0.0, RULES.reference_speed(game.kart_factors) * 5.0)
	await _fixture("loop_complete_with_100ms_hitch", 540, true)
	_require(game.loop_count == 1, "Full actual loop traversal, including delayed frame")
	await _water_fixtures()
	await _shark_fixtures()
	await _rival_approaches()
	await _harbor_fixtures()


func _rival_approaches() -> void:
	for id: String in ["apex_lagune", "tiefenrausch"]:
		await _start(id)
		_pose(5.0, 0.0, 0.0)
		fixture_speed = 0.0
		var kicker: Dictionary = RULES.data(game.world).precision_jump
		for index in range(game.opponents.size()):
			var at: float = float(kicker.take_off) - 105.0 - float(index) * 9.0
			var lateral: float = float(index % 3 - 1) * 2.1
			var rival: Node3D = game.opponents[index]
			rival.transform = game.world.reset_transform(at, lateral)
			rival.set_motion(35.0, 0.0, false, false)
			game.opponent_distances[index] = at
			game.opponent_lanes[index] = lateral
			game.opponent_headings[index] = game._heading(at)
		# The human remains before the start while all five computer karts
		# drive their real approach, traffic decisions and flight controller.
		await _fixture(id + "_five_rival_approaches", 1200, false, 0)
		for index in range(game.opponents.size()):
			var launches: int = 0
			var outcomes: int = 0
			var valid_landings: int = 0
			for event: Dictionary in game.reference_runtime.evidence:
				if int(event.get("actor", -1)) != index:
					continue
				launches += 1 if str(event.event) == "rival_spatial_takeoff" else 0
				outcomes += 1 if str(event.event) in ["rival_spatial_landing", "shark_contact", "rival_spatial_reset"] else 0
				if str(event.event) == "rival_spatial_landing" and str(event.get("classification", "")) == PRECISION.LANDING_ZONE:
					valid_landings += 1
			_require(launches > 0 and outcomes > 0, "%s: rival %d completes a physical jump attempt" % [id, index])
			_require(valid_landings > 0, "%s: rival %d reaches the actual landing deck through its own approach" % [id, index])


func _harbor_fixtures() -> void:
	var route_results: Array[Dictionary] = []
	for fast: bool in [true, false]:
		await _start("apex_lagune")
		var fork: Dictionary = RULES.data(game.world).fork
		var route_lane: float = float(fork.fast_lane if fast else fork.safe_lane)
		_pose(float(fork.start) - 45.0, route_lane, 40.0)
		fixture_lane = route_lane
		var name: String = "harbor_inner_route" if fast else "harbor_outer_route"
		await _fixture(name, 900, false, -1, float(fork.end) + 12.0)
		_require(game.previous_road_distance >= float(fork.end) + 12.0, name + ": actual common exit reached")
		_require(game.reset_count == 0 and game.wall_contacts == 0, name + ": clean complete route")
		route_results.append({"route": "inner" if fast else "outer", "seconds": game.elapsed,
			"lane": route_lane, "resets": game.reset_count, "wall_contacts": game.wall_contacts})
	_require(float(route_results[0].seconds) + 0.05 < float(route_results[1].seconds),
		"Harbor: clean inner route earns a measured time advantage at the same entry speed")
	_write(output.path_join("harbor_route_comparison.json"), {"same_vehicle": game.selected_kart,
		"difficulty": game.difficulty, "race_seed": game.race_seed, "entry_mps": 40.0,
		"common_start_lead_m": 45.0, "common_exit_after_m": 12.0, "actual_physics": true, "routes": route_results})
	await _start("apex_lagune")
	var fork: Dictionary = RULES.data(game.world).fork
	_pose(float(fork.start) + 48.0, float(fork.fast_lane), 32.0)
	fixture_lane = float(fork.safe_lane)
	fixture_lane_switch_time = 1.2
	fixture_lane_after = float(fork.fast_lane)
	await _fixture("harbor_late_lane_change_contact", 300)
	_require(_has_event("harbor_island_contact"), "Harbor: attempting to cross the physical island has an actual consequence")
	_require(game.reset_count == 0 and game.speed > 10.0, "Harbor: contact permits controlled recovery on the original route")


func _fixture(name: String, steps: int, hitch: bool = false, follow_rival: int = -1, stop_distance: float = INF) -> void:
	if follow_rival >= 0:
		_rival_review_camera(follow_rival)
	await _capture(name + "_before")
	var midpoint: int = steps / 2
	var clip_dir: String = output.path_join("clips").path_join(name)
	DirAccess.make_dir_recursive_absolute(clip_dir)
	var clip_frames: int = 0
	var captured_events: int = game.reference_runtime.evidence.size()
	var loop_samples: Array[Dictionary] = []
	var loop_views: Dictionary = {}
	var flight_view: bool = false
	var actual_steps: int = 0
	var path_metres: float = 0.0
	var previous: Vector3 = game.player.position
	var previous_resets: int = game.reset_count
	for tick in range(steps):
		_tick(hitch and tick == 12)
		actual_steps += 1
		if game.reset_count == previous_resets:
			path_metres += game.player.position.distance_to(previous)
		previous = game.player.position
		previous_resets = game.reset_count
		if follow_rival >= 0:
			_rival_review_camera(follow_rival)
		if tick % 4 == 0:
			var captured: bool = await _video_frame_to(clip_dir, clip_frames + 1)
			if captured:
				clip_frames += 1
		elif tick % 60 == 0:
			await process_frame
		if game.loop_state.active:
			loop_samples.append({"time": game.elapsed, "progress": game.loop_state.progress,
				"position": game.player.position, "up": game.player.basis.y, "speed": game.speed})
			var stage: int = floori(game.loop_state.progress * 8.0)
			if not loop_views.has(stage):
				loop_views[stage] = true
				await _capture(name + "_loop_%02d" % stage)
		if not flight_view and not game.spatial_flight.is_empty() and game.air_time >= 0.40:
			flight_view = true
			await _capture(name + "_airborne")
		var events: Array = game.reference_runtime.evidence
		for event_index in range(captured_events, events.size()):
			var event: Dictionary = events[event_index]
			if int(event.get("actor", -1)) == -1 and str(event.event) in ["shark_contact", "shark_safe_reset", "ring_pass", "spatial_landing", "water_contact", "loop_entry", "loop_exit", "harbor_island_contact"]:
				await _capture(name + "_event_%03d_" % event_index + str(event.event))
		captured_events = events.size()
		if tick == midpoint:
			await _capture(name + "_during")
		if game.previous_road_distance >= stop_distance:
			break
	await _capture(name + "_after")
	var report: Dictionary = {"name": name, "kind": "explicit_approach_fixture_then_physics",
		"kart": game.selected_kart, "difficulty": game.difficulty, "race_seed": game.race_seed,
		"resets": game.reset_count, "loop_count": game.loop_count, "distance": game.distance,
		"wall_contacts": game.wall_contacts, "actual_steps": actual_steps,
		"real_movement_metres_excluding_rescues": path_metres,
		"landing": game.last_precision_landing, "events": game.reference_runtime.evidence.duplicate(true),
		"loop_samples": loop_samples, "clip_frames": clip_frames,
		"image_capture_available": DisplayServer.get_name() != "headless",
		"camera": "rival review chase camera" if follow_rival >= 0 else "normal player race camera",
		"hitch_seconds": 0.1 if hitch else 0.0}
	_write(clip_dir.path_join("video.json"), {"fps": VIDEO_FPS, "width": 1280, "height": 720,
		"frames": clip_frames, "image_capture_available": DisplayServer.get_name() != "headless",
		"mode": "deterministic_input_replay" if DisplayServer.get_name() != "headless" else "headless_physics_only",
		"measured_device_fps": false,
		"classification": "explicit approach fixture then genuine input-controlled physics",
		"camera": "rival review chase camera" if follow_rival >= 0 else "normal player race camera",
		"scenario": name, "hitch_seconds": 0.1 if hitch else 0.0,
		"nominal_seconds": float(actual_steps) * STEP,
		"simulated_seconds": float(actual_steps) * STEP + (0.1 - STEP if hitch and actual_steps > 12 else 0.0)})
	reports.append(report)
	_write(output.path_join(name + ".json"), report)


func _rival_review_camera(index: int) -> void:
	var kart: Node3D = game.opponents[index]
	game.camera.position = kart.position + kart.basis.z * 8.5 + Vector3.UP * 4.0
	game.camera.look_at(game.race_root.to_global(kart.position - kart.basis.z * 9.0 + Vector3.UP * 1.0), Vector3.UP)


func _water_fixtures() -> void:
	for active: bool in [false, true]:
		await _start("apex_lagune")
		var zone: Dictionary = RULES.data(game.world).water_window
		var index: int = 1
		var time: float = 0.0
		for sample in range(720):
			if bool(RULES.water_state(zone, sample * 0.01, index).active) == active:
				time = sample * 0.01
				break
		_pose(float(zone.plane) - 1.0, 0.0, 32.0, time)
		fixture_lane = 0.0
		fixture_speed = 32.0
		await _fixture("water_active" if active else "water_clear", 120)
		var hit: bool = _has_event("water_contact")
		_require(hit == active, "Water visual state and actual contact agree")


func _shark_fixtures() -> void:
	for want_hit: bool in [false, true]:
		await _start("apex_lagune")
		var bay: Dictionary = RULES.data(game.world).shark_bay
		var kicker: Dictionary = game.world.action.kickers[0]
		var speed: float = 30.0 if want_hit else 42.0
		var phase: float = _find_shark_phase(kicker, speed, want_hit)
		_require(phase >= 0.0, "A physically possible shark state exists: " + str(want_hit))
		_pose(float(kicker.take_off) - 0.35, 0.0, speed, maxf(0.0, phase - 0.35 / speed))
		fixture_ignore_shark = true
		fixture_speed = speed
		fixture_lane = 0.0
		await _fixture("shark_hit_and_safe_recovery" if want_hit else "shark_ring_success", 480)
		_require(_has_event("shark_contact") == want_hit, "Shark contact matches visible swept mouth")
		if want_hit:
			var hits: int = 0
			for event: Dictionary in game.reference_runtime.evidence:
				if str(event.event) == "shark_contact" and int(event.get("actor", -1)) == -1:
					hits += 1
			_require(hits == 1, "One failed approach cannot create an unavoidable repeat attack")
			_require(float(game.previous_road_distance) > float(bay.gap_end), "Shark rescue permits continuing on the safe shore")
		else:
			_require(_has_event("ring_pass"), "Successful shark passage crosses the real fire-ring plane")
			_require(game.last_precision_landing == PRECISION.LANDING_ZONE, "Shark success reaches the actual landing deck")


func _find_shark_phase(kicker: Dictionary, speed: float, want_hit: bool) -> float:
	var lip: float = float(kicker.take_off)
	var origin: Vector3 = game.world.position_at(lip) + Vector3.UP * (float(kicker.height) + 0.035)
	var velocity: Vector3 = PRECISION.spatial_launch_velocity(-game.world.frame(lip).z * speed, game.world.frame(lip), kicker)
	var rotation: Basis = game.world.frame(float(RULES.data(game.world).shark_bay.attack_distance)).inverse()
	for phase_index in range(720):
		var phase: float = phase_index * 0.01
		var hit: bool = false
		var previous: Vector3 = origin + Vector3.UP * 0.8
		for tick in range(1, 121):
			var t: float = tick * STEP
			var next: Vector3 = PRECISION.spatial_position(origin, velocity, float(kicker.flight_gravity), t) + Vector3.UP * 0.8
			var state: Dictionary = RULES.shark_state(RULES.data(game.world).shark_bay, phase + t)
			if bool(state.active) and RULES.swept_contact(rotation * previous, rotation * next,
				rotation * game.reference_runtime._mouth_at(phase + t - STEP), rotation * game.reference_runtime._mouth_at(phase + t),
				Vector3(1.6, 1.25, 0.62) + Vector3.ONE * RULES.CONTACT_RADIUS):
				hit = true
			previous = next
		if hit == want_hit:
			return phase
	return -1.0


func _has_event(name: String) -> bool:
	for event: Dictionary in game.reference_runtime.evidence:
		if str(event.event) == name and int(event.get("actor", -1)) == -1:
			return true
	return false


func _capture(name: String) -> bool:
	await process_frame
	if DisplayServer.get_name() == "headless":
		return false
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	_require(not picture.is_empty(), name + ": rendered framebuffer is available")
	if not picture.is_empty():
		var saved: bool = picture.save_png(output.path_join(name + ".png")) == OK
		_require(saved, name + ": image saved")
		if not saved:
			return false
		var facts: Dictionary = {
			"image": name + ".png", "track": game.track_id,
			"simulated_elapsed": game.elapsed, "road_distance": game.previous_road_distance,
			"pixels": [picture.get_width(), picture.get_height()],
			"window_pixels": [root.size.x, root.size.y],
			"graphics_profile": game.graphics_profile, "low_detail_geometry": game.world.low_detail,
			"renderer": RenderingServer.get_current_rendering_method(),
			"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"objects": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			"static_memory_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
			"camera_transform": game.camera.global_transform,
			"camera_fov": game.camera.fov,
			"camera_player_distance_m": game.camera.global_position.distance_to(game.player.global_position),
			"player_transform": game.player.global_transform,
			"render_cost_counters_only": true, "device_frame_time_measurement": false,
		}
		rendered_frames.append(facts)
		_write(output.path_join(name + "_frame.json"), facts)
		return true
	return false


func _video_frame() -> void:
	var captured: bool = await _video_frame_to(video, video_frame + 1)
	if captured:
		video_frame += 1


func _video_frame_to(directory: String, index: int) -> bool:
	await process_frame
	if DisplayServer.get_name() == "headless":
		return false
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	_require(not picture.is_empty(), "Video frame %d: rendered framebuffer is available" % index)
	if picture.is_empty():
		return false
	var saved: bool = picture.save_jpg(directory.path_join("frame_%06d.jpg" % index), 0.90) == OK
	_require(saved, "Video frame %d: image saved in %s" % [index, directory])
	return saved


func _timing_summary() -> Dictionary:
	if frame_times.is_empty():
		return {}
	frame_times.sort()
	return {"samples": frame_times.size(), "median": frame_times[frame_times.size()/2],
		"p95": frame_times[mini(frame_times.size()-1, floori(frame_times.size()*0.95))],
		"max": frame_times[-1], "meaning": "CPU time for manually advanced scripted physics and vehicle animation; not rendering FPS"}


func _write(path: String, value: Dictionary) -> void:
	var handle := FileAccess.open(path, FileAccess.WRITE)
	if handle == null:
		_require(false, "Cannot write evidence " + path)
		return
	handle.store_string(JSON.stringify(value, "\t"))
