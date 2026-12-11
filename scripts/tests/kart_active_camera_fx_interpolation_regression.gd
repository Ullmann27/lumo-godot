extends SceneTree
## Actual race, DriveFx and FrameSmoother, deterministic midpoint and camera-local offsets.
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("[KartCameraFX] FAIL ", label)

func _run() -> void:
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.reduced_motion = false
	game._start_selected_race({"track":"sonnenhafen", "mode":"race", "kart":"comet"})
	game._end_preview()
	game.racing = true
	var camera: Camera3D = game.camera
	var fx: Node = game.drive_fx
	var smoother: Node = game.frame_smoother
	smoother.manual = true
	smoother.manual_fraction = 0.5
	fx.set_process(false)
	fx.set_physics_process(false)
	var before := Transform3D(Basis(Vector3.UP, 0.41), Vector3(20,4,7))
	var after := Transform3D(Basis(Vector3.UP, 0.63), Vector3(22,4,8))
	camera.transform = before
	smoother.end_tick()
	smoother.begin_tick()
	camera.transform = after
	smoother.end_tick()
	fx.shake = 0.15
	fx._shake_phase = 0.034
	game.rocket_flight.assist = 0.65
	var offset := Transform3D(Basis.IDENTITY, fx.camera_shake() + fx.camera_body_offset())
	var rocket: Transform3D = game.rocket_flight.offset_for(camera)
	_require(offset.origin.length() > 0.03 and rocket.origin.length() > 0.03, "controlled camera has distinct nonzero DriveFx and rocket offsets")
	var adopted: int = smoother.adopted_writes
	fx._process(0.0)
	smoother._process(0.0)
	var expected := before.interpolate_with(after,0.5) * offset * rocket
	_require(camera.transform.is_equal_approx(expected), "show interpolation midpoint plus exactly one instance of both FX")
	_require(smoother.adopted_writes == adopted, "DriveFx must not look like a foreign camera write")
	fx._process(0.0)
	smoother._process(0.0)
	_require(camera.transform.is_equal_approx(expected), "repeated drawing does not accumulate FX or wipe interpolation")
	smoother.begin_tick()
	fx._physics_process(0.0)
	_require(camera.transform.is_equal_approx(after), "physics camera transform is exact before next tick")
	var teleport := Transform3D(after.basis, after.origin + Vector3(9.0,0,0))
	camera.transform = teleport
	smoother.end_tick()
	fx._process(0.0)
	smoother._process(0.0)
	_require(camera.transform.is_equal_approx(teleport * offset * rocket), "teleport snaps before camera FX")
	smoother.begin_tick()
	fx._physics_process(0.0)
	game.rocket_flight.assist = 0.0
	game.paused = true
	camera.transform = teleport
	smoother.end_tick()
	fx._process(0.0)
	smoother._process(0.0)
	_require(camera.transform.is_equal_approx(teleport), "pause does not apply the DriveFx positional jolt")
	smoother.restore_all()
	game.paused = false
	game.finished = true
	camera.fov = 70.0
	fx.photo_finish._seen_finish = true
	fx.photo_finish.start()
	fx._process(0.0)
	_require(camera.fov < 69.0, "photo-finish zoom is still applied")
	fx._physics_process(0.0)
	_require(is_equal_approx(camera.fov, 70.0), "photo-finish zoom is restored before physics")
	fx.photo_finish.stop()
	game.abandoned = true
	game.queue_free()
	await process_frame
	print("[KartCameraFX] %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
