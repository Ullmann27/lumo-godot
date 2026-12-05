extends SceneTree
const STEP: float = 1.0 / 60.0
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var RES = load("res://scripts/games/kart_resonance_system.gd")
	var RC = load("res://scripts/games/kart_rival_racecraft.gd")
	var CAT = load("res://scripts/games/kart_catalog.gd")
	var tracks: Array = ["sonnenhafen", "bergwelt", "apex_lagune"]
	var levels: Array = ["flott", "pro"]
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--tracks="): tracks = Array(str(a).trim_prefix("--tracks=").split(","))
	for track in tracks:
		for level in levels:
			var game = load("res://scenes/games/kart_island.tscn").instantiate()
			root.add_child(game)
			game.set_physics_process(false)
			game.lightweight = true
			await process_frame
			game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": track, "difficulty": level})
			game._end_preview()
			game.countdown = 0.0
			game.racing = true
			await process_frame
			var rules = CAT.entry(CAT.DIFFICULTIES, level)
			var earned := {"boost": 0, "shield": 0, "pulse": 0}
			var prev: Array = []
			for i in range(game.opponents.size()): prev.append(str(game.opponent_items[i]))
			var best_potential := 0.0
			var charged_frames := 0
			var gold_possible_frames := 0
			var pace_sum := 0.0
			for frame in range(60 * 120):
				game.elapsed += STEP
				game._drive_opponents(STEP)
				for i in range(game.opponents.size()):
					var now := str(game.opponent_items[i])
					if now != prev[i] and now != "":
						earned[now] = int(earned.get(now, 0)) + 1
					prev[i] = now
					var charge := float(game.opponents[i].get_meta("racecraft_drift_charge", 0.0))
					if charge >= 1.0:
						var cruise: float = RC.cruise_speed(game.opponents[i].kart_style, rules, i)
						var pot: Dictionary = RES.award(absf(game.opponents[i].motion_speed), cruise, 0.0, charge, false)
						charged_frames += 1
						pace_sum += absf(game.opponents[i].motion_speed) / cruise
						best_potential = maxf(best_potential, float(pot.score))
						if int(pot.tier) == 2: gold_possible_frames += 1
			print("[MEASURE] %s %s rivals=%d boxes=%d earned=%s charged_frames=%d gold_possible=%d mean_pace_when_charged=%.2f best_potential=%.3f" % [track, level, game.opponents.size(), game.item_box_distances.size(), str(earned), charged_frames, gold_possible_frames, pace_sum / maxf(1.0, charged_frames), best_potential])
			root.remove_child(game)
			game.queue_free()
			await process_frame
	quit(0)
