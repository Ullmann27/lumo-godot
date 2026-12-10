extends SceneTree
## Aerial and side views of one stretch of a course for planning scenery work.
## Usage: LUMO_KART_REVIEW_DIR=/abs/dir godot --path . --script \
##   res://scripts/tests/kart_slice_aerial_capture.gd -- --track=sonnenhafen --from=450 --to=960
##   [--eye=metres,lateral,height --look=metres,lateral,height --name=drone]
const TRACKS = preload("res://scripts/games/kart_tracks.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")


func _initialize() -> void:
	call_deferred("_run")


func _option(name: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="):
			return argument.get_slice("=", 1)
	return fallback


func _run() -> void:
	var destination := OS.get_environment("LUMO_KART_REVIEW_DIR")
	if destination.is_empty() or DisplayServer.get_name() == "headless":
		printerr("[KartSliceAerial] Needs LUMO_KART_REVIEW_DIR and a native rendering window")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(destination)
	var track := _option("track", "sonnenhafen")
	root.size = Vector2i(1280, 720)
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.graphics_profile = _option("profile", "high")
	game.lightweight = game.graphics_profile == "low"
	await process_frame
	await process_frame
	game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet",
		"track": track, "difficulty": "flott"})
	game._end_preview()
	await physics_frame
	await physics_frame
	var world = game.world
	var from := float(_option("from", "0"))
	var to := minf(float(_option("to", str(world.length))), world.length - 1.0)
	var a: Vector3 = world.position_at(from, 0.0)
	var b: Vector3 = world.position_at(to, 0.0)
	var middle: Vector3 = world.position_at((from + to) * 0.5, 0.0)
	var centre := (a + b + middle) / 3.0
	var span := maxf(a.distance_to(b), 120.0)
	for layer in game.get_children():
		if layer is CanvasLayer:
			layer.visible = false
	var eye := Camera3D.new()
	eye.far = 2500.0
	eye.fov = 50.0
	root.add_child(eye)
	eye.make_current()
	var views := {
		"top": centre + Vector3(0.0, span * 1.25, 0.01),
		"north": centre + Vector3(0.0, span * 0.55, span * 0.95),
		"south": centre + Vector3(0.0, span * 0.55, -span * 0.95),
		"east": centre + Vector3(span * 0.95, span * 0.55, 0.0),
		"west": centre + Vector3(-span * 0.95, span * 0.55, 0.0),
	}
	# Optional drone view: --eye=metres,lateral,height --look=metres,lateral,height
	var targets := {}
	var drone := _option("eye", "").split_floats(",")
	var aim := _option("look", "").split_floats(",")
	if drone.size() == 3 and aim.size() == 3:
		eye.fov = 70.0
		views = {_option("name", "drone"): world.position_at(drone[0], drone[1]) + Vector3.UP * drone[2]}
		targets[_option("name", "drone")] = world.position_at(aim[0], aim[1]) + Vector3.UP * aim[2]
	var saved := 0
	for view: String in views:
		eye.position = views[view]
		eye.look_at(targets.get(view, centre), Vector3.FORWARD if view == "top" else Vector3.UP)
		for i in range(3):
			await process_frame
			await RenderingServer.frame_post_draw
		var file := destination.path_join("%s_aerial_%s.png" % [track, view])
		if root.get_texture().get_image().save_png(file) == OK:
			saved += 1
			print("[KartSliceAerial] " + file)
	eye.queue_free()
	var released: bool = await TEARDOWN.release_scene(self, game, "[KartSliceAerial]")
	print("[KartSliceAerial] %s: %d pictures" % ["PASS" if released else "FAIL", saved])
	quit(0 if released and saved == views.size() else 1)
