extends SceneTree
## Real race UI, real landing aperture and unchanged gameplay chase camera.
## Poses are explicit review fixtures, not an input-only driving/FPS proof.
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const GLOBAL_TEARDOWN = preload("res://scripts/tests/lumo_scene_teardown.gd")
const CASES: Array[Dictionary] = [
	{"pixels": Vector2i(1280, 720), "density": 1.0, "insets": Rect2(12, 20, 16, 16)},
	{"pixels": Vector2i(640, 320), "density": 1.0, "insets": Rect2(12, 20, 16, 16)},
	{"pixels": Vector2i(840, 720), "density": 1.0, "insets": Rect2(12, 20, 16, 16)},
	{"pixels": Vector2i(2176, 1812), "density": 2.625, "insets": Rect2(44, 24, 36, 52)},
	{"pixels": Vector2i(2316, 904), "density": 2.625, "insets": Rect2(38, 0, 42, 26)},
	{"pixels": Vector2i(904, 2316), "density": 2.625, "insets": Rect2(0, 44, 0, 52)},
]
var game: Variant
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var output: String = ""
var report_path: String = ""


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			output = argument.trim_prefix("--capture=")
		elif argument.begins_with("--report="):
			report_path = argument.trim_prefix("--report=")
	call_deferred("_run")


func _check(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures.append(detail)
		printerr("[JumpHintLayout] FAIL " + detail)


func _settle() -> void:
	for frame in range(8):
		await process_frame


func _rect(rectangle: Rect2) -> Array[float]:
	return [rectangle.position.x, rectangle.position.y, rectangle.size.x, rectangle.size.y]


func _run() -> void:
	if not output.is_empty():
		_check(DisplayServer.get_name() != "headless", "Requested captures require an actual renderer")
		_check(DirAccess.make_dir_recursive_absolute(output) == OK, "Capture directory is available")
		if not failures.is_empty():
			quit(1)
			return
	DirAccess.remove_absolute("user://kart_sonnenhafen_session.cfg")
	root.size = Vector2i(1280, 720)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	await _settle()
	game.graphics_profile = "high"
	game.lightweight = false
	game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet",
		"track": "tiefenrausch", "difficulty": "flott"})
	game._end_preview(false)
	game.set_physics_process(false)
	game.player.set_process(false)
	game.countdown = 0.0
	game.racing = true
	game.paused = false
	game.auto_gas = false
	game.modal.hide()
	await _settle()
	var host: Node = root.get_node("HostBridge")
	var kicker: Dictionary = RULES.data(game.world).precision_jump
	var aperture: Dictionary = game.world.get_meta("reference_landing_aperture", {})
	_check(not aperture.is_empty(), "Actual world exports its built tunnel opening geometry")
	if not aperture.is_empty():
		for entry: Dictionary in CASES:
			host._options["displayDensity"] = entry.density
			root.size = entry.pixels
			await _settle()
			game._apply_safe_area(entry.insets, Vector2(entry.pixels))
			game._apply_responsive_layout()
			await _settle()
			for sample: Dictionary in [
				{"name": "slow", "speed": 18.0, "status": PRECISION.STATUS_SLOW},
				{"name": "good", "speed": 42.0, "status": PRECISION.STATUS_GOOD},
				{"name": "fast", "speed": 75.0, "status": PRECISION.STATUS_FAST}]:
				_pose(float(kicker.start) - 3.0, float(sample.speed))
				await _settle()
				await _observe(entry, sample, aperture)
			# The late ramp pose must not reacquire a central overlay either.
			_pose(float(kicker.take_off) - 0.5, 42.0)
			await _settle()
			await _observe(entry, {"name": "lip", "status": PRECISION.STATUS_GOOD}, aperture)
		host._options.erase("displayDensity")
	game.abandoned = true
	_check(await TEARDOWN.release_scene(self, game, "[JumpHintLayout]"), "Race scene and audio released")
	game = null
	_check(await GLOBAL_TEARDOWN.release(self, "[JumpHintLayout]"), "Global audio released")
	if not output.is_empty() or not report_path.is_empty():
		var report: Dictionary = {"passed": failures.is_empty(), "checks": checks,
			"failures": failures, "observations": observations,
			"engine": Engine.get_version_info(), "renderer": RenderingServer.get_current_rendering_method(),
			"display_server": DisplayServer.get_name(), "device_performance_measured": false,
			"scope": "Actual HUD and world geometry at explicitly placed review poses; not a driven race",
			"sources_sha256": {}}
		for path: String in ["scripts/games/kart_island.gd", "scripts/games/visual/kart_jump_speed_hint.gd",
			"scripts/games/kart_reference_environment.gd", "scripts/games/kart_reference_courses.gd",
			"scripts/tests/kart_jump_hint_layout_regression.gd"]:
			report.sources_sha256[path] = FileAccess.get_sha256("res://" + path)
		var destination: String = output.path_join("jump-hint-layout.json") if report_path.is_empty() else report_path
		FileAccess.open(destination, FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("[JumpHintLayout] %s: %d checks" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)


func _pose(at: float, speed: float) -> void:
	var frame: Basis = game.world.frame(at)
	game.distance = at
	game.previous_road_distance = at
	game.player.transform = Transform3D(frame, game.world.position_at(at) + frame.y * 0.035)
	game.player.position.y += game.world.ramp_height(at)
	game.player_heading = game._heading(at)
	game.speed = speed
	game.physical_velocity = game.world.surface_velocity(
		game.world.sample_road(game.player.position, at), -frame.z, speed)
	game.airborne = false
	game.loop_state.active = false
	game._update_camera(1.0 / 60.0, true)
	var before: Vector3 = game.physical_velocity
	game._update_hud()
	_check(game.speed == speed and game.physical_velocity == before, "HUD cannot change physical speed or velocity")


func _aperture_rect(aperture: Dictionary) -> Rect2:
	var at: float = float(aperture.distance)
	var centre: Vector3 = game.world.position_at(at)
	var frame: Basis = game.world.frame(at)
	var points: Array[Vector2] = []
	for side: float in [-1.0, 1.0]:
		for height: float in [0.0, float(aperture.inner_height)]:
			var point: Vector3 = game.world.to_global(centre + frame.x * side * float(aperture.inner_half_width) + frame.y * height)
			_check(not game.camera.is_position_behind(point), "Opening is in front of the actual chase camera")
			points.append(game.camera.unproject_position(point))
	var rectangle := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		rectangle = rectangle.expand(point)
	return rectangle


func _observe(entry: Dictionary, sample: Dictionary, aperture: Dictionary) -> void:
	var tag: String = "%dx%d_%s" % [entry.pixels.x, entry.pixels.y, sample.name]
	var hint: Control = game.jump_hint
	var safe: Rect2 = game.safe_ui.get_global_rect()
	var rectangle: Rect2 = hint.get_global_rect()
	var opening: Rect2 = _aperture_rect(aperture)
	var top: Control = game.top_pause_button.get_parent()
	var inline_hint: bool = bool(hint.get_meta("kart_header_inline", false))
	_check(hint.is_visible_in_tree(), tag + ": speed assistance is visible on the real approach")
	_check(str(hint.status) == str(sample.status), tag + ": actual physics prediction selects the expected caption")
	_check(safe.grow(0.5).encloses(rectangle), tag + ": hint remains inside real safe insets")
	_check(not rectangle.intersects(opening), tag + ": hint leaves the projected tunnel opening clear")
	_check(hint.mouse_filter == Control.MOUSE_FILTER_IGNORE, tag + ": hint cannot consume a driving touch")
	if inline_hint:
		_check(top.get_global_rect().grow(0.5).encloses(rectangle),
			tag + ": hint occupies the header row (%s inside %s)" % [rectangle, top.get_global_rect()])
		_check(not rectangle.intersects(game.hud.get_parent().get_global_rect()), tag + ": race figures have their own clear slot")
	else:
		_check(rectangle.position.y >= top.get_global_rect().end.y - 0.5,
			tag + ": narrow hint follows the header")
		_check(rectangle.end.y <= game.message.get_global_rect().position.y + 0.5,
			tag + ": narrow hint comes before general messages")
	var layout: Dictionary = hint.content_rects()
	var caption: Rect2 = layout.caption
	var meter: Rect2 = layout.meter
	var bounds := Rect2(Vector2.ZERO, hint.size)
	_check(bounds.grow(0.5).encloses(caption) and bounds.grow(0.5).encloses(meter), tag + ": caption and meter fit their panel")
	_check(not caption.intersects(meter), tag + ": caption and meter cannot overlap")
	var text_width: float = hint.get_theme_default_font().get_string_size(hint.text,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(layout.font_size)).x
	_check(text_width <= caption.size.x + 0.5, tag + ": complete real caption fits without clipping")
	var pixels_per_unit: Vector2 = Vector2(root.size) / root.get_visible_rect().size
	var controls: Array = [game.top_pause_button, game.top_reset_button, game.joystick]
	controls.append_array(game.pedal_pad.get_children())
	for control: Control in controls:
		if not control.is_visible_in_tree():
			continue
		var hit: Rect2 = control.get_global_rect()
		var dp: Vector2 = hit.size * pixels_per_unit / float(entry.density)
		_check(safe.grow(0.5).encloses(hit), tag + ": " + str(control.name) + " stays in the safe area")
		_check(minf(dp.x, dp.y) >= 47.5, tag + ": " + str(control.name) + " keeps its 48 dp target")
		_check(not rectangle.intersects(hit), tag + ": assistance leaves " + str(control.name) + " free")
	var image_name: String = ""
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var picture: Image = root.get_texture().get_image()
		image_name = "jump_hint_" + tag + ".png"
		_check(not picture.is_empty() and picture.save_png(output.path_join(image_name)) == OK,
			tag + ": actual framebuffer saved")
	observations.append({"case": tag, "surface_px": [root.size.x, root.size.y], "density": entry.density,
		"hint_rect": _rect(rectangle), "opening_rect": _rect(opening), "header_rect": _rect(top.get_global_rect()),
		"hint_minimum": [hint.get_combined_minimum_size().x, hint.get_combined_minimum_size().y],
		"header_minimum": [top.get_combined_minimum_size().x, top.get_combined_minimum_size().y],
		"race_panel_rect": _rect(game.hud.get_parent().get_global_rect()),
		"inline": inline_hint, "stacked": hint.stacked, "caption": hint.text,
		"road_distance": game.previous_road_distance, "speed_mps": game.speed,
		"camera_transform": game.camera.global_transform, "image": image_name})
