extends SceneTree
## Stills of Portal stations from the live race world (lap 1 of the given seed).
## Run under xvfb with a real renderer; headless produces no image.
## Camera is a separate viewer; the kart and race state are not moved.
const SHOTS := [
	["01_city_warnung_fontaenen", 70.0, 0.0, 6.0, 200.0],
	["02_city_dachsprung", 470.0, 9.0, 5.0, 500.0],
	["03_dino_tempelsaeule", 770.0, -6.0, 5.0, 800.0],
	["04_ozean_windwal", 1370.0, 4.0, 4.0, 1405.0],
	["05_himmel_luftschiff", 1960.0, -5.0, 6.0, 2030.0],
	["06_kristall_musikplatten", 2470.0, 0.0, 6.0, 2500.0],
	["07_orbit_saturn", 3260.0, -8.0, 8.0, 3330.0],
	["08_finale_plattformen", 3660.0, 3.0, 6.0, 3700.0],
]
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_environment("PORTAL_STILLS_DIR")
	var sha := OS.get_environment("PORTAL_SOURCE_SHA")
	var scene := load("res://scenes/games/kart_island.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	if not game.start_portal_city_qa(20261208):
		quit(1)
		return
	var events = game._portal_events_node()
	game.racing = false
	var camera := Camera3D.new()
	camera.fov = 62.0
	camera.far = 3000.0
	game.world.add_child(camera)
	for i in 30:
		await process_frame
	for shot in SHOTS:
		var eye: Transform3D = events._placement(float(shot[1]), float(shot[2]))
		var look: Transform3D = events._placement(float(shot[4]), 0.0)
		camera.global_position = eye.origin + eye.basis.y * float(shot[3])
		camera.look_at(look.origin + look.basis.y * 2.5, Vector3.UP)
		camera.make_current()
		for i in 8:
			await process_frame
		var image := root.get_viewport().get_texture().get_image()
		var path := "%s/%s_%s.png" % [out, shot[0], sha.substr(0, 8)]
		image.save_png(path)
		print("[PortalStills] ", path, " ", image.get_size())
	game.abandoned = true
	game.queue_free()
	await process_frame
	quit(0)
