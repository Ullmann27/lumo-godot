extends SceneTree
## Bildfolge der Abschüsse aus der echten Rennkamera: Raketentreffer (Rivale wirbelt hoch),
## Meteortreffer (Lavabecken) und das Kind selbst getroffen. Kein Prüfschritt und keine
## Abnahmeschranke: schreibt nur PNGs und die gemessene Hebung und Bremsung dazu, prüft
## nichts und endet immer mit 0. Geprüft wird in kart_rocket_presentation_regression.gd.
## Aufruf (echter Renderer): LUMO_KNOCKOUT_DIR=/abs/dir godot --path . \
##   --script res://scripts/tests/kart_knockout_capture.gd -- [WxH]
const STEP: float = 1.0 / 60.0
var game
var destination: String = ""
var at: float = 0.0
var frozen: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _place(rival_offsets: Array) -> void:
	game.distance = at
	game.previous_road_distance = at
	game.lane = 0.0
	game.player.transform = game.world.reset_transform(at)
	game.player_heading = game._heading(at)
	game.speed = 18.0
	game.physical_velocity = game.world.forward(at) * game.speed
	for i in game.opponents.size():
		var entry: Array = rival_offsets[i] if i < rival_offsets.size() else [-40.0 - i * 3.0, 0.0]
		var d: float = at + float(entry[0])
		game.opponents[i].transform = game.world.reset_transform(d, float(entry[1]))
		game.opponent_distances[i] = d
		game.opponent_lanes[i] = float(entry[1])
		game.opponent_headings[i] = game._heading(d)


func _tick(seconds: float, rival_offsets: Array) -> void:
	for _frame in range(maxi(1, int(round(seconds / STEP)))):
		_place(rival_offsets)
		game._update_gameplay_layer(STEP)
		game._sync_rival_item_fx_all()
		game._update_vehicles(STEP)
		game._update_camera(STEP)
		game._update_hud()
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var file := destination.path_join(name + ".png")
	if root.get_texture().get_image().save_png(file) != OK:
		printerr("[KnockoutCapture] Cannot save " + file)
		return
	print("[KnockoutCapture] ", file)


func _run() -> void:
	destination = OS.get_environment("LUMO_KNOCKOUT_DIR")
	if destination.is_empty() or DisplayServer.get_name() == "headless":
		printerr("[KnockoutCapture] Needs LUMO_KNOCKOUT_DIR and a native rendering window")
		quit(1)
		return
	var window_size := Vector2i(1600, 720)
	for argument in OS.get_cmdline_user_args():
		if "x" in argument:
			window_size = Vector2i(int(argument.get_slice("x", 0)), int(argument.get_slice("x", 1)))
	DirAccess.make_dir_recursive_absolute(destination)
	DisplayServer.window_set_size(window_size)
	root.size = window_size
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = false
	game.graphics_profile = "high"
	await process_frame
	await process_frame
	game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": "sonnenhafen", "difficulty": "flott"})
	game._end_preview()
	await physics_frame
	await physics_frame
	game.countdown = 0.0
	game.racing = true
	game.message.text = ""
	at = game.world.length * 0.2
	var ahead: Array = [[11.0, 0.6], [-45.0, 1.2], [-52.0, -3.0], [-60.0, 2.0], [-70.0, -2.0]]
	await _tick(0.4, ahead)
	# 1) Rakete trifft den Rivalen vorn.
	var rival: Node3D = game.opponents[0]
	game._apply_item_event({
		"type": "hit", "target": 0, "source": -1, "item": "star_rocket",
		"spin": game.ITEM_CATALOG.number("star_rocket", "spin_seconds", 1.0),
		"position": rival.global_position + Vector3.UP * 0.8,
	})
	var total: float = game.opponent_spin_totals[0]
	var peak: float = 0.0
	var steps := [0.12, 0.3, 0.3, 0.35, 0.4, 0.45, 0.45]
	var clock: float = 0.0
	for index in steps.size():
		await _tick(steps[index], ahead)
		clock += steps[index]
		peak = maxf(peak, game.rocket_flight.tumble_lift(0))
		await _shot("rakete_%d_%.2fs" % [index, clock])
	print("[KnockoutCapture] Rakete: Trefferzeit %.2f s, höchste Hebung %.2f m, Tempofaktor Mitte %.2f" % [
		total, peak, game.RACE_RULES.knock_factor(0.5)
	])
	var near: Array = [[7.0, 0.9], [-45.0, 1.2], [-52.0, -3.0], [-60.0, 2.0], [-70.0, -2.0]]
	await _tick(0.6, near)
	# 2) Meteor trifft den Rivalen vorn (Lavabecken).
	game.opponent_grace_times[0] = 0.0
	var meteor = game.item_ext.effect("fire_meteor")
	var entry := {
		"owner": -1, "item": "fire_meteor", "age": 0.5, "phase": "fly",
		"progress": game.opponent_distances[0], "lateral": game.opponent_lanes[0], "target": 0,
	}
	meteor.active.append(entry)
	meteor._hit(entry, 0)
	clock = 0.0
	for index in 5:
		var wait: float = [0.1, 0.35, 0.5, 0.6, 0.7][index]
		for _frame in range(int(round(wait / STEP))):
			_place(near)
			game._update_gameplay_layer(STEP)
			game._sync_rival_item_fx_all()
			game._update_vehicles(STEP)
			game._update_camera(STEP)
			await process_frame
		clock += wait
		await _shot("meteor_%d_%.2fs" % [index, clock])
		print("[KnockoutCapture] Meteor t=%.2f Tempofaktor %.2f" % [clock, game.item_ext.speed_factor(0)])
	await _tick(1.0, near)
	# 3) Das Kind selbst wird von einer Rakete getroffen.
	game.player_grace_time = 0.0
	game.rocket_fairness.reset()
	game.elapsed = maxf(game.elapsed, 40.0)
	game._apply_item_event({
		"type": "hit", "target": -1, "source": 1, "item": "star_rocket",
		"spin": game.ITEM_CATALOG.number("star_rocket", "spin_seconds", 1.0),
		"position": game.player.global_position + Vector3.UP * 0.8,
	})
	print("[KnockoutCapture] Kind: Trefferzeit %.2f s" % game.player_spin_total)
	clock = 0.0
	for index in 5:
		var wait: float = [0.25, 0.4, 0.45, 0.5, 0.6][index]
		await _tick(wait, ahead)
		clock += wait
		await _shot("kind_%d_%.2fs" % [index, clock])
	print("[KnockoutCapture] Aufnahme fertig. Das ist kein Prüfschritt und keine Abnahme: Die Bilder muss ein Mensch ansehen.")
	quit(0)
