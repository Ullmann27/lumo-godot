extends SceneTree
## Kaltstart per Touch → ganzes Rennen → Ziel → Streckenwahl → Hauptmenü.
## Misst die Ladezeit (Wanduhr für Szene und Streckenbau bis zum ersten Bild)
## getrennt von der CPU-Zeit je Rennschritt (Physik + Fahrzeuganimation).
## Eingabe: der bestehende Referenzfahrer, feste Schritte von 1/60 s.
## Container-CPU, kein Gerät, keine GPU-Zeit: Das ist kein FPS-Nachweis.
## Aufruf (eigener Prozess je Strecke, damit jeder Start wirklich kalt ist):
##   XDG_DATA_HOME="$(mktemp -d)" godot --path . --script res://scripts/tests/kart_reference_touch_route_regression.gd -- --course=apex_lagune
## Mit LUMO_CAPTURE_DIR und Renderer entstehen Bilder aus der echten Spielszene.
const TRACK_STAGE = preload("res://scripts/games/kart_track_stage.gd")
const INPUT_DRIVER = preload("res://scripts/tests/kart_reference_input_driver.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const SEED: int = 20261129
const STEP: float = 1.0 / 60.0
const MAX_STEPS: int = 54000
const BUDGET_MS: float = 1000.0 / 60.0
const FRAME_SAMPLE_STEPS: int = 180

var course: String = "apex_lagune"
var output: String = ""
var failures: Array[String] = []
var game: Variant
var driver: Variant
var rendered: bool = false


func _initialize() -> void:
	output = OS.get_environment("LUMO_CAPTURE_DIR")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--course="):
			course = argument.trim_prefix("--course=")
	call_deferred("_run")


func _require(condition: bool, detail: String) -> void:
	if not condition:
		failures.append(detail)
		printerr("[ReferenceTouchRoute] FAIL: ", detail)


func _summary(samples: Array[float]) -> Dictionary:
	if samples.is_empty():
		return {}
	var sorted: Array[float] = samples.duplicate()
	sorted.sort()
	var over: int = 0
	for value: float in sorted:
		if value > BUDGET_MS:
			over += 1
	return {"samples": sorted.size(), "median_ms": snappedf(sorted[sorted.size() / 2], 0.001),
		"p95_ms": snappedf(sorted[mini(sorted.size() - 1, floori(sorted.size() * 0.95))], 0.001),
		"p99_ms": snappedf(sorted[mini(sorted.size() - 1, floori(sorted.size() * 0.99))], 0.001),
		"max_ms": snappedf(sorted[-1], 0.001), "over_16_7_ms": over}


func _capture(name: String) -> void:
	if not rendered:
		await process_frame
		return
	await RenderingServer.frame_post_draw
	if not output.is_empty():
		var picture: Image = root.get_texture().get_image()
		_require(not picture.is_empty() and picture.save_png(
			output.path_join("%s_%s.png" % [course, name])) == OK, "Bild gespeichert: " + name)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _touch(control: Control, pressed: bool, index: int = 2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = control.get_global_rect().get_center() * Vector2(root.size) / root.get_visible_rect().size
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(control: Control) -> bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree() \
			or not root.get_visible_rect().has_point(control.get_global_rect().get_center()):
		_require(false, "Touch-Ziel fehlt oder ist nicht sichtbar")
		return false
	_touch(control, true)
	await process_frame
	_touch(control, false)
	await _frames(3)
	return true


func _grid_clearances(kart: LumoRaceKart, hint: float) -> Array[float]:
	var gaps: Array[float] = []
	for corner: Vector3 in kart.contact_corners:
		var position: Vector3 = kart.to_global(corner - Vector3.UP * kart.road_contact_drop)
		var point: Vector3 = game.world.to_local(position)
		gaps.append(snappedf(game.world.deck_clearance(PackedVector3Array([point]), hint) * 1000.0, 0.001))
	return gaps


func _choose_track(id: String) -> String:
	var stage = game.garage.track_stage
	var card: Control = stage.card_for(id)
	if not is_instance_valid(card):
		_require(false, "Streckenkarte fehlt: " + id)
		return ""
	(game.garage.choices.get_parent() as ScrollContainer).ensure_control_visible(card)
	await _frames(3)
	if not await _tap(card):
		return ""
	var still: Texture2D = stage.still.texture
	_require(stage.track_id == id and game.garage.setup.track == id, "Karte und Startauswahl: " + id)
	if still == null:
		_require(false, "Vorschaubild fehlt: " + id)
		return ""
	_require(stage.still.visible and still.resource_path == TRACK_STAGE.still_path(id)
		and still.resource_path.get_file().get_basename() == id, "Eigene sichtbare Vorschau: " + id)
	var image: Image = still.get_image()
	if image == null or image.is_empty():
		_require(not rendered, "Vorschaubild hat echte Bilddaten: " + id)
		return FileAccess.get_sha256(still.resource_path)
	_require(image.get_width() >= 320 and image.get_height() >= 180, "Vorschaubild ausreichend groß: " + id)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(image.get_data())
	return digest.finish().hex_encode()


func _step() -> float:
	if game.racing:
		driver.drive()
	var began: int = Time.get_ticks_usec()
	game._physics_process(STEP)
	game.player._process(STEP)
	for rival in game.opponents:
		rival._process(STEP)
	return float(Time.get_ticks_usec() - began) / 1000.0


func _run() -> void:
	root.size = Vector2i(1280, 720)
	rendered = DisplayServer.get_name() != "headless"
	if OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("[ReferenceTouchRoute] Use a fresh XDG_DATA_HOME for this test")
		quit(1)
		return
	root.get_node("HostBridge")._options["childKey"] = "kart_reference_probe"
	_require(Engine.get_version_info().string.begins_with("4.6.3"), "Pinned Godot 4.6.3")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	var scene_began: int = Time.get_ticks_usec()
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game._show_reference_landing(true)
	if rendered:
		await RenderingServer.frame_post_draw
	else:
		await process_frame
	var scene_ms: float = float(Time.get_ticks_usec() - scene_began) / 1000.0
	await _capture("hauptmenue-vor")
	await _frames(4)
	game.race_seed = SEED
	game.auto_gas = false
	game.graphics_profile = "high"
	game.garage.setup.driver = "fox"
	game.garage.setup.kart = "comet"
	game.garage.setup.difficulty = "flott"
	var tracks: Control = game.reference_landing.find_child("Feature_world", true, false)
	if not is_instance_valid(tracks) or not tracks.is_visible_in_tree():
		tracks = game.reference_landing.find_child("Open_world", true, false)
	if not await _tap(tracks):
		quit(1)
		return
	var other := "tiefenrausch" if course == "apex_lagune" else "apex_lagune"
	var other_image: String = await _choose_track(other)
	var course_image: String = await _choose_track(course)
	_require(not other_image.is_empty() and not course_image.is_empty() and other_image != course_image,
		"Apex-Lagune und Tiefenrausch zeigen verschiedene Vorschaubilder")
	await _capture("streckenauswahl")
	var start: Control = game.garage.next_button
	var cold_began: int = Time.get_ticks_usec()
	_touch(start, true)
	await process_frame
	_touch(start, false)
	if rendered:
		await RenderingServer.frame_post_draw
	else:
		await process_frame
	var cold_ms: float = float(Time.get_ticks_usec() - cold_began) / 1000.0
	if not is_instance_valid(game.world) or not is_instance_valid(game.player):
		push_error("[ReferenceTouchRoute] Start per Touch hat kein Rennen gebaut")
		quit(1)
		return
	_require(str(game.world.track_id) == course, "built world is the requested course")
	_require(game.opponents.size() == 5, "five rivals seated after the cold start")
	game.player.set_process(false)
	for rival in game.opponents:
		rival.set_process(false)
	driver = INPUT_DRIVER.new(game)
	for _i in range(1200):
		if game.preview_left <= 0.0:
			break
		_step()
	_require(game.preview_left <= 0.0, "Startvorschau endet am Startgitter")
	var gaps: Array[float] = _grid_clearances(game.player, game.previous_road_distance)
	_require(gaps.size() == 4 and gaps.min() >= -3.0 and gaps.min() <= 2.0 and gaps.max() <= 7.0,
		"Vier Reifen am Start auf dem Asphalt (mm): " + str(gaps))
	await _capture("start")
	for _i in range(1200):
		if game.racing:
			break
		_step()
	_require(game.racing, "Vorschau und Countdown geben das Rennen frei")
	_touch(game.gas_button, true, 1)
	_require(game.gas_held, "Das sichtbare Gaspedal nimmt Touch an")
	var steps: Array[float] = []
	var frames: Array[float] = []
	var mid_captured: bool = false
	var loop_captured: bool = false
	var loop_frames: int = 0
	var kart_outside_loop_camera: int = 0
	while not game.finished and steps.size() < MAX_STEPS:
		var sample_frame := rendered and steps.size() < FRAME_SAMPLE_STEPS
		var began := Time.get_ticks_usec()
		steps.append(_step())
		if game.loop_state.active:
			loop_frames += 1
			var camera: Camera3D = game.camera
			var focus: Vector3 = game.player.global_position + game.player.global_basis.y * 0.6
			if camera.is_position_behind(focus) or not root.get_visible_rect().has_point(camera.unproject_position(focus)):
				kart_outside_loop_camera += 1
		if sample_frame:
			await process_frame
			await RenderingServer.frame_post_draw
			frames.append(float(Time.get_ticks_usec() - began) / 1000.0)
		elif not loop_captured and game.loop_state.active and float(game.loop_state.progress) >= 0.5:
			loop_captured = true
			await _capture("looping")
		elif not mid_captured and float(game.distance) > float(game.track_length) * 0.5:
			mid_captured = true
			await _capture("mitte")
		elif steps.size() % 60 == 0:
			await process_frame
	_require(game.finished, "whole race finished")
	_require(int(game.checkpoint_index) == 16, "all sixteen gates")
	_require(int(game.reset_count) == 0, "no rescue reset")
	_require(game.lap_times.size() == game.TOTAL_LAPS, "Zwei echte Rundenzeiten")
	if course == "tiefenrausch":
		_require(int(game.loop_count) == game.TOTAL_LAPS, "Looping auf beiden Runden gefahren")
		_require(loop_frames > 0 and kart_outside_loop_camera == 0,
			"Looping-Kamera hält das Kart im Bild (%d von %d Schritten außerhalb)" % [
				kart_outside_loop_camera, loop_frames])
	_touch(game.gas_button, false, 1)
	for _i in range(600):
		if game.finish_cine_left <= 0.0:
			break
		_step()
	await _capture("ziel")
	var race: Dictionary = {"finished": game.finished, "simulated_seconds": snappedf(game.elapsed, 0.01),
		"checkpoints": game.checkpoint_index, "laps": game.lap_times.size(),
		"loops": game.loop_count, "loop_steps": loop_frames,
		"kart_outside_loop_camera": kart_outside_loop_camera, "resets": game.reset_count}

	var result: Control = game.modal_column.find_child("ResultSecondary", true, false)
	if is_instance_valid(result):
		game.modal_scroll.ensure_control_visible(result)
		await _frames(3)
	if await _tap(result):
		_require(game.menu_active and not is_instance_valid(game.race_root)
			and game.garage.step == 3 and game.garage.setup.track == course,
			"Ergebnis führt zurück zur selben Strecke und gibt Rennwelt frei")
		await _tap(game.garage.back_button)
		_require(game.reference_landing.is_visible_in_tree() and game.garage.preview_problem().is_empty(),
			"Echtes Hauptmenü mit sichtbarem Kart nach Rückkehr")
		await _capture("hauptmenue-nach")
		if rendered:
			_require(game.garage.preview_pixels_problem().is_empty(), "Rückkehr rendert sichtbare Kartbühne")

	var report: Dictionary = {"course": course, "seed": SEED,
		"load_ms": {"scene_to_menu": snappedf(scene_ms, 0.1), "touch_to_race": snappedf(cold_ms, 0.1)},
		"start_tyres_mm": gaps, "race": race, "race_step_cpu": _summary(steps),
		"opening_frame_wall": _summary(frames),
		"renderer": RenderingServer.get_current_rendering_method(),
		"display": DisplayServer.get_name(),
		"meaning": "CPU steps are fixed 1/60 s physics and vehicle animation. Opening frame wall samples are consecutive software-GL frames at the start of driving; not GPU timing or Android FPS.",
		"failures": failures}
	print("[ReferenceTouchRoute] " + JSON.stringify(report))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join(course + "_touch_route.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "  "))
	game.abandoned = true
	_require(await TEARDOWN.release_scene(self, game, "[ReferenceTouchRoute]"), "Rennszene vollständig freigegeben")
	print("[ReferenceTouchRoute] PASS" if failures.is_empty() else "[ReferenceTouchRoute] FAIL " + str(failures))
	quit(0 if failures.is_empty() else 1)
