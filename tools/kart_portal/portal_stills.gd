extends SceneTree
## Stills of Portal stations from the live race world (lap 1 of the given seed).
## Run under xvfb with a real renderer; headless produces no image.
## The camera is a separate viewer; the kart is not moved. The world
## environment is updated for the viewer's road distance.
## Frame time: mean/max of 30 rendered frames per shot (only a host value).
const SHOTS := [
	["10_schanze_asphalt", 468.0, 6.0, 4.0, 500.0],
	["11_himmel_warnportal", 1955.0, 0.0, 5.0, 2000.0],
	["12_himmel_kulisse", 2150.0, 4.0, 7.0, 2260.0],
	["13_uebergang_himmel_kristall", 2385.0, 0.0, 5.0, 2420.0],
	["14_kristall_warnportal", 2455.0, 0.0, 5.0, 2500.0],
	["15_kristall_kulisse", 2630.0, -3.0, 6.0, 2720.0],
	["16_orbit_warnportal", 3055.0, 0.0, 5.0, 3100.0],
	["17_orbit_kulisse_saturn", 3250.0, -6.0, 8.0, 3330.0],
	["18_finale_plattformen", 3650.0, 0.0, 6.0, 3740.0],
	["19_finale_kulisse", 3860.0, 2.0, 6.0, 3960.0],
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
	game.set_process(false)
	var events = game._portal_events_node()
	var worlds = game.world.get_node("LumoCity/PortalWelten")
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
		worlds.update(float(shot[1]))
		for i in 6:
			await process_frame
		var worst := 0
		var start := Time.get_ticks_usec()
		var last := start
		for i in 30:
			await process_frame
			var now := Time.get_ticks_usec()
			worst = maxi(worst, now - last)
			last = now
		var mean := float(last - start) / 30.0 / 1000.0
		var image := root.get_viewport().get_texture().get_image()
		var path := "%s/%s_%s.png" % [out, shot[0], sha.substr(0, 8)]
		image.save_png(path)
		print("[PortalStills] %s world=%s veil=%.2f frame_mean=%.1fms frame_max=%.1fms" % [path, worlds.last_world, worlds.last_veil, mean, worst / 1000.0])
	game.abandoned = true
	game.queue_free()
	await process_frame
	quit(0)
