extends "res://scripts/tests/kart_fleet_stats_regression.gd"
## Same live training fixtures for each untuned vehicle. Isolate user data.
func _run() -> void:
	var path := "user://fleet.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			path = arg.trim_prefix("--out=")
	game = load(GAME).instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.graphics_profile = "low"
	game.lightweight = true
	game.workshop = TUNING.new("fleet_comparison",0)
	game.workshop.save_enabled = false
	var rows := []
	var errors := 0
	for model in FLEET.KARTS:
		var run := await _run_top_speed(model.id)
		var stop := await _run_brake(model.id)
		var turn := await _run_turn(model.id)
		if game.selected_kart != model.id or run.t15 < 0 or stop <= 0 or turn <= 0:
			errors += 1
			push_error(model.id)
		rows.append({"id":model.id,"name":model.name,"stats":model.stats,"t15":run.t15+STEP,
			"mps":run.speed,"brake_m":stop,"turn_rad":turn})
		print("Fleet ",rows[-1])
		if rows.size()%4 == 0:
			await process_frame
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(rows,"\t"))
	file.close()
	game.abandoned = true
	game.queue_free()
	for i in 4:
		await process_frame
	print("FLEET_COMPARISON ",rows.size()," errors=",errors)
	quit(0 if errors == 0 and rows.size() == 24 else 1)
