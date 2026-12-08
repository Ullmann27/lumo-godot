extends SceneTree
## Bot 3: echtes Kart-Rennen headless (echter Controller, echte Fahr- und
## KI-Physik, kein Bild-/Gerätebeleg) mit grand_prix-Regeln.
## Argumente: --track=<id> --profile=low|medium|high --seed=<n>
##   --cheat=none|teleport|offroad  --max-seconds=<s>
const STEP := 1.0 / 60.0
const FLIGHT = preload("res://scripts/games/kart_rival_flight.gd")
const AI_ROUTE = preload("res://scripts/games/kart_rules/ai_route.gd")
var issues: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _req(ok: bool, label: String) -> void:
	if not ok:
		issues.append(label)


## Looping/Flug: dort ist die Fahrbahn-Projektion (lane) bedeutungslos, nicht messen.
func _off_surface(game, i: int) -> bool:
	var kart = game.opponents[i]
	if kart.has_meta(&"lumo_physical_loop"):
		return true
	return kart.has_meta(FLIGHT.STATE_KEY) and bool(kart.get_meta(FLIGHT.STATE_KEY).active)


func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.trim_prefix("--%s=" % name)
	return fallback


func _run() -> void:
	var track := _arg("track", "sonnenhafen")
	var profile := _arg("profile", "high")
	var seed_value := int(_arg("seed", "20261208"))
	var cheat := _arg("cheat", "none")
	var max_seconds := float(_arg("max-seconds", "900"))
	var scene := load("res://scenes/games/kart_island.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	_req(game.has_method("start_rules_qa_race"), "QA entry exists")
	_req(game._is_catalog_track("portal_expedition_qa"), "portal is a regular menu track (since 2026-12-08)")
	var rules := _arg("rules", "grand_prix")
	var race_mode := _arg("mode", "race")
	var started: bool = game.start_rules_qa_race(track, profile, seed_value, race_mode, rules)
	_req(started, "rules QA race started on %s" % track)
	if not started:
		_end(game, {})
		return
	var reg = game.rules_regulator
	if rules == "classic":
		_classic_baseline(game)
		return
	var expected_drivers: int = 1 if race_mode == "time_trial" else {"low": 6, "medium": 8, "high": 12}.get(profile, 6)
	_req(game.opponents.size() + 1 == expected_drivers, "field %d == %d" % [game.opponents.size() + 1, expected_drivers])
	_req(game.race_laps() == 3 and reg.laps == 3, "three laps")
	game.auto_gas = true
	var ticks := 0
	var cheated := false
	var cheat_distance := 0.0
	var max_rival_lateral := 0.0
	var worst_offroad := {}
	var offroad_ticks := 0
	var offroad_hold := 0
	var hazard_seen := {}
	var idea_zone := {}
	var prev_lanes: Array = []
	var prev_off: Array = []
	var max_lateral_rate := 0.0
	var idea_hits := {}
	var gates_before_cheat := 0
	var gate_while_offroad := false
	var forced := {}
	var resets_before := 0
	var max_ticks := int(max_seconds / STEP)
	var t0 := Time.get_ticks_msec()
	while ticks < max_ticks and not game.finished:
		game._physics_process(STEP)
		ticks += 1
		if game.countdown > 0.0:
			continue
		game.steering = clampf(-game.lane * 0.45, -0.6, 0.6)
		if not game.rules_portal_plans.is_empty():
			for i in game.opponents.size():
				var d: float = game.opponent_distances[i]
				var lap_i: int = clampi(int(floor(d / game.track_length)) + 1, 1, 3)
				for e in game.rules_portal_plans[lap_i - 1]:
					if int(e.blocked_lanes) != 0 and absf(fposmod(d, game.track_length) - float(e.at_m)) < 1.5:
						var key := "%d|%d|%s" % [i, lap_i, e.id]
						if not hazard_seen.has(key):
							hazard_seen[key] = AI_ROUTE.lane_blocked(game.opponent_lanes[i], int(e.blocked_lanes))
		var ideas = game.world.get_node_or_null("TrackIdeas")
		if ideas != null and ideas.has_method("hazard_at"):
			for i in game.opponents.size():
				var d2: float = game.opponent_distances[i]
				var lap2: int = clampi(int(floor(d2 / game.track_length)) + 1, 1, 3)
				var h: Dictionary = ideas.hazard_at(fposmod(d2, game.track_length), game.elapsed, lap2)
				if h.is_empty() or not bool(h.get("active", true)):
					continue
				var key2 := "%d|%d" % [i, lap2]
				idea_zone[key2] = true
				if h.has("hazard_lateral") and absf(game.opponent_lanes[i] - float(h.hazard_lateral)) < float(h.get("half_width", 1.5)):
					idea_hits[key2] = true
		if prev_lanes.size() == game.opponents.size():
			for i in game.opponents.size():
				var jump_l: float = absf(game.opponent_lanes[i] - prev_lanes[i])
				if jump_l < 5.0 and not _off_surface(game, i) and not prev_off[i]:
					max_lateral_rate = maxf(max_lateral_rate, jump_l / STEP)
		prev_lanes = game.opponent_lanes.duplicate()
		prev_off.clear()
		for i in game.opponents.size():
			prev_off.append(_off_surface(game, i))
		for i in game.opponents.size():
			var over: float = absf(game.opponent_lanes[i]) - game._road_width_at(fposmod(game.opponent_distances[i], game.track_length)) * 0.5
			if _off_surface(game, i):
				continue
			if over > 2.0:
				offroad_ticks += 1
			if over > max_rival_lateral:
				max_rival_lateral = over
				worst_offroad = {"rival": i, "over_m": snappedf(over, 0.01), "road_m": snappedf(fposmod(game.opponent_distances[i], game.track_length), 0.1), "lane": snappedf(game.opponent_lanes[i], 0.01), "t": snappedf(game.elapsed, 0.01)}
		if not cheated and cheat == "teleport" and game.distance > game.track_length * 1.3:
			cheated = true
			resets_before = int(reg.racers[0].respawns)
			cheat_distance = game.distance
			# Direkter Fortschrittssprung (wie ein Abkürzungs-Exploit): 150 m vor.
			game.distance += 150.0
			game.player.transform = game.world.reset_transform(game.distance, game.lane)
		elif not cheated and cheat == "respawn" and game.distance > game.track_length * 1.5:
			cheated = true
			resets_before = int(reg.racers[0].respawns)
			forced = game.qa_force_respawn()
		elif not cheated and cheat == "offroad" and game.distance > game.track_length * 1.3:
			var ahead: float = reg.gate_distance(int(reg.racers[0].next)) - game.distance
			if ahead > 0.5 and ahead < 9.0:
				# Abkürzungsversuch neben der Fahrbahn: seitlich über den Rand hinaus,
				# kein Vorwärtssprung. Ab hier lenkt der Test nicht zurück.
				cheated = true
				resets_before = int(reg.racers[0].respawns)
				gates_before_cheat = int(reg.racers[0].gates_passed)
				cheat_distance = game.distance
				var edge: float = game._road_width_at(fposmod(game.distance, game.track_length)) * 0.5 + 3.5
				game.player.transform = game.world.reset_transform(game.distance, edge)
				game.lane = edge
				offroad_hold = 90
		if offroad_hold > 0:
			offroad_hold -= 1
			game.steering = 0.0
			if absf(game.lane) > game._road_width_at(fposmod(game.distance, game.track_length)) * 0.5 + 2.0 and int(reg.racers[0].gates_passed) > gates_before_cheat:
				gate_while_offroad = true
	var wall := (Time.get_ticks_msec() - t0) / 1000.0
	var snap: Dictionary = reg.snapshot()
	var p: Dictionary = snap.racers[0]
	_req(game.finished, "player finished within %.0f s game time" % max_seconds)
	_req(int(p.gates_passed) == reg.total_gates() and p.lap_times.size() == 3, "player passed all %d gates over 3 laps (got %d, laps %d)" % [reg.total_gates(), p.gates_passed, p.lap_times.size()])
	var order_ok := true
	var last := {}
	for e in reg.events_log:
		if e.type == "gate":
			if int(e.index) != int(last.get(e.racer, -1)) + 1:
				order_ok = false
			last[e.racer] = int(e.index)
	_req(order_ok, "gates strictly in order for all drivers")
	var rival_max_step: float = 0.0
	var rivals_progress := 0
	for id in snap.racers:
		if int(id) > 0:
			rival_max_step = maxf(rival_max_step, float(snap.racers[id].max_step_m))
			rivals_progress += int(snap.racers[id].gates_passed)
	_req(rival_max_step < 12.0, "no unfair rival teleport (max step %.2f m)" % rival_max_step)
	_req(rivals_progress > 0 or race_mode == "time_trial", "rivals pass gates")
	_req(hazard_seen.values().count(true) == 0, "no rival in a warned blocked portal lane (%d of %d)" % [hazard_seen.values().count(true), hazard_seen.size()])
	_req(game._place() >= 1 and game._place() <= game.opponents.size() + 1, "place in field")
	if cheat == "teleport":
		_req(int(p.rejected_jumps) >= 1 and int(p.respawns) > resets_before, "teleport rejected and set back")
	if cheat == "respawn":
		_req(not forced.is_empty(), "qa_force_respawn returned data")
		_req(not forced.is_empty() and float(forced.to_m) <= float(forced.from_m) and float(forced.to_m) > reg.gate_distance(int(forced.gate) - 1), "forced respawn goes back, but not behind the last passed gate")
		_req(int(p.respawns) == resets_before + 1, "forced respawn counted once")
	if cheat == "offroad":
		_req(cheated, "offroad attempt happened")
		_req(not gate_while_offroad, "no gate counted while beside the road")
	var summary := {
		"track": track, "profile": profile, "seed": seed_value, "cheat": cheat,
		"drivers": game.opponents.size() + 1, "finished": game.finished, "place": game._place(),
		"game_seconds": snappedf(game.elapsed, 0.01), "ticks": ticks, "wall_seconds": wall,
		"track_length": snappedf(game.track_length, 0.1), "gates_per_lap": reg.gates.size(),
		"player": p, "finish_order": snap.finish_order, "rival_max_step_m": rival_max_step,
		"rival_max_offroad_m": snappedf(max_rival_lateral, 0.01), "worst_offroad": worst_offroad, "rival_offroad_ticks_over_2m": offroad_ticks, "portal_hazard_passes": hazard_seen.size(), "rival_max_lateral_mps": snappedf(max_lateral_rate, 0.01), "idea_rival_passes": idea_zone.size(), "idea_rival_lane_overlap": idea_hits.size(),
		"idea_stats": game.world.get_node("TrackIdeas").stats if game.world.get_node_or_null("TrackIdeas") != null else {}, "portal_hazard_in_blocked_lane": hazard_seen.values().count(true), "standings": reg.standings(),
		"log_hash": JSON.stringify(reg.events_log).sha256_text().substr(0, 16), "mode": race_mode, "forced_respawn": forced,
		"plan_hash": JSON.stringify(game.rules_portal_plans).sha256_text().substr(0, 16), "race_seed_descriptor": game.RULES_SEED.descriptor(game.rules_race_seed, race_mode),
	}
	_end(game, summary)


## Vergleich: bisheriges Regelwerk (6 Fahrer, 2 Runden), gleiche Fahrhilfe.
func _classic_baseline(game) -> void:
	game.auto_gas = true
	var worst := {}
	var max_over := 0.0
	var ticks := 0
	while ticks < int(600.0 / STEP) and not game.finished:
		game._physics_process(STEP)
		ticks += 1
		if game.countdown > 0.0:
			continue
		game.steering = clampf(-game.lane * 0.45, -0.6, 0.6)
		for i in game.opponents.size():
			var over: float = absf(game.opponent_lanes[i]) - game._road_width_at(fposmod(game.opponent_distances[i], game.track_length)) * 0.5
			if _off_surface(game, i):
				continue
			if over > 2.0:
				worst["ticks_over_2m"] = int(worst.get("ticks_over_2m", 0)) + 1
			if over > max_over:
				max_over = over
				worst = {"ticks_over_2m": int(worst.get("ticks_over_2m", 0)), "rival": i, "over_m": snappedf(over, 0.01), "road_m": snappedf(fposmod(game.opponent_distances[i], game.track_length), 0.1), "lane": snappedf(game.opponent_lanes[i], 0.01)}
	_req(game.finished, "classic finished")
	_end(game, {"rules": "classic", "drivers": game.opponents.size() + 1, "laps": game.race_laps(), "finished": game.finished, "game_seconds": snappedf(game.elapsed, 0.01), "place": game._place(), "worst_offroad": worst})


func _end(game, summary: Dictionary) -> void:
	print("[KartRulesRace] " + JSON.stringify(summary))
	print("[KartRulesRace] failures %d" % issues.size())
	for issue in issues:
		printerr("[KartRulesRace] FAIL " + issue)
	game.abandoned = true
	game.queue_free()
	await process_frame
	await create_timer(0.12).timeout
	quit(1 if not issues.is_empty() else 0)
