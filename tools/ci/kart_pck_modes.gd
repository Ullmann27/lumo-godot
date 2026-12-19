extends SceneTree
## External probe. Run with an isolated XDG_DATA_HOME and the exported pack.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(1280,720)
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.lightweight = true
	var errors := 0
	var modes := {"arena":90,"arena_battle":60,"workshop":120,"soccer":120,
		"assist":120,"blitz":120,"ball_module":120,"combat_race":0,"explore":0,"race":0}
	var configs := {}
	game._show_reference_landing()
	game.reference_landing._feature_tiles["tuning"].pressed.emit()
	await process_frame
	var view = game.garage.workshop_view
	if not is_instance_valid(view) or not view.is_visible_in_tree() or view.dyno_display.peak <= 0:
		errors += 1
	else:
		print("PACK_TUNING ",view.kart_id," ",view.dyno_display.peak)
	game.garage._close_workshop()
	await process_frame
	game._show_reference_landing()
	for id in modes:
		game._reference_select_mode(id)
		var setup: Dictionary = game.garage.setup.duplicate(true)
		setup.track = "apex_lagune" if id == "race" else "tiefenrausch"
		configs[id] = setup
	for id in modes:
		game._start_selected_race(configs[id])
		await process_frame
		game.countdown = 0.0
		game.preview_left = 0.0
		game.racing = true
		for i in 12:
			game._physics_process(1.0/60)
		var ok: bool = game.elapsed > 0 and not game.finished
		if modes[id] > 0:
			ok = ok and game.mode == "arena" and game.arena_time_limit() == modes[id]
		match id:
			"arena": ok = ok and not is_instance_valid(game.battle) and game.gems.size() > 0
			"arena_battle": ok = ok and is_instance_valid(game.battle) and game.combat == null
			"workshop": ok = ok and is_instance_valid(game.battle) and game.combat != null
			"combat_race","race":
				ok = ok and game.mode == "race" and (game.combat != null) == (id == "combat_race")
				ok = ok and game.world.has_meta("kart_route") and game.race_laps() == 2
			"explore": ok = ok and game.mode == "training" and is_instance_valid(game.outing)
			_: ok = ok and is_instance_valid(game.ball) and game.ball.variant == id and game.ball.state.clock > 0
		print("PACK_MODE ",id," ",ok," seconds=",modes[id])
		if not ok:
			errors += 1
	game.abandoned = true
	game.queue_free()
	for i in 5:
		await process_frame
	print("PACK_MODES tests=",modes.size()," errors=",errors)
	quit(0 if errors == 0 else 1)
