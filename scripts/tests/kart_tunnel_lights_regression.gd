extends SceneTree

const LIGHTS = preload("res://scripts/games/kart_track_highlights.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures.append(detail)
		push_error(detail)

func _run() -> void:
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	for track in ["zauberwald", "bergwelt"]:
		game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet",
			"track": track, "difficulty": "flott"})
		await process_frame
		var trails: Array = LIGHTS.of(game.world).filter(func(row): return row.kind == "lichtspur")
		_check(trails.size() == 1, track + " needs one playable tunnel trail")
		if trails.size() != 1:
			continue
		var trail: Dictionary = trails[0]
		var before := int(game.gameplay_stats.get("boost_sources", {}).get("boost_ring", 0))
		for i in range(3):
			game.distance = float(trail.start) + i * 26.0
			game.lane = float(trail.lanes[i]) + 2.0
			game._collect_tunnel_lights(0)
			_check(not game.trigger_cooldowns.has("light_0_%d" % i), "outside hoop")
			game.lane = float(trail.lanes[i])
			game._collect_tunnel_lights(0)
			game._collect_tunnel_lights(0)
		_check(game.message.text.contains("Super-Turbo"), track + " finish feedback")
		_check(int(game.gameplay_stats.boost_sources.get("boost_ring", 0)) == before + 3, "one boost per hoop")
		game.distance += game.track_length
		game._collect_tunnel_lights(1)
		_check(int(game.gameplay_stats.boost_sources.get("boost_ring", 0)) == before + 4, "new lap")
	game.queue_free()
	await process_frame
	print("[TunnelLights] ", "PASS" if failures.is_empty() else failures)
	quit(0 if failures.is_empty() else 1)
