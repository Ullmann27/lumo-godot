extends SceneTree
## 30 consecutive Kart result → track selection → Home cycles in one tree.
## Default: accelerated lifecycle test (race world built, finish action invoked).
## --drive-races: deterministic input drives both laps with production physics.
## The injected failure checks are isolated from the 30 ordinary return cycles.
## Headless checks state; a rendered run also checks the actual stage pixels.
const REFERENCE_DRIVER = preload("res://scripts/tests/kart_reference_input_driver.gd")
const TRIPS := 30
const STEP := 1.0 / 60.0
const MAX_RACE_STEPS := 24000
const WINDOW_SIZES := [Vector2i(1845, 1940), Vector2i(1812, 2176), Vector2i(2176, 1812)]
var failures := 0
var checks := 0
var driven := false
var rendered := false
var total_race_steps := 0
var total_circuits := 0
var completed_returns := 0
var race_step_times: Array[float] = []
var return_times: Array[float] = []

func _initialize() -> void:
	call_deferred("_run")

func _require(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures += 1
		printerr("[KartReturnReadiness] ", label)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _run() -> void:
	driven = "--drive-races" in OS.get_cmdline_user_args()
	rendered = DisplayServer.get_name() != "headless"
	var child_key := "kart_return_30_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.get_node("HostBridge")._options["childKey"] = child_key
	root.get_node("HostBridge")._options["displayDensity"] = 2.625
	root.size = WINDOW_SIZES[0]
	await _exercise_pixel_fault()
	var game: Variant = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.lightweight = not rendered
	game.set_physics_process(false)
	await _frames(3)
	game._show_reference_landing(true)
	var previous_id := 0
	for trip in range(TRIPS):
		root.size = WINDOW_SIZES[trip % WINDOW_SIZES.size()]
		# Standard races cover the five-opponent route; time trials exercise
		# the same race/finish/return flow without 27 redundant AI workloads.
		var mode := "race" if not driven or (trip % 10 == 0) else "time_trial"
		var requested_course := "dino_schlucht"
		game.garage.setup.mode = mode
		game.garage.setup.driver = "fox"
		game.garage.setup.kart = "comet"
		game.garage.setup.track = requested_course
		game.garage.setup.difficulty = "gemuetlich"
		game.reference_landing.set_current_mode(mode)
		game.reference_landing.quick_start.emit()
		_require(is_instance_valid(game.race_root) and is_instance_valid(game.world)
			and game.world.track_id == requested_course, "Trip %d started expected race" % trip)
		if not is_instance_valid(game.world) or not is_instance_valid(game.player):
			break
		if driven:
			if not await _drive_to_finish(game, trip):
				break
		else:
			game._end_preview()
			game.countdown = 0
			game.racing = true
			game.elapsed = 90.0
			game._finish(false)
		await _frames(2)
		var track_button: Node = game.modal_column.find_child("ResultSecondary", true, false)
		_require(is_instance_valid(track_button), "Trip %d has track selection on the result" % trip)
		if not is_instance_valid(track_button):
			break
		var began := Time.get_ticks_usec()
		var old_race: WeakRef = weakref(game.race_root)
		track_button.pressed.emit()
		await _frames(5)
		_require(not is_instance_valid(game.race_root) and old_race.get_ref() == null,
			"Trip %d actually freed previous race world" % trip)
		if not is_instance_valid(game.garage):
			_require(false, "Trip %d returned without a garage" % trip)
			break
		_require(game.garage.step == 3 and game.garage.setup.track == requested_course,
			"Trip %d returned to the same track" % trip)
		game.garage.back_button.pressed.emit()
		await _frames(5)
		var garage: Control = game.garage
		_require(is_instance_valid(game.reference_landing) and game.reference_landing.is_visible_in_tree(),
			"Trip %d opened actual Home" % trip)
		_require(garage.get_instance_id() != previous_id,
			"Trip %d does not reuse the disposed previous garage" % trip)
		previous_id = garage.get_instance_id()
		var problem: String = garage.preview_problem()
		_require(problem.is_empty(), "Trip %d fresh stage state is valid: %s" % [trip, problem])
		_require(is_instance_valid(garage.preview_kart) and garage.preview_kart.kart_style == "comet",
			"Trip %d retained selected Kart" % trip)
		if rendered:
			await RenderingServer.frame_post_draw
			_require(garage.preview_pixels_problem().is_empty(), "Trip %d returned visible stage pixels" % trip)
		var old_target: SubViewport = garage.preview_viewport
		garage._watch_preview(0.7)
		_require(garage.preview_viewport == old_target and garage.preview_repairs.is_empty(),
			"Trip %d healthy stage is not rebuilt" % trip)
		return_times.append(float(Time.get_ticks_usec() - began) / 1000.0)
		completed_returns += 1
		print("[KartReturnReadiness] returned ", completed_returns, "/", TRIPS, " mode=", mode,
			" course=", requested_course, " laps=", game.lap_times.size(), " return_ms=",
			snappedf(return_times[-1], 0.1))
	_require(completed_returns == TRIPS, "30 consecutive completed Home returns")
	if is_instance_valid(game.garage) and completed_returns == TRIPS:
		_exercise_disabled_viewport(game.garage)
	game.queue_free()
	await _frames(3)
	print("[KartReturnReadiness] ", JSON.stringify({"checks": checks, "failures": failures,
		"returns": completed_returns, "driven": driven, "display": DisplayServer.get_name(),
		"race_steps": total_race_steps, "laps": total_circuits,
		"timing_ms": {"menu_return": _timings(return_times), "drive_cpu_sample": _timings(race_step_times)}}))
	quit(1 if failures else 0)


func _drive_to_finish(game: Variant, trip: int) -> bool:
	var driver := REFERENCE_DRIVER.new(game)
	game.player.set_process(false)
	for rival in game.opponents:
		rival.set_process(false)
	var steps := 0
	while steps < MAX_RACE_STEPS and not game.finished:
		var began := Time.get_ticks_usec()
		if game.racing:
			driver.drive()
		game._physics_process(STEP)
		game.player._process(STEP)
		for rival in game.opponents:
			rival._process(STEP)
		if (steps % 60) == 0:
			race_step_times.append(float(Time.get_ticks_usec() - began) / 1000.0)
		steps += 1
		# Service engine queues without charging real-time duration to the CPU samples.
		if (steps % (60 if rendered else 240)) == 0:
			await process_frame
	total_race_steps += steps
	total_circuits += game.lap_times.size()
	var complete: bool = game.finished and game.completed_race \
		and game.lap_times.size() == game.TOTAL_LAPS and game.checkpoint_index >= game.TOTAL_LAPS * 8
	_require(complete, "Trip %d drove 2 full laps and 16 checkpoints (steps=%d elapsed=%.2f progress=%.1fm)"
		% [trip, steps, game.elapsed, game.distance])
	if complete:
		for i in range(600):
			if game.finish_cine_left <= 0.0:
				break
			game._physics_process(STEP)
	return complete


func _timings(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {}
	var sorted := values.duplicate()
	sorted.sort()
	return {"count": sorted.size(), "median": snappedf(sorted[sorted.size() / 2], 0.001),
		"p95": snappedf(sorted[floori(float(sorted.size() - 1) * 0.95)], 0.001),
		"max": snappedf(sorted[-1], 0.001)}


func _exercise_disabled_viewport(garage: Control) -> void:
	# Device focus return should recover when the scene graph, camera and
	# enabled update mode survive, but the viewport loses its 3D output.
	garage.notification(NOTIFICATION_APPLICATION_RESUMED)
	garage.preview_viewport.disable_3d = true
	_require(garage.preview_problem() == "vorschau_3d_aus",
		"A structurally valid but disabled 3D stage is detected")
	garage._watch_preview(0.35)
	garage._watch_preview(0.40)
	_require(not garage.preview_viewport.disable_3d and garage.preview_problem().is_empty(),
		"The stage is restored within the first second, not only after the 20 s probe")
	_require(garage.preview_repairs.size() == 1, "One repair, not a rebuild loop")


func _exercise_pixel_fault() -> void:
	var garage: Control = load("res://scripts/tests/helpers/kart_preview_pixel_fault_fixture.gd").new()
	root.add_child(garage)
	garage.set_process(false)
	garage.set_landing_active(true)
	await _frames(3)
	var before: SubViewport = garage.preview_viewport
	garage.injected_pixel_fault = "bild_einfarbig"
	garage._watch_preview(0.65)
	_require(garage.preview_viewport == before, "One temporary empty read does not replace the target")
	garage.injected_pixel_fault = ""
	garage._watch_preview(0.35)
	_require(garage.preview_repairs.is_empty(), "A healthy second read cancels the repair")
	garage.set_landing_active(true)
	garage.injected_pixel_fault = "bild_einfarbig"
	garage._watch_preview(0.65)
	garage.injected_pixel_fault = "bild_leer"
	garage._watch_preview(0.35)
	_require(garage.preview_repairs == ["bild_leer"], "Two different consecutive unusable reads trigger one repair")
	_require(garage.preview_viewport != before, "Repair renews the render target, not only the camera")
	_require(garage.preview_problem().is_empty(), "Replacement target, camera and selected model are healthy")
	garage.queue_free()
	await _frames(3)
