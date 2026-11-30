extends SceneTree
## Runtime camera framing and declared material/light-profile wiring contract.
## Captures are real Godot frames. Numeric profile checks are not visual acceptance.

const VISUAL_GRADE = preload("res://scripts/games/kart_visual_grade.gd")
const MATERIAL_FINISH = preload("res://scripts/games/kart_catalog_material_finish.gd")
var failures: Array[String] = []
var grade_measurements: Array[Dictionary] = []

var scene: PackedScene
var game
var out_dir := "res://exports/video-reference-grade"


func _initialize() -> void:
	call_deferred("_run")


func _environment(world) -> Environment:
	for child in world.get_children():
		if child is WorldEnvironment:
			return (child as WorldEnvironment).environment
	return null


func _place(track: String, fraction: float, lane: float, speed_value: float, boosting: bool) -> void:
	game._start_selected_race(
		{
			"mode": "race",
			"driver": "fox",
			"kart": "comet",
			"track": track,
			"difficulty": "flott",
		}
	)
	game.countdown = 0.0
	game.racing = true
	game.paused = false
	game.distance = game.track_length * fraction
	game.lane = lane
	game.speed = speed_value
	game.boost_time = 2.0 if boosting else 0.0
	game.player.transform = game.world.reset_transform(game.distance, lane)
	game.player_heading = game._heading(game.distance)
	game.message.text = ""
	game._update_camera(1.0, true)
	game._update_vehicles(0.0)
	game._update_hud()


func _capture(name: String) -> void:
	for _frame in range(12):
		await process_frame
	var image := root.get_texture().get_image()
	_check(image.get_width() == 1280 and image.get_height() == 720)
	_check(image.save_png(out_dir + "/" + name + ".png") == OK)
	print("[KartVideoGrade] captured ", name)


func _check(condition: bool, message: String = "Runtime visual contract failed") -> bool:
	if not condition:
		failures.append(message)
		printerr("[KartVideoGrade] FAILED: " + message)
	return condition


func _near(actual: float, expected: float, label: String) -> void:
	_check(is_finite(actual) and absf(actual - expected) <= 0.001,
		"%s expected %.4f, got %.4f" % [label, expected, actual])


func _validate_grade(track: String) -> void:
	var visual: Dictionary = VISUAL_GRADE.environment_profile(track, false)
	var expected: Dictionary = visual.duplicate(true)
	var owner: String = "kart_visual_grade"
	if MATERIAL_FINISH.applies(track):
		var final_profile: Dictionary = MATERIAL_FINISH.PROFILES[track]
		for key: String in ["contrast", "saturation", "exposure"]:
			expected[key] = final_profile[key]
		owner = "kart_catalog_material_finish"
		var report: Dictionary = game.world.get_meta(MATERIAL_FINISH.META, {})
		_check(str(report.get("revision", "")) == MATERIAL_FINISH.REVISION,
			track + ": final reviewed profile was not applied")
		_check(not report.has("error"), track + ": " + str(report.get("error", "")))
		_check(int(report.get("environment_count", 0)) == 1,
			track + ": finish must reuse the single world environment")
		_check(not bool(report.get("hazard_warning_materials_changed", true)),
			track + ": decorative edge finishing must preserve hazard signals")
	if MATERIAL_FINISH.DECORATIVE_EDGES.has(track):
		expected.edge_energy = MATERIAL_FINISH.DECORATIVE_EDGES[track].energy
	var env: Environment = _environment(game.world)
	if not _check(env != null, track + ": needs its world environment"):
		return
	_check(env.tonemap_mode == Environment.TONE_MAPPER_FILMIC,
		track + ": unexpected legacy tonemapper")
	_check(env.glow_enabled == bool(expected.glow), track + ": glow setting differs from the declared quality profile")
	_check(env.adjustment_enabled, track + ": high profile adjustments disabled")
	_near(env.adjustment_contrast, float(expected.contrast), track + ".contrast")
	_near(env.adjustment_saturation, float(expected.saturation), track + ".saturation")
	_near(env.tonemap_exposure, float(expected.exposure), track + ".exposure")
	_near(env.adjustment_brightness, float(expected.brightness), track + ".brightness")
	var road_material := game.world.road.material_override as ShaderMaterial
	if not _check(road_material != null, track + ": actual road shader missing"):
		return
	var road_grade: float = float(road_material.get_shader_parameter("cinematic_grade"))
	var road_gloss: float = float(road_material.get_shader_parameter("road_gloss"))
	var edge_energy: float = float(road_material.get_shader_parameter("edge_energy"))
	_near(road_grade, float(expected.road_grade), track + ".road_grade")
	_near(road_gloss, float(expected.road_gloss), track + ".road_gloss")
	_near(edge_energy, float(expected.edge_energy), track + ".decorative_edge_energy")
	grade_measurements.append({"track": track, "profile_owner": owner, "expected": expected,
		"actual": {"contrast": env.adjustment_contrast, "saturation": env.adjustment_saturation,
			"exposure": env.tonemap_exposure, "brightness": env.adjustment_brightness,
			"glow_enabled": env.glow_enabled, "tonemapper": env.tonemap_mode,
			"road_grade": road_grade, "road_gloss": road_gloss, "edge_energy": edge_energy},
		"visual_acceptance": false})


func _kart_bounds() -> Rect2:
	var bounds := Rect2()
	var first := true
	for node in game.player.near_meshes:
		var box: AABB = node.mesh.get_aabb()
		for corner in range(8):
			var point: Vector3 = node.global_transform * box.get_endpoint(corner)
			_check(not game.camera.is_position_behind(point), "Vehicle geometry behind camera")
			var pixel: Vector2 = game.camera.unproject_position(point)
			if first:
				bounds = Rect2(pixel, Vector2.ZERO)
				first = false
			else:
				bounds = bounds.expand(pixel)
	_check(not first, "Actual rendered kart geometry must exist")
	return bounds


func _validate_complete_kart() -> void:
	var measurements: Array = []
	game.boost_time = 0.0
	game.steering = 0.0
	for display in [Vector2i(1280,720), Vector2i(2316,904), Vector2i(2176,1812)]:
		root.size = display
		await process_frame
		for velocity in [0.0, 22.0, 25.0]:
			game.speed = velocity
			game.reduced_motion = velocity == 25.0
			game._update_vehicles(0.0)
			game._update_hud()
			await process_frame
			game._update_camera(1.0, true)
			var viewport: Vector2 = game.get_viewport().get_visible_rect().size
			var safe_frame := Rect2(viewport * 0.03, viewport * 0.94)
			var bounds: Rect2 = _kart_bounds()
			_check(safe_frame.encloses(bounds), "Full kart cropped at %s, speed %.1f: %s" % [display,velocity,bounds])
			measurements.append({"surface": [display.x,display.y], "speed_mps": velocity,
				"reduced_motion": game.reduced_motion, "viewport": [viewport.x,viewport.y],
				"bounds": [bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y],
				"margin_fraction": 0.03, "status": "PASS" if safe_frame.encloses(bounds) else "FAIL"})
			if velocity == 0.0:
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				_check(image.save_png(out_dir + "/stopped-kart-%dx%d.png" % [display.x,display.y]) == OK)
	FileAccess.open(out_dir + "/full-kart-framing.json", FileAccess.WRITE).store_string(JSON.stringify(measurements, "  "))
	root.size = Vector2i(1280,720)
	game.reduced_motion = false
	await process_frame
	print("[KartVideoGrade] Framing measurements saved; final result includes all collected failures.")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(out_dir)
	scene = load("res://scenes/games/kart_island.tscn")
	game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = false
	await process_frame

	# High-speed Holo City chase: large kart, luminous course, bounded boost FOV.
	_place("holo_city", 0.61, 0.35, 22.0, false)
	_validate_grade("holo_city")
	var horizontal: Vector2 = Vector2(
		game.camera.position.x - game.player.position.x,
		game.camera.position.z - game.player.position.z
	)
	_check(horizontal.length() >= VISUAL_GRADE.CAMERA_DISTANCE_NEAR - 0.2)
	_check(horizontal.length() <= VISUAL_GRADE.CAMERA_DISTANCE_FAST + 0.35)
	_check(game.camera.position.y - game.player.position.y < 3.4)
	var base_fov: float = game.camera.fov
	_check(base_fov >= VISUAL_GRADE.BASE_FOV and base_fov <= VISUAL_GRADE.SPEED_FOV + 0.5)
	var driver_top: Vector2 = game.camera.unproject_position(game.player.head.global_position + Vector3.UP * 0.70)
	var wheel_bottom: Vector2 = game.camera.unproject_position(game.player.global_position + Vector3.UP * 0.05)
	_check(wheel_bottom.y - driver_top.y >= 170.0, "Driver and kart must remain recognizable in the actual racing camera")
	await _capture("01_holo_city_chase")

	game.boost_time = 2.0
	game.speed = 25.0
	game._update_camera(1.0, true)
	_check(game.camera.fov >= VISUAL_GRADE.BOOST_FOV - 0.5)
	_check(game.camera.fov > base_fov + 6.0)
	var boost_fx: Dictionary = game.speed_fx.visual_state()
	_check(bool(boost_fx.boosting))
	_check(int(boost_fx.visible_count) >= 10, "Boost must add readable camera-local speed streaks.")
	await _capture("02_holo_city_boost")

	# Himmelsinseln uses its own Environment path; it must receive the same grade.
	_place("bergwelt", 0.83, -0.7, 21.0, false)
	_validate_grade("bergwelt")
	await _capture("03_himmelsinseln_chase")

	# The same material/light system must cover the bright and forest worlds too.
	_place("sonnenhafen", 0.38, 0.2, 20.0, false)
	_validate_grade("sonnenhafen")
	await _capture("04_sonnenhafen_chase")
	await _validate_complete_kart()

	_place("zauberwald", 0.34, -0.35, 19.0, false)
	_validate_grade("zauberwald")
	await _capture("05_zauberwald_chase")

	# Reduced motion must keep a steady baseline view rather than speed-punching the camera.
	game.reduced_motion = true
	game.speed = 25.0
	game.boost_time = 2.0
	game._update_camera(1.0, true)
	_check(absf(game.camera.fov - VISUAL_GRADE.BASE_FOV) < 0.5)
	_check(int(game.speed_fx.visual_state().visible_count) == 0)
	await _capture("06_reduced_motion")

	game.abandoned = true
	root.world_3d.fallback_environment = null
	game.queue_free()
	await process_frame
	var report_file := FileAccess.open(out_dir + "/grade-contract.json", FileAccess.WRITE)
	if report_file == null:
		_check(false, "Cannot write actual profile measurements")
	else:
		report_file.store_string(JSON.stringify({"scope": "camera_and_declared_profile_contract",
			"engine": Engine.get_version_info(), "measurements": grade_measurements,
			"failures": failures, "passed": failures.is_empty(), "visual_acceptance": false}, "\t") + "\n")
		report_file.close()
	if failures.is_empty():
		print("[KartVideoGrade] PASS: complete chase framing, exact declared per-track material/light profiles and bounded boost FOV")
	else:
		print("[KartVideoGrade] FAIL: " + JSON.stringify(failures))
	await create_timer(0.8).timeout
	quit(0 if failures.is_empty() else 1)
