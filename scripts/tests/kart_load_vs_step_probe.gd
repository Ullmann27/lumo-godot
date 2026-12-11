extends SceneTree
## Kaltstart → ganzes Rennen → Ziel → Neustart auf einer Referenzstrecke.
## Misst die Ladezeit (Wanduhr für Szene und Streckenbau bis zum ersten Bild)
## getrennt von der CPU-Zeit je Rennschritt (Physik + Fahrzeuganimation).
## Eingabe: der bestehende Referenzfahrer, feste Schritte von 1/60 s.
## Container-CPU, kein Gerät, keine GPU-Zeit: Das ist kein FPS-Nachweis.
## Aufruf (eigener Prozess je Strecke, damit jeder Start wirklich kalt ist):
##   godot --path . --script res://scripts/tests/kart_load_vs_step_probe.gd -- --course=apex_lagune
## Mit LUMO_CAPTURE_DIR und Renderer entstehen Start-, Mitte- und Zielbild.
const INPUT_DRIVER = preload("res://scripts/tests/kart_reference_input_driver.gd")
const STEP: float = 1.0 / 60.0
const MAX_STEPS: int = 54000
const RESTART_STEPS: int = 600
const BUDGET_MS: float = 1000.0 / 60.0

var course: String = "apex_lagune"
var output: String = ""
var failures: Array[String] = []
var game: Variant
var driver: Variant


func _initialize() -> void:
	output = OS.get_environment("LUMO_CAPTURE_DIR")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--course="):
			course = argument.trim_prefix("--course=")
	call_deferred("_run")


func _require(condition: bool, detail: String) -> void:
	if not condition:
		failures.append(detail)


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
	await process_frame
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	if not picture.is_empty():
		picture.save_png(output.path_join("%s_%s.png" % [course, name]))


## Same preparation as the reference runtime capture: scripted input drives
## the production controller with manual fixed steps.
func _prepare() -> void:
	game.countdown = 0.0
	game.preview_left = 0.0
	game.racing = true
	game.auto_gas = true
	game.gas_held = true
	game.save_timer = 0.0
	game.player.set_process(false)
	for rival in game.opponents:
		rival.set_process(false)
	driver = INPUT_DRIVER.new(game)
	game._update_camera(STEP, true)


func _step() -> float:
	driver.drive({"speed": -1.0, "lane": INF, "lane_switch_time": INF, "lane_after": INF,
		"ignore_shark": false, "drift_requested": false, "drift_release_time": INF,
		"drift_release_distance": INF})
	var began: int = Time.get_ticks_usec()
	game._physics_process(STEP)
	game.player._process(STEP)
	for rival in game.opponents:
		rival._process(STEP)
	return float(Time.get_ticks_usec() - began) / 1000.0


func _timed_start(restart: bool) -> float:
	var began: int = Time.get_ticks_usec()
	if restart:
		game._restart_setup()
	else:
		game.race_seed = 20261129
		game.graphics_profile = "high"
		game.lightweight = false
		game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet",
			"track": course, "difficulty": "flott"})
	await process_frame
	return float(Time.get_ticks_usec() - began) / 1000.0


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_require(Engine.get_version_info().string.begins_with("4.6.3"), "Pinned Godot 4.6.3")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	var scene_began: int = Time.get_ticks_usec()
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var scene_ms: float = float(Time.get_ticks_usec() - scene_began) / 1000.0

	var cold_ms: float = await _timed_start(false)
	_require(str(game.world.track_id) == course, "built world is the requested course")
	_require(game.opponents.size() == 5, "five rivals seated after the cold start")
	_prepare()
	await _capture("start")
	var steps: Array[float] = []
	var mid_captured: bool = false
	while not game.finished and steps.size() < MAX_STEPS:
		steps.append(_step())
		if not mid_captured and float(game.distance) > float(game.track_length) * 0.5:
			mid_captured = true
			await _capture("mitte")
		elif steps.size() % 60 == 0:
			await process_frame
	_require(game.finished, "whole race finished")
	_require(int(game.checkpoint_index) == 16, "all sixteen gates")
	_require(int(game.reset_count) == 0, "no rescue reset")
	await _capture("ziel")
	var race: Dictionary = {"finished": game.finished, "simulated_seconds": snappedf(game.elapsed, 0.01),
		"checkpoints": game.checkpoint_index, "resets": game.reset_count}

	var restart_ms: float = await _timed_start(true)
	_require(str(game.world.track_id) == course and not game.finished, "restart builds a fresh race")
	_require(game.opponents.size() == 5, "five rivals after the restart")
	_prepare()
	var restart_steps: Array[float] = []
	var start_distance: float = float(game.distance)
	for i in RESTART_STEPS:
		restart_steps.append(_step())
		if i % 60 == 0:
			await process_frame
	_require(float(game.distance) - start_distance > 20.0, "restarted race moves forward")
	await _capture("neustart")

	var report: Dictionary = {"course": course,
		"load_ms": {"scene_instantiate": snappedf(scene_ms, 0.1), "cold_start": snappedf(cold_ms, 0.1),
			"restart": snappedf(restart_ms, 0.1)},
		"race": race, "race_step_cpu": _summary(steps),
		"restart_step_cpu": _summary(restart_steps),
		"renderer": RenderingServer.get_current_rendering_method(),
		"display": DisplayServer.get_name(),
		"meaning": "Wall clock on the container CPU. Load = scene + course build until the first frame; step = physics and vehicle animation of one 1/60 s race step. Not device FPS, no GPU frame time.",
		"failures": failures}
	print("[LoadVsStep] " + JSON.stringify(report))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join(course + "_load_vs_step.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "  "))
	game.abandoned = true
	game.queue_free()
	await process_frame
	print("[LoadVsStep] PASS" if failures.is_empty() else "[LoadVsStep] FAIL " + str(failures))
	quit(0 if failures.is_empty() else 1)
