extends "res://scripts/tests/kart_reference_runtime_capture.gd"
## Deterministic production-scene input. Recordings marked as approach fixtures
## start near the ramp, complete laps always start from the real grid.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var azur := "--apex" not in args
	var whole := "--whole" in args
	var display := DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,720)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	if not is_instance_valid(game.reference_landing):
		game._show_reference_landing(true)
	game.race_seed = test_seed
	game.graphics_profile = "high"
	game.lightweight = false
	game.garage.setup.difficulty = "flott"
	if "--custom" in args:
		game.garage.setup.track = "port_azur_gp" if azur else "apex_lagune"
		game.garage.setup.kart = test_kart
		game.reference_landing._start("custom_gp")
	else:
		game.reference_landing._start("azur_gp" if azur else "apex_gp")
	await process_frame
	_require(game.track_id==("port_azur_gp" if azur else "apex_lagune"),"course selection")
	_require(game.opponents.size()==10 and game.race_laps()==3,"race format")
	_require(is_instance_valid(game.player.lumo_animation),"original Lumo")
	_require(game.rules_regulator.racers.size()==11,"gate count")
	var field := []
	var ids := {}
	var karts := {}
	for rival in game.opponents:
		rival.set_process(false)
		ids[game._rival_display_name(field.size())] = true
		karts[rival.kart_style] = true
		field.append([rival.animal,rival.kart_style,is_instance_valid(rival.production_driver),is_instance_valid(rival.rival_visual)])
		_require(is_instance_valid(rival.production_driver) or is_instance_valid(rival.rival_visual) or is_instance_valid(rival.lumo_animation),"rig "+str(rival.animal))
	_require(ids.size()==10,"distinct rival names")
	_require(karts.size()==10,"distinct rival karts")
	print("GP GRID ",game.track_id," ",game.track_length," ",field)
	game.player.set_process(false)
	game._end_preview()
	game.countdown = 0.0
	game.message.text = ""
	game.preview_left = 0.0
	game.racing = true
	game.auto_gas = true
	game.gas_held = true
	game.save_timer = 0.0
	input_driver = INPUT_DRIVER.new(game)
	if not azur and not whole:
		var kicker: Dictionary = game.world.action.kickers[0]
		var phase: float = _find_shark_phase(kicker,42.0,false)
		_pose(float(kicker.take_off)-.35,0,42,maxf(0,phase-.35/42))
		fixture_ignore_shark = true
		fixture_speed = 42.0
		fixture_lane = 0.0
	game.sport.sync(game,0.0)
	game._update_camera(STEP,true)
	game._update_hud()
	if display:
		await _capture("start")
	var inputs := []
	var peak := 0.0
	var max_progress := 0.0
	var began := Time.get_ticks_msec()
	for i in range(43000 if whole else (600 if azur else 480)):
		_tick()
		if i%4==0:
			inputs.append([i,game.steering,game.brake,game.speed,game.distance,game.sport.deployment,game._place(),game._rules_hud_lap()])
			if not video.is_empty() and display:
				await _video_frame()
		peak = maxf(peak,game.sport.deployment)
		max_progress = maxf(max_progress,game.distance)
		if display and i in [24,48,90,160,262,440]:
			await _capture("view_%04d" % i)
		if i%300==0:
			print("GP STEP ",i," ",game.distance," ",game._rules_hud_lap()," ",game.reset_count," m/s ",game.speed," lane ",game.lane," heading ",game.player_heading," stun ",game.hit_timer)
		if game.finished:
			break
	if whole:
		_require(game.finished and game.rules_regulator.is_finished(0),"gate-checked finish")
	elif not azur:
		_require(peak>.98 and game.sport.deployment==0.0,"open and stow")
		_require(game.last_precision_landing==PRECISION.LANDING_ZONE,"landing on target")
		_require(_has_event("ring_pass"),"fire ring")
	else:
		_require(max_progress>100.0,"accelerate from grid")
	var report := {"track":game.track_id,"length_m":game.track_length,"seed":test_seed,"field":field,"rival_names":ids.keys(),
		"whole":whole,"approach_fixture":not azur and not whole,"finished":game.finished,
		"distance":game.distance,"resets":game.reset_count,"seconds":game.elapsed,
		"wall_ms":Time.get_ticks_msec()-began,"failures":failures,"peak":peak,
		"inputs_15hz":"tick,steer,brake,m/s,m,foil,place,lap","samples":inputs,
		"timing":_timing_summary(),"rival_distances":game.opponent_distances}
	_write(output.path_join("run.json"),report)
	print("GP END ",failures," ",game.distance," ",game.sport.deployment)
	game.abandoned = true
	game.queue_free()
	for i in 4:
		await process_frame
	quit(0 if failures.is_empty() else 1)
