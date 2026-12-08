extends SceneTree
## Bot 2: Standbilder der aktiven Strecken-Ideen im echten Rennen (Renderer nötig, z. B. xvfb).
const IDEAS = preload("res://scripts/games/kart_strecken/kart_track_ideas.gd")
const LINES = preload("res://scripts/tests/helpers/kart_track_ideas_lines.gd")
const STEP := 1.0 / 60.0
var output := "/tmp/lumo-kart-20261208/bot2-bilder"
var sha := "unbekannt"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
		if arg.begins_with("--sha="):
			sha = arg.trim_prefix("--sha=")
	call_deferred("_run")

func _steer_to(game, lateral: float) -> void:
	var target: Vector3 = game.world.position_at(game.previous_road_distance + 8.0, lateral)
	var direction: Vector3 = target - game.player.position
	game.steering = clampf(-angle_difference(game.player_heading, atan2(-direction.x, -direction.z)) * 2.3, -1, 1)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var only: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tracks="):
			only = Array(arg.substr(9).split(","))
	for id in IDEAS.IDEAS:
		if not IDEAS.is_ready(id) or (not only.is_empty() and not only.has(id)):
			continue
		var game = load("res://scenes/games/kart_island.tscn").instantiate()
		root.add_child(game)
		game.set_physics_process(false)
		await process_frame
		game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": id, "difficulty": "flott"})
		game._end_preview()
		for _i in range(4):
			await process_frame
		game.set_physics_process(false)
		game.countdown = 0
		game.racing = true
		game.auto_gas = true
		var rt = game.world.get_node("TrackIdeas")
		var idea: Dictionary = rt.idea
		var at: float = float(idea.warning_at) - 20.0
		game.distance = at
		game.previous_road_distance = at
		game.player.transform = game.world.reset_transform(at, 0.0)
		game.player_heading = game._heading(at)
		game.player.rotation = Vector3(0, game.player_heading, 0)
		game.speed = 30.0
		var target_x: float = {"kristall_echo": 45.0, "tempelpendel": 5.0, "turbinen_sog": 20.0, "lavazug": 25.0,
			"blitzableiter": 5.0, "ueberholhilfe": 5.0, "lorenkreuzung": 30.0}.get(str(idea.kind), 10.0)
		var frames := 0
		while frames < 900 and fposmod(game.distance, game.world.length) - float(idea.start) < target_x:
			var x: float = fposmod(game.distance, game.world.length) - float(idea.start)
			_steer_to(game, LINES.line(rt, str(idea.kind), true, rt._player, game.elapsed, 0, x))
			game._physics_process(STEP)
			frames += 1
			if frames % 6 == 0:
				await process_frame
		# Kamera: schräg hinter dem Kart mit Blick auf die Strecken-Idee (wie kart_track_pieces_regression).
		var focus_d: float = float(idea.start) + {"kristall_echo": 70.0, "tempelpendel": 22.0, "turbinen_sog": 55.0,
			"lavazug": float(rt._player.get("train", 30.0)) - 10.0, "blitzableiter": 15.0, "ueberholhilfe": 0.0,
			"lorenkreuzung": 50.0}.get(str(idea.kind), 20.0)
		var basis: Basis = game.world.frame(focus_d)
		var focus: Vector3 = game.world.position_at(focus_d, 0.0) + basis.y * 1.5
		game.set_process(false)
		game.safe_ui.visible = false
		game.camera.position = game.world.position_at(focus_d + 26.0, 2.0) + basis.y * 7.0
		game.camera.look_at(focus, Vector3.UP)
		for _i in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		var path: String = output.path_join("%s_%s_%s.png" % [id, str(idea.kind), sha.substr(0, 8)])
		var image: Image = root.get_texture().get_image()
		print("[TrackIdeasCapture] ", path, " ok=", image.save_png(path) == OK, " msg=", game.message.text)
		game.queue_free()
		for _i in range(3):
			await process_frame
	print("[TrackIdeasCapture] done")
	quit(0)
