extends SceneTree
## Bot 2 (8.12.2026): Strecken-Ideen im ECHTEN Rennen (kart_island.tscn, echte Fahrphysik,
## echte Rivalen). Je Strecke: Kart wird 20 m vor das Warnschild gesetzt (wie in
## kart_track_pieces_regression.gd) und fährt mit Auto-Gas und Lenkung durch den Abschnitt.
## Nachweis: Warnung, Einfahrt, Auslösung (Stats des Laufzeit-Knotens), Turbo/Bremse im Spiel.
## Headless – kein Sicht- oder Gerätebeleg.
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const IDEAS = preload("res://scripts/games/kart_strecken/kart_track_ideas.gd")
const LINES = preload("res://scripts/tests/helpers/kart_track_ideas_lines.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const STEP := 1.0 / 60.0
var checks := 0
var failures: Array[String] = []
var rows: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures.append(text)
		printerr("[TrackIdeasLive] FAIL ", text)


func _place(game, at: float, lateral: float, speed: float) -> void:
	game.distance = at
	game.previous_road_distance = at
	game.player.transform = game.world.reset_transform(at, lateral)
	game.player_heading = game._heading(at)
	game.player.rotation = Vector3(0, game.player_heading, 0)
	game.speed = speed
	game.physical_velocity = Vector3(-sin(game.player_heading), 0, -cos(game.player_heading)) * speed
	game.airborne = false
	game.boost_time = 0.0
	game.steering = 0.0


func _steer_to(game, lateral: float) -> void:
	var target: Vector3 = game.world.position_at(game.previous_road_distance + 8.0, lateral)
	var direction: Vector3 = target - game.player.position
	game.steering = clampf(-angle_difference(game.player_heading, atan2(-direction.x, -direction.z)) * 2.3, -1, 1)


func _drive(game, rt, good: bool) -> Dictionary:
	var idea: Dictionary = rt.idea
	var kind: String = str(idea.kind)
	for key in rt.stats:
		rt.stats[key] = 0
	rt.events.clear()
	rt._player.clear()
	_place(game, float(idea.warning_at) - 20.0, 0.0, 24.0)
	if kind == "ueberholhilfe" and good and game.opponents.size() > 0:
		# Testaufbau: ein Rivale 15 m vor dem Spieler (sonst steht das Feld am Start).
		var ahead: float = float(idea.start) - 15.0
		game.opponent_distances[0] = ahead
		game.opponents[0].transform = game.world.reset_transform(ahead, 0.0)
	var boost_seen := false
	var factor_min := 1.0
	var speed_min := INF
	var frames := 0
	var lap: int = 0
	while frames < 1500 and fposmod(game.distance, game.world.length) < float(idea.end) + 6.0:
		var x: float = fposmod(game.distance, game.world.length) - float(idea.start)
		_steer_to(game, LINES.line(rt, kind, good, rt._player, game.elapsed, lap, x))
		var boost_before: float = game.boost_time
		game._physics_process(STEP)
		if game.boost_time > boost_before + 0.05:
			boost_seen = true
		factor_min = minf(factor_min, float(game.player.get_meta("roadside_speed_factor", 1.0)))
		if x > 0.0:
			speed_min = minf(speed_min, game.speed)
		frames += 1
	return {"stats": rt.stats.duplicate(), "events": rt.events.duplicate(true), "boost_seen": boost_seen,
		"factor_min": snappedf(factor_min, 0.001), "speed_min_in_zone": snappedf(speed_min, 0.1),
		"frames": frames, "end_distance": snappedf(fposmod(game.distance, game.world.length), 0.1),
		"shield": snappedf(game.shield_time, 0.01)}


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var host = root.get_node_or_null("HostBridge")
	if host != null:
		host._options["childKey"] = "kart_track_ideas_%d" % Time.get_ticks_usec()
	var only: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tracks="):
			only = Array(arg.substr(9).split(","))
	for entry in CATALOG.TRACKS:
		var id: String = str(entry.id)
		if not only.is_empty() and not only.has(id):
			continue
		var started := Time.get_ticks_msec()
		var game = load("res://scenes/games/kart_island.tscn").instantiate()
		root.add_child(game)
		game.set_physics_process(false)
		await process_frame
		game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": id, "difficulty": "flott"})
		game._end_preview()
		await process_frame
		await process_frame
		game.countdown = 0
		game.racing = true
		game.auto_gas = true
		var rt = game.world.get_node_or_null("TrackIdeas")
		_check(rt != null, id + ": Laufzeit-Knoten TrackIdeas im echten Rennen")
		if rt == null or not rt.active():
			# Nicht-fertige Idee (Darstellung offen) muss im Rennen komplett aus sein.
			_check(not IDEAS.is_ready(id), id + ": fertige Idee ist aktiv")
			_check(rt == null or rt.get_child_count() == 0, id + ": ausgeschaltete Idee baut nichts")
			rows.append({"track": id, "ready": false, "kind": str(IDEAS.IDEAS.get(id, {}).get("kind", ""))})
			print("[TrackIdeasLive] ", id, " AUS (Darstellung offen)")
			_check(await TEARDOWN.release_scene(self, game, "[TrackIdeasLive]"), id + ": Rennszene schließt")
			continue
		_check(game.track_ideas == rt, id + ": Renn-Controller hält die Idee")
		var kind: String = str(rt.idea.kind)
		var good: Dictionary = _drive(game, rt, true)
		var bad: Dictionary = _drive(game, rt, false)
		var gs: Dictionary = good.stats
		_check(int(gs.warned) >= 1, id + ": Warnung im Rennen ausgelöst")
		_check(int(gs.entered) >= 1, id + ": Einfahrt im Rennen erkannt")
		_check(int(gs.triggered) + int(bad.stats.triggered) >= 1, id + ": Mechanik im Rennen ausgelöst")
		if kind == "tempelpendel":
			# Meldungs-Vorrang: Warnung bleibt stehen, fremde Meldung (z. B. Lasso) wartet.
			game.message.text = ""
			rt._message_priority(game, {"text": "PENDEL-WARNUNG", "warned": true, "event": "", "boost": 0.0}, 0.016)
			_check(game.message.text == "PENDEL-WARNUNG", id + ": Warnung wird angezeigt")
			game.message.text = "Lasso links – ausweichen"
			rt._message_priority(game, {"text": "", "warned": false, "event": "", "boost": 0.0}, 0.5)
			_check(game.message.text == "PENDEL-WARNUNG", id + ": fremde Meldung überschreibt die Pendel-Warnung nicht")
			rt._message_priority(game, {"text": "", "warned": false, "event": "", "boost": 0.0}, 2.0)
			_check(game.message.text == "Lasso links – ausweichen", id + ": fremde Meldung kommt danach dran")
		var rival_meta_ok := true
		for rival in game.opponents:
			if float(rival.get_meta("roadside_speed_factor", 1.0)) > 1.0:
				rival_meta_ok = false
		_check(rival_meta_ok, id + ": Rivalen-Tempofaktor nie über 1")
		var views: int = rt.get_child_count()
		_check(views >= 2, id + ": Warnschild und Modelle gebaut (%d)" % views)
		var assets_ok := true
		for child in rt.get_children():
			if child is MeshInstance3D:
				assets_ok = false
		_check(assets_ok, id + ": keine losen Primitive als Spielobjekte (nur Original-Modelle + Schild)")
		rows.append({"track": id, "ready": true, "kind": kind, "start_m": snappedf(float(rt.idea.start), 0.1), "views": views,
			"good": good, "bad": bad, "build_and_drive_ms": Time.get_ticks_msec() - started})
		print("[TrackIdeasLive] ", id, " ", kind, " good=", JSON.stringify(good.stats), " boost=", good.boost_seen,
			" bad=", JSON.stringify(bad.stats), " factor_min_bad=", bad.factor_min)
		_check(await TEARDOWN.release_scene(self, game, "[TrackIdeasLive]"), id + ": Rennszene schließt")
	print("TRACK_IDEAS_LIVE_JSON " + JSON.stringify(rows))
	print("TRACK_IDEAS_LIVE_%s tracks=%d checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL", rows.size(), checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
