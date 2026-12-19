extends "res://scripts/tests/kart_reference_runtime_capture.gd"
## One uncut lap from live controls. Use one fresh capture directory per run.
## --follow-milo only adjusts accelerator, brake and steering through the
## acceptance driver. No kart transform or simulation clock is overridden.
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(640,360)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	game.intro_mode = "off"
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.graphics_profile = "low"
	game.lightweight = true
	game.race_seed = test_seed
	var args := OS.get_cmdline_user_args()
	var stride := 15 if "--four-fps" in args else 10
	if "--max-tuning" in args:
		var workshop = game._ensure_workshop()
		workshop.save_enabled = false
		workshop.levels[test_kart] = {}
		for part_spec in workshop.PARTS:
			workshop.levels[test_kart][part_spec.id] = workshop.MAX_LEVEL
	game._start_selected_race({"mode":"race","driver":"fox","kart":test_kart,"track":part,"difficulty":test_difficulty})
	await process_frame
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(640,360)
	input_driver = INPUT_DRIVER.new(game)
	game.countdown = 0.0
	game.preview_left = 0.0
	game.racing = true
	game.auto_gas = true
	game.gas_held = true
	game.save_timer = 0.0
	game.player.set_process(false)
	for rival in game.opponents:
		rival.set_process(false)
	if is_instance_valid(game.first_run_guide): game.first_run_guide.hide()
	for frame in range(1,11000):
		if "--follow-milo" in args and part=="tiefenrausch" and game.distance < 1230:
			var lead: float = game.opponent_distances[0]-game.distance
			fixture_speed = clampf(absf(game.opponents[0].motion_speed)+(lead-17.0)*0.78,15.0,45.0)
			if game.distance < 520:
				fixture_lane = -4.7
			else:
				fixture_lane = INF
		else:
			fixture_speed = -1.0
		_tick()
		if frame % stride == 0:
			await _video_frame_to(output,frame/stride)
		if frame % 300 == 0:
			print(frame," ",game.distance," ",game.reset_count," milo ",game.opponent_distances[0]," ",game.opponent_lanes[0])
		if game.distance >= game.track_length+15:
			break
	print("lap ",game.elapsed," ",game.checkpoint_index," ",game.reset_count)
	_write(output.path_join("events.json"), {"events":game.reference_runtime.evidence if is_instance_valid(game.reference_runtime) else [],
		"seconds":game.elapsed,"checkpoints":game.checkpoint_index,"resets":game.reset_count,
		"kart":game.selected_kart,"factors":game.kart_factors,"difficulty":game.difficulty,
		"track":part,"fps":60/stride,"seed":test_seed})
	_require(game.checkpoint_index == 8 and game.reset_count == 0,"clean lap")
	if is_instance_valid(game.reference_runtime):
		_require(game.reference_runtime.completed_passages.has(Vector2i(-1,0)) == ("--alternate" in args),"player path")
	game.abandoned = true
	quit(0 if failures.is_empty() else 1)
