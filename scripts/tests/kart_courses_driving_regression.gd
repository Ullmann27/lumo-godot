extends SceneTree
## End-to-end physics course completion. The test supplies ordinary input only.
const REFERENCES = preload("res://scripts/games/kart_reference_courses.gd")
const INPUT_PILOT = preload("res://scripts/tests/kart_reference_input_pilot.gd")
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Fester Seed: Platz, Zeit und Rücksetzer dürfen nicht vom Zufall der Item-Ziehung abhängen.
	var race_seed: int = 20261118
	var selected: Array[String] = preload("res://scripts/games/kart_tracks.gd").IDS.duplicate()
	for argument in OS.get_cmdline_user_args():
		if str(argument).begins_with("--tracks="):
			selected.clear()
			for track_id in str(argument).trim_prefix("--tracks=").split(","):
				assert(track_id in preload("res://scripts/games/kart_tracks.gd").IDS)
				selected.append(track_id)
		elif str(argument).begins_with("--seed="):
			race_seed = int(str(argument).trim_prefix("--seed="))
	assert(not selected.is_empty())
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = true
	await process_frame
	for track in selected:
		game.race_seed = race_seed
		game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": track, "difficulty": "flott"})
		await process_frame
		game.countdown = 0
		game.racing = true
		var frames: int = 0
		var reference: bool = REFERENCES.has(track)
		# The measured two-lap mine race is about205s; the old183s budget
		# predates this course. Preserve a finite300s budget for both new routes.
		var frame_limit: int = 18000 if reference else 11000
		if reference:
			game.auto_gas = true
			game.gas_held = true
		while not game.finished and frames < frame_limit:
			if reference:
				INPUT_PILOT.drive(game)
			else:
				var target: Vector3 = game.world.position_at(game.previous_road_distance + 9.0, 0)
				var direction: Vector3 = target - game.player.position
				var heading: float = atan2(-direction.x, -direction.z)
				game.steering = clampf(-angle_difference(game.player_heading, heading) * 2.3, -1, 1)
			game._physics_process(1.0 / 60)
			frames += 1
			if frames % 60 == 0:
				await process_frame
		assert(game.finished, "Every selected track must be finishable with physical steering, braking and timing")
		assert(game.checkpoint_index == 16, "Two laps cross all sixteen ordered gates")
		assert(game.reset_count == 0, "A correctly prepared drive must complete every challenge without a reset")
		if track == "tiefenrausch":
			assert(game.loop_count >= 2, "The mandatory loop must complete on both laps")
			assert(game.reference_runtime.measured_normal_mps > 1.0, "The mine needs an actual ordinary-speed baseline")
			var measured_ratio: float = float(game.reference_runtime.measured_peak_ratio)
			assert(measured_ratio >= 4.97 and measured_ratio <= 5.03, "The mine must reach the measured x5 speed")
		print("[KartCourseDriving] %s: two laps, %.2fs, no resets, place%d, seed %d" % [track, game.elapsed, int(game.result_payload.place), race_seed])
	await process_frame
	game.abandoned = true
	game.queue_free()
	await process_frame
	print("[KartCourseDriving] PASS: %d selected courses completed through physical steering" % selected.size())
	# AudioServer releases stopped stream playbacks on its asynchronous mix thread.
	await create_timer(0.12).timeout
	quit(0)
