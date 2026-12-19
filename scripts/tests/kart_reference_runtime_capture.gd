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
const CATALOG_REVIEW = preload("res://scripts/tests/kart_catalog_review_plan.gd")
const ROAD_SURFACES = preload("res://scripts/games/kart_road_surfaces.gd")
const SECTION_TIMING = preload("res://scripts/tests/kart_section_timing.gd")
const INPUT_DRIVER = preload("res://scripts/tests/kart_reference_input_driver.gd")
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
var start_capture_counts: Dictionary = {}
var captured_image_names: Dictionary = {}
var fixture_speed: float = -1.0
var fixture_lane: float = INF
var fixture_lane_switch_time: float = INF
var fixture_lane_after: float = INF
var fixture_ignore_shark: bool = false
var fixture_drift_requested: bool = false
var fixture_drift_release_time: float = INF
var fixture_drift_release_distance: float = INF
var fixture_drift_release: Dictionary = {}
var frame_times: Array[float] = []
var rendered_frames: Array[Dictionary] = []
var applied_setup: Dictionary = {}
var input_driver: Variant
var _seen_events: int = 0
var _last_animation_step: Array[Dictionary] = []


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
		"water_and_drift":
			await _water_fixtures()
			await _coast_drift_fixture()
		"bay":
			await _shark_fixtures()
		"precision_heading":
			await _precision_heading_fixtures()
		"harbor":
			await _harbor_fixtures()
		"rivals":
			await _rival_approaches()
		"rival_lod_probe":
			# One real tick per world diagnoses camera/LOD order only. The
			# existing rivals/states cases retain all 1200-step jump assertions.
			await _rival_approaches(true)
		_:
			# A named legacy course permits an isolated diagnostic replay. The
			# existing --part=legacy acceptance still drives all eighteen worlds.
			if CATALOG_REVIEW.has(part):
				await _race(part)
			else:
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
	if part == "rival_lod_probe" and failures.is_empty():
		print("REFERENCE_RIVAL_LOD_CAMERA_OK")
	print("[ReferenceRuntime] PASS" if failures.is_empty() else "[ReferenceRuntime] FAIL")
	await create_timer(0.12).timeout
	quit(0 if failures.is_empty() else 1)


func _requested_setup() -> Dictionary:
	return {"kart": test_kart, "difficulty": test_difficulty, "race_seed": test_seed, "driver": "fox"}


func _start(id: String) -> void:
	if "--max-tuning" in OS.get_cmdline_user_args():
		var workshop = game._ensure_workshop()
		workshop.save_enabled = false
		workshop.levels[test_kart] = {}
		for part in workshop.PARTS:
			workshop.levels[test_kart][part.id] = workshop.MAX_LEVEL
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
	fixture_drift_requested = false
	fixture_drift_release_time = INF
	fixture_drift_release_distance = INF
	fixture_drift_release.clear()
	_seen_events = 0
	input_driver = INPUT_DRIVER.new(game)
	frame_times.clear()
	game._update_camera(STEP, true)
	game._update_hud()
	game._update_item_hud(0.0)
	var start_index: int = int(start_capture_counts.get(id, 0))
	var start_name: String = id + "_start" if start_index == 0 else id + "_start_%02d" % start_index
	start_capture_counts[id] = start_index + 1
	await _capture(start_name)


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


func _tick(hitch: bool = false, follow_rival: int = -1) -> void:
	_pilot()
	var dt: float = 0.1 if hitch else STEP
	var began: int = Time.get_ticks_usec()
	game._physics_process(dt)
	# Physics restores the normal player camera. Choose the explicit review
	# view before the sole actor animation/LOD tick that uses that camera.
	if follow_rival >= 0:
		_rival_review_camera(follow_rival)
	# Vehicle animation normally lives in _process. Advance that same owner
	# by simulated time while the accelerated test drives physics manually.
	var actors: Array = [game.player]
	actors.append_array(game.opponents)
	var animation_before: Array[float] = []
	for actor in actors:
		animation_before.append(float(actor.animation_time))
	game.player._process(dt)
	for rival in game.opponents:
		rival._process(dt)
	_last_animation_step.clear()
	for index in range(actors.size()):
		_last_animation_step.append({"actor": index - 1, "requested_delta": dt,
			"observed_delta": float(actors[index].animation_time) - animation_before[index]})
	frame_times.append(float(Time.get_ticks_usec() - began) / 1000.0)


func _pilot() -> void:
	var released: Dictionary = input_driver.drive({
		"alternate": "--alternate" in OS.get_cmdline_user_args(),
		"speed": fixture_speed, "lane": fixture_lane,
		"lane_switch_time": fixture_lane_switch_time, "lane_after": fixture_lane_after,
		"ignore_shark": fixture_ignore_shark, "drift_requested": fixture_drift_requested,
		"drift_release_time": fixture_drift_release_time,
		"drift_release_distance": fixture_drift_release_distance})
	if not released.is_empty():
		fixture_drift_requested = false
		fixture_drift_release = released


func _race(id: String, recurrent_hitches: bool = false) -> void:
	await _start(id)
	var section_timing = SECTION_TIMING.new()
	section_timing.begin(RULES.data(game.world).get("sections", []), float(game.track_length), float(game.distance), float(game.elapsed))
	var catalog_plan: Dictionary = CATALOG_REVIEW.plan(game.world)
	var catalog_views: Dictionary = {}
	var material_target: Dictionary = _catalog_material_target(id, catalog_plan)
	var material_view: Dictionary = {}
	for detail: String in catalog_plan.errors:
		_require(false, id + ": catalog review plan: " + detail)
	var frame: int = 0
	var path_metres: float = 0.0
	var previous: Vector3 = game.player.position
	var previous_resets: int = 0
	var sections_seen: Dictionary = {}
	var loop_views: Dictionary = {}
	var maximum_progress: float = 0.0
	while not game.finished and frame < MAX_RACE_STEPS:
		var before_progress: float = float(game.distance)
		var before_road: float = fposmod(float(game.previous_road_distance), float(game.track_length))
		var before_resets: int = int(game.reset_count)
		var before_seconds: float = float(game.elapsed)
		_tick(recurrent_hitches and frame % 17 == 8)
		section_timing.observe(before_progress, float(game.distance), before_seconds, float(game.elapsed), before_resets == int(game.reset_count))
		frame += 1
		# The section-entry view cannot establish whether the inverted crown
		# remains readable. Capture the first real traversal with the unchanged
		# chase camera; this never places or rotates a vehicle for the picture.
		if id == "tiefenrausch" and game.loop_state.active and float(game.distance) < float(game.track_length):
			var stage: int = clampi(floori(float(game.loop_state.progress) * 8.0), 0, 7)
			if not loop_views.has(stage):
				var name: String = id + "_driven_loop_%02d" % stage
				var saved: bool = await _capture(name)
				loop_views[stage] = {"progress": game.loop_state.progress,
					"elapsed": game.elapsed, "position": game.player.position,
					"vehicle_up": game.player.basis.y, "speed_mps": game.speed,
					"resets": game.reset_count, "image_captured": saved,
					"screenshot": name + ".png" if saved else "",
					"classification": "first actual loop traversal; unchanged gameplay chase camera"}
		for view: Dictionary in catalog_plan.views:
			if not catalog_views.has(view.key) and CATALOG_REVIEW.crossed(view,
					before_progress, float(game.distance), float(game.track_length),
					before_resets == int(game.reset_count)):
				var observed: Dictionary = view.duplicate(true)
				observed["actual_road_distance"] = float(game.previous_road_distance)
				observed["actual_unwrapped_distance"] = float(game.distance)
				observed["simulated_elapsed"] = float(game.elapsed)
				observed["resets"] = int(game.reset_count)
				observed["camera_transform"] = game.camera.global_transform
				observed["classification"] = "actual first forward passage; unchanged gameplay chase camera"
				var captured: bool = await _capture(str(view.screenshot_stem))
				observed["image_captured"] = captured
				observed["screenshot"] = str(view.screenshot_stem) + ".png" if captured else ""
				observed["image_capture_available"] = DisplayServer.get_name() != "headless"
				catalog_views[view.key] = observed
		if not material_target.is_empty() and material_view.is_empty():
			var current_road: float = fposmod(float(game.previous_road_distance), float(game.track_length))
			# Initial negative grid coordinates wrap near track_length without a forward ice passage.
			if before_progress > 0.0 and float(game.distance) > before_progress \
					and before_progress < float(game.track_length) and before_resets == int(game.reset_count) \
					and before_road < float(material_target.target_m) and current_road >= float(material_target.target_m) \
					and current_road < float(material_target.end_m):
				material_view = await _capture_catalog_material(id, material_target)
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
					var section_id: String = str(section.id)
					var capture_name: String = id + "_" + section_id
					if section_id in ["start", "finish"]:
						capture_name = id + "_section_" + section_id
					var captured: bool = await _capture(capture_name)
					sections_seen[section.id] = {"elapsed": game.elapsed, "camera_position": game.camera.global_position,
						"road_distance": game.previous_road_distance, "image_captured": captured,
						"screenshot": capture_name + ".png" if captured else ""}
		if frame % 1800 == 0:
			print("[ReferenceRuntime] %s t=%.1f d=%.1f cp=%d speed=%.2f resets=%d" % [id, game.elapsed, game.distance, game.checkpoint_index, game.speed, game.reset_count])
	if bool(catalog_plan.supported):
		_require(catalog_views.size() == 2, id + ": both actual catalog review passages reached")
		if DisplayServer.get_name() != "headless":
			for key: String in catalog_views:
				_require(bool(catalog_views[key].image_captured), id + ": actual catalog " + key + " view saved")
	if id == "winter_sprint":
		_require(not material_view.is_empty(), "Winter-Sprint: actual first-lap ice surface passage reached")
		if DisplayServer.get_name() != "headless" and not material_view.is_empty():
			_require(bool(material_view.image_captured), "Winter-Sprint: actual ice and dry lane image saved")
	_require(game.finished, id + ": complete two-lap race")
	_require(int(game.checkpoint_index) == 8 * game.race_laps(), id + ": all ordered gates for every lap")
	if COURSES.has(id):
		_require(game.reset_count == 0, id + ": clean whole race without an unscheduled rescue")
	var report: Dictionary = {"track": id, "kind": "whole_race_input_only", "finished": game.finished,
		"kart": game.selected_kart, "driver": game.selected_driver, "difficulty": game.difficulty,
		"race_seed": game.race_seed, "applied_setup": applied_setup.duplicate(true),
		"pilot_source": "scripts/tests/kart_reference_input_driver.gd",
		"pilot_decisions": input_driver.decisions.duplicate(true),
		"vehicle_factors": game.kart_factors.duplicate(true),
		"simulated_seconds": game.elapsed, "steps": frame, "checkpoints": game.checkpoint_index,
		"recurrent_hitch_seconds": 0.1 if recurrent_hitches else 0.0,
		"hitch_step_interval": 17 if recurrent_hitches else 0,
		"physics_owner": "same production controller and bounded internal substeps",
		"resets": game.reset_count, "wall_contacts": game.wall_contacts, "real_movement_metres_excluding_rescues": path_metres,
		"lap_coordinate_length": game.track_length, "maximum_progress": maximum_progress,
		"loops_completed": game.loop_count, "sections": sections_seen, "loop_views": loop_views, "rivals": [],
		"catalog_review_plan": catalog_plan, "catalog_views": catalog_views,
		"catalog_material_view": material_view,
		"section_timing": section_timing.report(), "track_revision": str(RULES.data(game.world).get("revision", "not_reference_course")),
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
		var alternate := "--alternate" in OS.get_cmdline_user_args()
		report["alternate"] = alternate
		report["max_tuning"] = "--max-tuning" in OS.get_cmdline_user_args()
		for lap in 2:
			_require(runtime.completed_passages.has(Vector2i(-1,lap)) == alternate, id + ": selected player route lap %d" % lap)
			if id == "tiefenrausch":
				for i in game.opponents.size():
					if game.opponents[i].animal == "otter" and game.opponent_distances[i] >= lap*game.track_length + game.world.get_meta("kart_route").end:
						_require(runtime.completed_passages.has(Vector2i(i,lap)), "Milo drove the service tunnel continuously")
					if game.opponents[i].animal == "rabbit":
						_require(not runtime.completed_passages.has(Vector2i(i,lap)), "Nova took the main route")
		report.measured_reference_mps = runtime.measured_normal_mps
		report.measured_peak_mps = runtime.measured_peak_mps
		report.measured_peak_ratio = runtime.measured_peak_ratio
		report.speed_measurement = runtime.speed_measurement_report()
		report.speed_measurement["normal_samples"] = runtime._reference_samples
		report.speed_measurement["reference_conditions"] = "same vehicle and factors; sustained ordinary unmodified straight, near-level surface; authored ramps excluded"
		report.speed_measurement["peak_zone"] = RULES.data(game.world).get("speed_zone", {}).duplicate(true)
		report.speed_measurement["excluded"] = "rescue, restore and flight displacement"
		_require(absf(float(runtime.measured_peak_ratio) - float(runtime.measured_peak_mps) / maxf(0.01, float(runtime.measured_normal_mps))) < 0.000001,
			id + ": reported speed ratio equals the final measured numerator and denominator")
		for index in range(game.opponents.size()):
			var attempts: int = 0
			var valid_landings: int = 0
			var pier_laps := {}
			for event: Dictionary in runtime.evidence:
				if event.get("actor", -1) == index and event.event == "branch_crossing" and event.route == "pier":
					pier_laps[event.lap] = true
				if int(event.get("actor", -1)) == index and str(event.event) == "rival_spatial_takeoff":
					attempts += 1
				if int(event.get("actor", -1)) == index and str(event.event) == "rival_spatial_landing" and str(event.get("classification", "")) == PRECISION.LANDING_ZONE:
					valid_landings += 1
			var jump: Dictionary = RULES.data(game.world).precision_jump
			var cleared_landing: float = float(jump.take_off) + float(jump.landing_max) + 2.0
			var passed_jumps: int = maxi(0, floori((game.opponent_distances[index] - cleared_landing) / game.track_length) + 1)
			report.rivals[index]["recorded_pier_crossings"] = pier_laps.size()
			if id == "apex_lagune":
				for lap in range(passed_jumps):
					if pier_laps.has(lap):
						passed_jumps -= 1
			report.rivals[index]["recorded_spatial_launches"] = attempts
			report.rivals[index]["recorded_valid_landings"] = valid_landings
			_require(attempts >= passed_jumps, id + ": rival %d physically launches on every completed jump passage" % index)
			_require(valid_landings >= passed_jumps, id + ": rival %d reaches the landing deck on every completed jump passage" % index)
		if id == "tiefenrausch":
			_require(int(game.loop_count) >= 2, "Tiefenrausch: continuous loop on both laps")
			_require(loop_views.size() == 8, "Tiefenrausch: all eight real loop orientations observed")
			if DisplayServer.get_name() != "headless":
				for stage: int in loop_views:
					_require(bool(loop_views[stage].image_captured), "Tiefenrausch: actual loop orientation %d saved" % stage)
			_require(float(runtime.measured_normal_mps) > 1.0, "Tiefenrausch: measured ordinary reference speed")
			_require(float(runtime.measured_peak_ratio) >= 4.97 and float(runtime.measured_peak_ratio) <= 5.03,
				"Tiefenrausch: actual movement reaches five times measured reference")
	reports.append(report)
	_write(output.path_join(id + "_race.json"), report)
	await _capture(id + "_finish")
	print("[ReferenceRuntime] race " + JSON.stringify({"track": id, "finished": game.finished, "seconds": game.elapsed, "checkpoints": game.checkpoint_index, "resets": game.reset_count}))



func _catalog_material_target(id: String, plan: Dictionary) -> Dictionary:
	if id != "winter_sprint":
		return {}
	var matches: Array[Dictionary] = []
	for view: Dictionary in plan.views:
		if str(view.get("feature_id", "")) == "authored_winter_ice":
			matches.append(view.resolved_entry)
	_require(matches.size() == 1, "Winter-Sprint: one actual authored ice band resolves the material view")
	if matches.size() != 1:
		return {}
	var piece: Dictionary = matches[0]
	var params: Dictionary = piece.params
	var first: float = float(piece.start)
	var last: float = float(piece.end)
	var valid: bool = str(piece.type) == "hazard_zone" and str(params.kind) == "ice" \
		and bool(params.get("authored_surface", false)) and params.has("safe_lane") \
		and is_finite(first) and is_finite(last) and last > first + 2.0
	_require(valid, "Winter-Sprint: material view uses the actual finite ice band and dry escape lane")
	if not valid:
		return {}
	return {"target_m": first + minf(8.0, (last - first) * 0.25),
		"start_m": first, "end_m": last, "ice_lane_m": float(piece.lane),
		"ice_width_m": float(params.width), "dry_lane_m": float(params.safe_lane),
		"source": "resolved actual authored_winter_ice track piece"}


func _capture_catalog_material(id: String, target: Dictionary) -> Dictionary:
	# Sample the physical road coordinate, not accumulated race progress.
	# The existing approach photo is before the band and cannot prove its material.
	var at: float = fposmod(float(game.previous_road_distance), float(game.track_length))
	var view: Dictionary = target.duplicate(true)
	view["actual_road_distance"] = at
	view["actual_unwrapped_distance"] = float(game.distance)
	view["simulated_elapsed"] = float(game.elapsed)
	view["resets"] = int(game.reset_count)
	view["player_lane_m"] = float(game.lane)
	view["ice_grip_player"] = ROAD_SURFACES.get_surface_grip(game.world, at, float(target.ice_lane_m), -1)
	view["ice_grip_rival"] = ROAD_SURFACES.get_surface_grip(game.world, at, float(target.ice_lane_m), 0)
	view["dry_grip"] = ROAD_SURFACES.get_surface_grip(game.world, at, float(target.dry_lane_m), -1)
	_require(at >= float(target.start_m) and at < float(target.end_m),
		"Winter-Sprint: the material image is taken inside the actual ice band")
	_require(is_equal_approx(float(view.ice_grip_player), 0.18)
		and is_equal_approx(float(view.ice_grip_rival), 0.18) and is_equal_approx(float(view.dry_grip), 1.0),
		"Winter-Sprint: imaged ice retains shared 0.18 grip beside the dry 1.0 escape lane")
	var node_name: String = "HazardZone_ice_%d" % int(target.start_m)
	var ice_geometry: MeshInstance3D = game.world.get_node_or_null(node_name) as MeshInstance3D
	_require(ice_geometry != null and ice_geometry.mesh != null,
		"Winter-Sprint: the imaged ice has actual production geometry")
	if ice_geometry != null and ice_geometry.mesh != null:
		view["ice_mesh_surfaces"] = ice_geometry.mesh.get_surface_count()
		var material: Material = ice_geometry.material_override
		view["ice_material_class"] = material.get_class() if material != null else ""
		view["ice_shader"] = str((material as ShaderMaterial).shader.resource_path) \
			if material is ShaderMaterial and (material as ShaderMaterial).shader != null else ""
	view["classification"] = "first actual passage inside the authored ice band; unchanged gameplay chase camera and controls"
	var name: String = id + "_catalog_ice_surface"
	var captured: bool = await _capture(name)
	view["image_captured"] = captured
	view["screenshot"] = name + ".png" if captured else ""
	view["image_capture_available"] = DisplayServer.get_name() != "headless"
	return view

func _pose(at: float, lane: float, speed: float, seconds: float = 0.0) -> void:
	game.distance = at
	# Direct section fixtures start between gates. Initialise the validation
	# cursor there so that the first physics tick is not a teleport from zero.
	# Full races do not call _pose during their recorded run.
	var gates = game.rules_regulator
	if gates != null:
		gates.add_racer(0,at)
		while gates.racers[0].next < gates.total_gates() and gates.gate_distance(gates.racers[0].next) <= at:
			gates.racers[0].next += 1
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
	game.reference_runtime.sync_visuals(game)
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
		# _pose synchronises the real visible state without contact or motion.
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
	await _precision_heading_fixtures()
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
	await _coast_drift_fixture()
	await _shark_fixtures()
	await _rival_approaches()
	await _harbor_fixtures()


func _precision_heading_fixtures() -> void:
	for entry: Dictionary in [
		{"name": "precision_heading_left", "degrees": -3.0, "expected": PRECISION.LANDING_ZONE},
		{"name": "precision_heading_right", "degrees": 3.0, "expected": PRECISION.LANDING_ZONE},
		{"name": "precision_heading_side_miss", "degrees": 12.0, "expected": PRECISION.LANDING_SIDE}]:
		await _start("tiefenrausch")
		var kicker: Dictionary = RULES.data(game.world).precision_jump
		var at: float = float(kicker.take_off) - 0.35
		_pose(at, 0.0, 42.0)
		var yaw: float = deg_to_rad(float(entry.degrees))
		game.player_heading = game._heading(at) + yaw
		game.player.basis = game.world.frame(at).rotated(Vector3.UP, yaw)
		var forward: Vector3 = Vector3(-sin(game.player_heading), 0.0, -cos(game.player_heading))
		game.physical_velocity = game.world.surface_velocity(game.world.sample_road(game.player.position, at), forward, 42.0)
		fixture_speed = 42.0
		fixture_lane = 0.0
		game.reference_runtime.sync_visuals(game)
		game._update_camera(STEP, true)
		await _fixture(str(entry.name), 240)
		_require(str(game.last_precision_landing) == str(entry.expected), str(entry.name) + ": heading-sensitive actual landing")
		_require((int(game.reset_count) == 0) == (str(entry.expected) == PRECISION.LANDING_ZONE),
			str(entry.name) + ": only missed opening requires rescue")
		var launch: Dictionary = {}
		var landing: Dictionary = {}
		for event: Dictionary in game.reference_runtime.evidence:
			if str(event.event) == "spatial_takeoff":
				launch = event
			elif str(event.event) == "spatial_landing":
				landing = event
		_require(not launch.is_empty() and not landing.is_empty(), str(entry.name) + ": genuine launch and landing recorded")
		if not launch.is_empty() and not landing.is_empty():
			var predicted: Vector3 = landing.launch_forecast.position
			var actual: Vector3 = landing.actual_position
			var error: float = predicted.distance_to(actual)
			var sideways: float = (launch.velocity as Vector3).dot((game.world.frame(float(kicker.take_off)) as Basis).x)
			_require(absf(sideways) > 0.1, str(entry.name) + ": actual launch retains nonzero lateral motion")
			_require(error < 0.15, str(entry.name) + ": displayed launch forecast matches the actual angled flight")
			var report: Dictionary = reports[-1]
			report.heading_probe = {"requested_approach_degrees": float(entry.degrees),
				"actual_launch_velocity": launch.velocity, "actual_lateral_mps": sideways,
				"forecast_error_metres": error,
				"input_owner": "normal pilot correction and production flight; no airborne pose edits"}
			_write(output.path_join(str(entry.name) + ".json"), report)


func _rival_approaches(lod_probe_only: bool = false) -> void:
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
		if lod_probe_only:
			await _fixture(id + "_rival_lod_probe", 1, false, 0)
			continue
		await _fixture(id + "_five_rival_approaches", 1200, false, 0)
		for index in range(game.opponents.size()):
			var launches: int = 0
			var outcomes: int = 0
			var valid_landings: int = 0
			var pier_laps := {}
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
		# An explicit fixture changes the camera owner. Request its initial
		# LOD selection in the next normal actor tick, without an extra tick.
		game.player.detail_check_time = 0.0
		for rival in game.opponents:
			rival.detail_check_time = 0.0
	else:
		await _capture(name + "_before")
	var midpoint: int = steps / 2
	var clip_dir: String = output.path_join("clips").path_join(name)
	DirAccess.make_dir_recursive_absolute(clip_dir)
	var clip_frames: int = 0
	var captured_events: int = game.reference_runtime.evidence.size()
	var loop_samples: Array[Dictionary] = []
	var loop_views: Dictionary = {}
	var flight_view: bool = false
	var drift_view: bool = false
	var release_view: bool = false
	var catch_review: Dictionary = {}
	var peak_drift_charge: float = 0.0
	var actual_steps: int = 0
	var path_metres: float = 0.0
	var previous: Vector3 = game.player.position
	var previous_resets: int = game.reset_count
	var review_lod_samples: Array[Dictionary] = []
	for tick in range(steps):
		_tick(hitch and tick == 12, follow_rival)
		actual_steps += 1
		if follow_rival >= 0 and tick == 0:
			# This approach image is labelled by its true elapsed time: one
			# production tick, with camera and all actor LODs now consistent.
			await _capture(name + "_before")
		if follow_rival >= 0 and tick in [0, midpoint, steps - 1]:
			review_lod_samples.append(_review_lod_state(follow_rival, tick))
		peak_drift_charge = maxf(peak_drift_charge, float(game.drift_charge))
		if catch_review.is_empty() and game.reference_runtime.holding_player(game.elapsed) and game.reference_runtime.catch_until - game.elapsed <= 0.45:
			var kart_focus: Vector3 = game.player.global_position + Vector3.UP
			var mouth_focus: Vector3 = game.reference_runtime.shark_mouth.global_position
			var kart_screen: Vector2 = game.camera.unproject_position(kart_focus)
			var mouth_screen: Vector2 = game.camera.unproject_position(mouth_focus)
			var rect: Rect2 = root.get_visible_rect().grow(-36.0)
			var centres_visible: bool = rect.has_point(kart_screen) and rect.has_point(mouth_screen) and not game.camera.is_position_behind(kart_focus) and not game.camera.is_position_behind(mouth_focus)
			catch_review = {"time": game.elapsed, "hold_remaining": game.reference_runtime.catch_until - game.elapsed,
				"kart_screen": kart_screen, "mouth_screen": mouth_screen, "both_centres_in_frame": centres_visible,
				"occlusion_approval": "requires inspection of the actual rendered image"}
			_require(centres_visible, "Hit review keeps kart and shark mouth inside the visible frame")
			await _capture(name + "_catch_readable")
		if fixture_drift_requested and not drift_view and game.drift_charge >= game.DRIFT_TIERS[0]:
			drift_view = true
			await _capture(name + "_charged_drift")
		if not fixture_drift_release.is_empty() and not release_view:
			release_view = true
			await _capture(name + "_drift_release")
		if game.reset_count == previous_resets:
			path_metres += game.player.position.distance_to(previous)
		previous = game.player.position
		previous_resets = game.reset_count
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
		"review_lod_samples": review_lod_samples,
		"image_capture_available": DisplayServer.get_name() != "headless",
		"peak_drift_charge": peak_drift_charge, "drift_button_release": fixture_drift_release.duplicate(true),
		"shark_catch_review": catch_review,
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


func _review_lod_state(index: int, tick: int) -> Dictionary:
	var actors: Array[Dictionary] = _vehicle_lod_facts()
	var observed: Dictionary = actors[index + 1]
	_require(game.camera == game.opponents[index].get_viewport().get_camera_3d(),
		"Rival review: renderer and vehicle LOD use the same current camera")
	_require(float(observed.camera_distance_m) < float(observed.near_distance_m) - 2.0,
		"Rival review: followed vehicle is inside its real near-LOD threshold")
	_require(int(observed.production_lod) == 0 and not bool(observed.far_detail),
		"Rival review: the near camera actually selected production LOD0")
	_require(not observed.visible_lod_meshes.is_empty(),
		"Rival review: selected vehicle has visible production geometry")
	for step: Dictionary in _last_animation_step:
		_require(absf(float(step.observed_delta) - float(step.requested_delta)) < 0.000001,
			"Rival review: each actor advanced exactly the requested single animation step")
	for actor: Dictionary in actors:
		for mesh: Dictionary in actor.visible_lod_meshes:
			_require(int(mesh.level) == int(actor.production_lod),
				"Rival review: only the selected production LOD is visible")
	return {"tick": tick, "simulated_elapsed": game.elapsed,
		"followed_rival": index, "camera_transform": game.camera.global_transform,
		"actors": actors, "animation_step_deltas": _last_animation_step.duplicate(true),
		"scope": "Actual production LOD after physics and review-camera selection; not a far-model quality verdict"}


func _vehicle_lod_facts() -> Array[Dictionary]:
	var actors: Array = [game.player]
	actors.append_array(game.opponents)
	var result: Array[Dictionary] = []
	for index in range(actors.size()):
		var actor: Variant = actors[index]
		var production: Variant = actor.production_vehicle
		var observed: Dictionary = {"actor": index - 1, "kart": actor.kart_style,
			"camera_distance_m": game.camera.global_position.distance_to(actor.global_position),
			"actor_transform": actor.global_transform, "far_detail": actor.far_detail,
			"animation_time": actor.animation_time, "production_lod": -1,
			"near_distance_m": 0.0, "far_distance_m": 0.0, "visible_lod_meshes": []}
		if is_instance_valid(production):
			observed.production_lod = production.lod_level
			observed.near_distance_m = production._near_distance
			observed.far_distance_m = production._far_distance
			observed["meshy_lod_paths"] = production.meshy_lod_paths.duplicate()
			for level in range(production._lod_meshes.size()):
				for visual: MeshInstance3D in production._lod_meshes[level]:
					if not is_instance_valid(visual) or not visual.is_visible_in_tree() or visual.mesh == null:
						continue
					var triangles: int = 0
					for surface in range(visual.mesh.get_surface_count()):
						var count: int = visual.mesh.surface_get_array_index_len(surface)
						if count == 0:
							count = visual.mesh.surface_get_array_len(surface)
						triangles += count / 3
					observed.visible_lod_meshes.append({"level": level,
						"node": str(production.get_path_to(visual)),
						"mesh_resource": visual.mesh.resource_path,
						"surfaces": visual.mesh.get_surface_count(), "triangles": triangles})
		result.append(observed)
	return result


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


	await _start("apex_lagune")
	var recovery_zone: Dictionary = RULES.data(game.world).water_window
	var recovery_time: float = -1.0
	for sample in range(720):
		var seconds: float = sample * 0.01
		if str(RULES.water_state(recovery_zone, seconds, 1).phase) == "recovery":
			recovery_time = seconds + 0.02
			break
	_require(recovery_time >= 0.0, "A water recovery phase exists")
	_pose(float(recovery_zone.start) + 8.0, 0.0, 24.0, recovery_time)
	fixture_lane = 0.0
	fixture_speed = 24.0
	var initial_grip: float = RULES.water_grip(game.world, game.previous_road_distance, 0.0, game.elapsed)
	_require(is_equal_approx(initial_grip, 0.74), "Recovery retains actual wet-road grip")
	_require(game.reference_runtime.wet_lanes[1].visible, "Recovery visibly marks the actual wet lane")
	_require(not game.reference_runtime.jets[1].visible, "Recovery has no misleading active water jet")
	await _fixture("water_recovery_surface", 90)
	_require(not _has_event("water_contact"), "Wet recovery changes grip without a water-blast collision")
	_require(not game.reference_runtime.wet_lanes[1].visible, "Wet lane disappears with the real end of recovery")
	var final_grip: float = RULES.water_grip(game.world, game.previous_road_distance, 0.0, game.elapsed)
	_require(is_equal_approx(final_grip, 1.0), "Dry recovery restores ordinary grip")
	var report: Dictionary = reports[-1]
	report.water_recovery = {"initial_grip": initial_grip, "final_grip": final_grip,
		"wet_warning": "visible surface and wave symbol", "active_jet_during_recovery": false}
	_write(output.path_join("water_recovery_surface.json"), report)


func _coast_drift_fixture() -> void:
	await _start("apex_lagune")
	var coast: Dictionary = {}
	for section: Dictionary in RULES.data(game.world).sections:
		if str(section.id) == "coast":
			coast = section
	_require(not coast.is_empty(), "The coast drift uses the resolved S-curve section")
	if coast.is_empty():
		return
	_pose(float(coast.start) + 8.0, 0.0, 32.0)
	fixture_speed = 32.0
	fixture_lane = 0.0
	fixture_drift_requested = true
	fixture_drift_release_time = game.elapsed + 9.0
	fixture_drift_release_distance = float(coast.end) - 12.0
	game._press_drift()
	await _fixture("apex_coast_drift_release", 660, false, -1, float(coast.end) + 60.0)
	_require(float(fixture_drift_release.get("road_distance", -1.0)) >= float(coast.end) - 12.1,
		"The coastal drift is held through the real alternating bends, then released before the bridge")
	_require(not fixture_drift_release.is_empty(), "The production drift button is actually released")
	_require(float(fixture_drift_release.get("charge", 0.0)) >= float(game.DRIFT_TIERS[0]),
		"Real grounded steering accumulates a drift tier")
	_require(float(fixture_drift_release.get("boost_after", 0.0)) > float(fixture_drift_release.get("boost_before", 0.0)),
		"Releasing the real drift input awards its boost")
	_require(not game.drifting and is_zero_approx(game.drift_charge), "Drift release clears held input and charge")
	_require(game.reset_count == 0 and game.wall_contacts == 0, "Coastal drift and release remain controllable")
	_require(game.previous_road_distance > float(coast.start) + 80.0,
		"The drift fixture drives forward through the actual coastal road")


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
	var image_path: String = output.path_join(name + ".png")
	if captured_image_names.has(name) or FileAccess.file_exists(image_path):
		_require(false, name + ": refusing to overwrite an original captured PNG")
		return false
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	_require(not picture.is_empty(), name + ": rendered framebuffer is available")
	if not picture.is_empty():
		var saved: bool = picture.save_png(image_path) == OK
		_require(saved, name + ": image saved")
		if not saved:
			return false
		captured_image_names[name] = true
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
			"vehicle_lods": _vehicle_lod_facts(),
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
	var image_path: String = directory.path_join("frame_%06d.jpg" % index)
	if FileAccess.file_exists(image_path):
		_require(false, image_path + ": refusing to overwrite an original captured video frame")
		return false
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	_require(not picture.is_empty(), "Video frame %d: rendered framebuffer is available" % index)
	if picture.is_empty():
		return false
	var saved: bool = picture.save_jpg(image_path, 0.90) == OK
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
