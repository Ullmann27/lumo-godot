extends SceneTree
## End-to-end physics course completion. Test inputs use the actual controller.
## Legacy circuits keep their centre-line steering check; authored hazards use
## the same input-only driver as the strict reference full-race capture.
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const INPUT_DRIVER = preload("res://scripts/tests/kart_reference_input_driver.gd")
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
		var is_reference: bool = COURSES.has(track)
		var input_driver: Variant = INPUT_DRIVER.new(game) if is_reference else null
		if is_reference:
			game.preview_left = 0.0
			game.auto_gas = true
			game.gas_held = true
		# The original 183-second limit predates the 6.18-km mine. Reference
		# acceptance uses the same finite 900-second simulation bound here.
		# Circuits race two laps; the Portal-Expedition is a three-lap Grand Prix
		# (about 12 km). Keep the original per-lap budget instead of a flat cap.
		var laps: int = game.race_laps()
		var maximum_frames: int = 54000 if is_reference else 5500 * laps
		var refresh_jump: Dictionary = {}
		var refresh_pads: Array[int] = []
		var observed_pads: Dictionary = {}
		var observed_landing := false
		var launched := false
		if track in ["holo_city", "crystal_canyon"]:
			for ramp in game.world.action.kickers:
				if ramp.get("highlight", "") == ("neon_sprung" if track == "holo_city" else "kristall_sprung"):
					refresh_jump = ramp
			for i in range(game.world.action.pads.size()):
				if game.world.action.pads[i].get("highlight", "") == ("lichtgeschwindigkeit" if track == "holo_city" else "kristall_turbo"):
					refresh_pads.append(i)
			assert(not refresh_jump.is_empty() and refresh_pads.size() == 3, "Refresh must be installed")
		var frames: int = 0
		while not game.finished and frames < maximum_frames:
			if is_reference:
				input_driver.drive()
			else:
				var target: Vector3 = game.world.position_at(game.previous_road_distance + 9.0, 0)
				var direction: Vector3 = target - game.player.position
				var heading: float = atan2(-direction.x, -direction.z)
				game.steering = clampf(-angle_difference(game.player_heading, heading) * 2.3, -1, 1)
			var was_airborne: bool = game.airborne
			var prior_pads: int = game.action_pads_triggered
			game._physics_process(1.0 / 60)
			if not refresh_jump.is_empty():
				var at: float = game.previous_road_distance
				if not was_airborne and game.airborne:
					launched = absf(at - float(refresh_jump.take_off)) < 3.0
				if launched and was_airborne and not game.airborne:
					var road: Dictionary = game.world.sample_road(game.player.position, at)
					observed_landing = observed_landing or (
						at > float(refresh_jump.take_off) and at <= float(refresh_jump.landing_road_end)
						and absf(float(road.lateral)) < game.world.road_width_at(at) * 0.5
						and absf(game.player.position.y - float(road.height)) < 0.5)
					if observed_landing:
						print("[RefreshDrive] ", refresh_jump.highlight, " lip=", refresh_jump.take_off, " landing=", at)
					launched = false
				if game.action_pads_triggered > prior_pads and game.boost_time > 0.0:
					for i in refresh_pads:
						var pad: Dictionary = game.world.action.pads[i]
						if at >= float(pad.start) and at <= float(pad.end):
							observed_pads[i] = true

			frames += 1
			if frames % 60 == 0:
				await process_frame
		if not refresh_jump.is_empty():
			print("[RefreshDrive] ", track, " landed=", observed_landing, " triggered pads=", observed_pads.keys())
			assert(observed_landing and observed_pads.size() == 3, "Real landing and all three turbo activations required")
		assert(game.finished, "Every selected track must be finishable with physical input")
		assert(game.checkpoint_index == 8 * laps, "Every lap crosses all eight ordered gates")
		assert(game.reset_count == 0, "A complete physical drive must not need a rescue")
		if track == "tiefenrausch":
			assert(game.loop_count >= 2, "The mandatory loop must complete on both laps")
			assert(game.reference_runtime.measured_normal_mps > 1.0, "The mine needs an actual ordinary-speed baseline")
			var measured_ratio: float = float(game.reference_runtime.measured_peak_ratio)
			assert(measured_ratio >= 4.97 and measured_ratio <= 5.03, "The mine must reach the measured x5 speed")
		if is_reference:
			print("[KartCourseDriving] REFERENCE " + JSON.stringify({"track": track,
				"checkpoints": game.checkpoint_index, "resets": game.reset_count,
				"wall_contacts": game.wall_contacts, "loops": game.loop_count,
				"reference_mps": game.reference_runtime.measured_normal_mps,
				"peak_mps": game.reference_runtime.measured_peak_mps,
				"peak_ratio": game.reference_runtime.measured_peak_ratio,
				"pilot_decisions": input_driver.decisions}))
		print("[KartCourseDriving] %s: %d laps, %.2fs, no resets, place%d, seed %d" % [track, laps, game.elapsed, int(game.result_payload.place), race_seed])
	await process_frame
	game.abandoned = true
	game.queue_free()
	await process_frame
	print("[KartCourseDriving] PASS: %d selected courses completed through physical steering" % selected.size())
	# AudioServer releases stopped stream playbacks on its asynchronous mix thread.
	await create_timer(0.12).timeout
	quit(0)
