extends SceneTree
## Exact race scene and camera path, two deterministic physics ticks and a 120 Hz presentation midpoint.
## This does not claim renderer, phone FPS or course build-time validation.
var failures: PackedStringArray = []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		print("[KartPreviewInterpolation] FAIL ", message)

func _run() -> void:
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.reduced_motion = false
	game._start_selected_race({"track":"sonnenhafen", "mode":"race", "kart":"comet"})
	var smoother: Node = game.frame_smoother
	smoother.manual = true
	var step := 1.0 / 60.0
	game.preview_left = 3.05
	# Away from the start-of-preview camera discontinuity, in the fastest flight stretch.
	game._physics_process(step)
	smoother.end_tick()
	var before: Transform3D = game.camera.transform
	smoother.begin_tick()
	game._physics_process(step)
	var after: Transform3D = game.camera.transform
	var span := before.origin.distance_to(after.origin)
	_require(span > 6, "fixture camera must exceed the normal teleport limit: %.3fm" % span)
	smoother.end_tick()
	_require(smoother.tracked_count() == 7, "seven preview nodes: camera, player and five rivals")
	smoother.manual_fraction = 0.5
	smoother._process(0.0)
	var displayed: Transform3D = game.camera.transform
	_require(displayed.is_equal_approx(before.interpolate_with(after, 0.5)), "fast preview camera must display the half tick")
	smoother.begin_tick()
	_require(game.camera.transform.is_equal_approx(after), "physics camera pose must be restored exactly")
	game._end_preview()
	smoother.end_tick()
	_require(smoother.tracked_count() == 0, "stationary countdown no longer tracks the preview")
	game.racing = true
	var race_start: Transform3D = game.camera.transform
	smoother.end_tick()
	smoother.begin_tick()
	game.camera.position += Vector3(8,0,0)
	var race_reset: Transform3D = game.camera.transform
	smoother.end_tick()
	smoother._process(0.0)
	_require(not race_reset.is_equal_approx(race_start) and game.camera.transform.is_equal_approx(race_reset), "active-race camera must not interpolate a teleport")
	game.abandoned = true
	game.queue_free()
	await process_frame
	print("[KartPreviewInterpolation] %s checks=%d failures=%d fast_span_m=%.3f" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size(), span])
	quit(0 if failures.is_empty() else 1)
