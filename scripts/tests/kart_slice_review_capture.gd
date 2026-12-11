extends SceneTree
## Pictures from the real race camera along one stretch of a course, for a
## human look at a vertical slice. Not a gate.
## Usage (native renderer): LUMO_KART_REVIEW_DIR=/abs/dir godot --path . \
##   --script res://scripts/tests/kart_slice_review_capture.gd -- \
##   --track=sonnenhafen --from=450 --to=950 --step=50 [--profile=high] [--rivals=0|1]
const TRACKS = preload("res://scripts/games/kart_tracks.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
var game
var destination: String = ""
var saved: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _option(name: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="):
			return argument.get_slice("=", 1)
	return fallback


func _capture(track: String, at: float, rivals: bool) -> void:
	game.distance = at
	game.previous_road_distance = at
	game.player.transform = game.world.reset_transform(at)
	game.player_heading = game._heading(at)
	game.speed = 18.0
	game.physical_velocity = game.world.forward(at) * game.speed
	game.airborne = false
	game.vertical_speed = 0.0
	game.steering = 0.0
	for i in game.opponents.size():
		var ahead: float = at + (9.0 + float(i) * 3.0 if rivals else -60.0 - float(i) * 4.0)
		game.opponents[i].transform = game.world.reset_transform(ahead, -2.8 + float(i) * 1.4)
		game.opponent_distances[i] = ahead
		game.opponents[i].set_motion(16.0 + i, 0.0, false, false)
	game._update_vehicles(1.0 / 60.0)
	game._update_camera(1.0, true)
	game._update_hud()
	if is_instance_valid(game.world.production_tunnels):
		game.world.production_tunnels.update_light_focus(game.camera.position)
	for i in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var file := destination.path_join("%s_%04d.png" % [track, int(round(at))])
	if root.get_texture().get_image().save_png(file) != OK:
		printerr("[KartSliceReview] Cannot save " + file)
		quit(1)
		return
	saved += 1
	print("[KartSliceReview] " + file)


func _run() -> void:
	destination = OS.get_environment("LUMO_KART_REVIEW_DIR")
	if destination.is_empty() or DisplayServer.get_name() == "headless":
		printerr("[KartSliceReview] Needs LUMO_KART_REVIEW_DIR and a native rendering window")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(destination)
	var track := _option("track", "sonnenhafen")
	if not (track in TRACKS.IDS):
		printerr("[KartSliceReview] Unknown track " + track)
		quit(1)
		return
	var profile := _option("profile", "high")
	root.size = Vector2i(1280, 720)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = profile == "low"
	game.graphics_profile = profile
	game.reduced_motion = false
	await process_frame
	await process_frame
	game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet",
		"track": track, "difficulty": "flott"})
	game._end_preview()
	await physics_frame
	await physics_frame
	game.countdown = 0.0
	game.racing = true
	var length: float = game.world.length
	print("[KartSliceReview] %s length %.1f m" % [track, length])
	var at := float(_option("from", "0"))
	var to := minf(float(_option("to", str(length))), length - 1.0)
	var step := maxf(5.0, float(_option("step", "100")))
	var rivals := _option("rivals", "0") == "1"
	while at <= to:
		await _capture(track, at, rivals)
		at += step
	var released: bool = await TEARDOWN.release_scene(self, game, "[KartSliceReview]")
	print("[KartSliceReview] %s: %d pictures" % ["PASS" if released else "FAIL", saved])
	quit(0 if released and saved > 0 else 1)
