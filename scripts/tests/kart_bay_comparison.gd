extends "res://scripts/tests/kart_reference_runtime_capture.gd"
## Isolated section fixture only. Start each run at the same station and speed.
var alternate := false
func _pilot() -> void:
	input_driver.drive({"alternate":alternate})

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var results := []
	var best_gain := -INF
	for phase in [24.0,26.0,28.0,30.0]:
		for pier in [false,true]:
			alternate = pier
			await _start("apex_lagune")
			var edge: Dictionary = game.world.get_meta("kart_route")
			_pose(edge.start-80.0,0.0,40.0,phase)
			var sample := {}
			for frame in 1300:
				_tick()
				if game.distance >= edge.end+2.0:
					break
			for e in game.reference_runtime.evidence:
				if e.event == "bay_split":
					sample = e.duplicate()
			_require(not sample.is_empty() and sample.pier == alternate,"Recorded requested branch")
			results.append({"phase":phase,"pier":pier,"profile":test_difficulty,
				"max_tuning":"--max-tuning" in OS.get_cmdline_user_args(),"split":sample,
				"decisions":input_driver.decisions.duplicate(true),"resets":game.reset_count})
			if not sample.is_empty():
				_require(sample.clean and game.reset_count == 0,"No rescue during section")
				_require(pier or sample.ring_landing,"Successful ring landing")
				if pier and not results[-2].split.is_empty():
					best_gain = maxf(best_gain,sample.seconds-results[-2].split.seconds)
			print("BAY ",phase," ",sample)
			_write(output.path_join("splits.json"),{"results":results,"failures":failures})
	_require(best_gain >= 0.4 and best_gain <= 0.8,"Fastest paired jump should save 0.4 to 0.8 seconds")
	print("BEST_GAIN ",best_gain," failures=",failures.size())
	_write(output.path_join("splits.json"),{"results":results,"failures":failures,"best_gain":best_gain})
	game.abandoned = true
	quit(0 if failures.is_empty() else 1)
