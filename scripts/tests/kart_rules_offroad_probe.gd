extends SceneTree
## Bot 3 Diagnose: wann und warum steht ein Rivale neben der Fahrbahn?
## Protokolliert je Rivale den Beginn jeder Neben-der-Fahrbahn-Phase mit Zustand.
const STEP := 1.0 / 60.0
const FLIGHT = preload("res://scripts/games/kart_rival_flight.gd")
var out: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var track := "sonnenhafen"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--track="):
			track = a.trim_prefix("--track=")
	var game = (load("res://scenes/games/kart_island.tscn") as PackedScene).instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.start_rules_qa_race(track, "high", 20261208, "race", "classic")
	game.auto_gas = true
	var inside: Array[bool] = []
	var last_d: Array[float] = []
	var last_lane: Array[float] = []
	for i in game.opponents.size():
		inside.append(false)
		last_d.append(game.opponent_distances[i])
		last_lane.append(game.opponent_lanes[i])
	var ticks := 0
	while ticks < 12000 and not game.finished:
		game._physics_process(STEP)
		ticks += 1
		if game.countdown > 0.0:
			continue
		game.steering = clampf(-game.lane * 0.45, -0.6, 0.6)
		for i in game.opponents.size():
			var d: float = fposmod(game.opponent_distances[i], game.track_length)
			var over: float = absf(game.opponent_lanes[i]) - game._road_width_at(d) * 0.5
			var flight: Variant = game.opponents[i].get_meta(FLIGHT.STATE_KEY) if game.opponents[i].has_meta(FLIGHT.STATE_KEY) else null
			if over > 2.0 and not inside[i]:
				inside[i] = true
				out.append({"t": snappedf(game.elapsed, 0.01), "rival": i, "road_m": snappedf(d, 0.1), "lane": snappedf(game.opponent_lanes[i], 0.01), "prev_lane": snappedf(last_lane[i], 0.01), "prev_road_m": snappedf(fposmod(last_d[i], game.track_length), 0.1), "over": snappedf(over, 0.01), "road_w": snappedf(game._road_width_at(d), 0.1), "flight": flight != null and bool(flight.active), "in_loop": game.opponents[i].has_meta(&"lumo_physical_loop"), "stun": game.opponent_stuns[i], "spin": game.opponent_spin_times[i], "speed": snappedf(absf(game.opponents[i].motion_speed), 0.1), "y": snappedf(game.opponents[i].position.y, 0.1), "in_gap": game.world.in_gap(d), "lap": int(game.opponent_distances[i] / game.track_length)})
			elif over <= 0.5 and inside[i]:
				inside[i] = false
				out.append({"t": snappedf(game.elapsed, 0.01), "rival": i, "back_road_m": snappedf(d, 0.1)})
			last_d[i] = game.opponent_distances[i]
			last_lane[i] = game.opponent_lanes[i]
	for e in out.slice(0, 40):
		print("[Probe] " + JSON.stringify(e))
	print("[Probe] events %d ticks %d" % [out.size(), ticks])
	game.abandoned = true
	game.queue_free()
	await process_frame
	quit(0)
