extends SceneTree
## Bot 2: Belegbilder der aktiven Strecken-Ideen im echten Rennen (Renderer nötig, z. B. xvfb).
## Je Idee zwei Bilder: "warnung" (Schild voraus) und "mechanik" (Idee sichtbar im Zug).
## NUR IM TESTSKRIPT: Das Hilfefenster („Lumo zeigt es dir“) wird für die Aufnahme ausgeblendet.
## Kamera ist die normale Verfolgerkamera des Spiels, nichts wird verstellt.
const IDEAS = preload("res://scripts/games/kart_strecken/kart_track_ideas.gd")
const LINES = preload("res://scripts/tests/helpers/kart_track_ideas_lines.gd")
const STEP := 1.0 / 60.0
var output := "/tmp/lumo-kart-20261208/bot2-bilder"
var sha := "unbekannt"
var tag := ""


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


func _hide_guides(node: Node) -> void:
	var script: Script = node.get_script()
	if script != null and str(script.resource_path).ends_with("first_run_guide.gd"):
		(node as CanvasLayer).visible = false
	for child in node.get_children():
		_hide_guides(child)


func _shot(game, name: String) -> void:
	_hide_guides(root)
	for _i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = output.path_join("%s_%s_%s.png" % [tag, name, sha.substr(0, 8)])
	print("[TrackIdeasCapture] ", path, " ok=", root.get_texture().get_image().save_png(path) == OK, " msg=", game.message.text)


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
		game.intro_mode = "off"  # nur Testskript: Start-Film aus, sonst deckt er die Warnung ab
		root.add_child(game)
		game.set_physics_process(false)
		await process_frame
		game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": id, "difficulty": "flott"})
		game._end_preview()
		for _i in range(4):
			await process_frame
		game.countdown = 0
		game.racing = true
		game.auto_gas = true
		var rt = game.world.get_node("TrackIdeas")
		var idea: Dictionary = rt.idea
		var kind: String = str(idea.kind)
		tag = "%s_%s" % [id, kind]
		var at: float = float(idea.warning_at) - 110.0
		game.distance = at
		game.previous_road_distance = at
		game.player.transform = game.world.reset_transform(at, 0.0)
		game.player_heading = game._heading(at)
		game.player.rotation = Vector3(0, game.player_heading, 0)
		game.speed = 24.0
		game.physical_velocity = Vector3(-sin(game.player_heading), 0, -cos(game.player_heading)) * 24.0
		game.steering = 0.0
		# Bild 1: kurz nach dem Meldepunkt – Meldung steht, das Schild (22 m danach) ist voraus.
		var warned_shot := false
		var mech_target: float = {"kristall_echo": 45.0, "tempelpendel": 7.0, "leuchtturm": 25.0, "geysir_folge": -4.0, "sandwirbel": 15.0, "gluehwuermchen": -4.0, "sternschnuppen": 2.0, "turbinen_sog": 82.0, "lavazug": 8.0,
			"blitzableiter": 6.0, "ueberholhilfe": 12.0, "lorenkreuzung": 34.0}.get(kind, 10.0)
		var frames := 0
		var mech_done := false
		var rival_set := false
		# Kamera folgt dem Kart erst nach einigen Bildern: kurz einfahren, bevor gemessen wird.
		for _w in range(45):
			game._physics_process(STEP)
			if _w % 5 == 0:
				await process_frame
		while frames < 1500 and not mech_done:
			var d: float = fposmod(game.distance, game.world.length)
			var x: float = d - float(idea.start)
			if not warned_shot and d >= float(idea.warning_at) + 5.0:
				warned_shot = true
				await _shot(game, "1_warnung")

			if kind == "ueberholhilfe" and not rival_set and x >= -8.0 and game.opponents.size() > 0:
				# Wie im Live-Test: ein Rivale knapp voraus, sonst ist die Zone nie aktiv.
				rival_set = true
				game.opponent_distances[0] = d + 14.0
				game.opponents[0].transform = game.world.reset_transform(d + 14.0, 0.45 * float(idea.half))
			var ok_cond := true
			if kind == "tempelpendel":
				ok_cond = absf(rt.pendulum_lateral(game.elapsed, float(idea.half))) > 0.5 * float(idea.half)
			elif kind == "lorenkreuzung":
				ok_cond = bool(rt.lore_state(game.elapsed, float(idea.half)).crossing)
			elif kind == "geysir_folge":
				ok_cond = false
				for g in range(3):
					var ahead_m: float = 15.0 + 30.0 * g - x
					if ahead_m > 9.0 and ahead_m < 26.0 and rt.geyser_state(g, game.elapsed) == 2:
						ok_cond = true
			elif kind == "blitzableiter":
				ok_cond = rt.lightning_state(0, game.elapsed) == 1 or rt.lightning_state(1, game.elapsed) == 1 or rt.lightning_state(2, game.elapsed) == 1
			if warned_shot and x >= mech_target and ok_cond:
				mech_done = true
				break
			_steer_to(game, LINES.line(rt, kind, true, rt._player, game.elapsed, 0, x))
			game._physics_process(STEP)
			frames += 1
			if frames % 4 == 0:
				await process_frame
		await _shot(game, "2_mechanik")
		game.queue_free()
		for _i in range(3):
			await process_frame
	print("[TrackIdeasCapture] done")
	quit(0)
