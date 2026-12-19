extends "res://scripts/tests/kart_reference_runtime_capture.gd"
## Capture a complete match with ordinary steering, acceleration and action.
## No hits, ball impulses, transforms, scores or timers are injected.
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(640,360)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.graphics_profile = "low"
	game.lightweight = true
	game.race_seed = test_seed
	game._start_selected_race({"mode":"arena","driver":"fox","kart":test_kart,
		"track":"sonnenhafen","arena_rule":part,"difficulty":test_difficulty})
	await process_frame
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(640,360)
	game.countdown = 0.0
	game.racing = true
	game.auto_gas = true
	game.gas_held = true
	if is_instance_valid(game.first_run_guide):
		game.first_run_guide.hide()
	var actors := [game.player]
	actors.append_array(game.opponents)
	for actor in actors:
		actor.set_process(false)
	var frames := 0
	var events := []
	var previous := []
	var stride := 10 if part == "soccer" else 15
	for tick in range(1,9300):
		var current := []
		if part == "soccer":
			var ball = game.ball.state
			var aim: Vector3 = ball.p + 0.12*ball.v - game.player.position
			game.steering = clampf(-angle_difference(game.player_heading,atan2(-aim.x,-aim.z))*2.4,-1,1)
			if aim.length() < 3.2 and tick%6 == 0:
				game._use_item()
			current = [ball.last,ball.touch,ball.score[0],ball.score[1]]
		else:
			game.steering = 0.58+0.36*sin(game.elapsed)
			if tick % 34 == 0:
				game._use_item()
			for s in game.combat.states:
				current.append([s.hearts,s.disabled,s.life])
		if previous != current:
			events.append([game.elapsed,current])
			previous = current
		game._physics_process(STEP)
		for actor in actors:
			actor._process(STEP)
		if tick%stride == 0 or game.finished:
			frames += 1
			await _video_frame_to(output,frames)
		if game.finished:
			break
	_require(game.finished, "End of match")
	_write(output.path_join("events.json"),{"result":game.result_payload,"events":events,
		"seconds":game.elapsed,"fps":60/stride,"seed":test_seed})
	print("Match ",part," ",game.elapsed," ",frames," ",game.result_payload)
	game.abandoned = true
	quit(0 if failures.is_empty() else 1)
