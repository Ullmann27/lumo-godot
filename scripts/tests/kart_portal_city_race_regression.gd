extends SceneTree

var issues: PackedStringArray = []
func _initialize() -> void:
	call_deferred("_run")

func _require(test: bool, label: String) -> void:
	if not test:
		issues.append(label)

func _run() -> void:
	var scene := load("res://scenes/games/kart_island.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	if not game.has_method("start_portal_city_qa"):
		printerr("[PortalCityRace] private entry missing")
		quit(1)
		return
	_require(game._is_catalog_track("portal_expedition_qa"), "portal is a regular menu track (since 2026-12-08)")
	_require(game.start_portal_city_qa(), "private city race entry starts")
	_require(game.track_id == "portal_expedition_qa" and not game.menu_active, "real controller constructed requested track")
	_require(game.world.has_node("LumoCity/Dschungelportal"), "city attached to the live KartWorld")
	_require(game.world.has_node("LumoCity/Dschungelwelt/LavaBasalt/Originalmodell"), "real jungle stage in KartWorld")
	_require(game.world.has_node("LumoCity/Ozeanwelt/Wrack/Originalmodell"), "real ocean stage in KartWorld")
	var ocean = game.world.get_node("LumoCity/Ozeanwelt")
	var before: Transform3D = ocean.fish_pose(0)
	_require(game.countdown > 0.0 and not game.racing, "actual start countdown active")
	game.auto_gas = true
	var top_speed := 0.0
	var reached_boost := false
	for i in 3000:
		game._physics_process(1.0 / 60.0)
		top_speed = maxf(top_speed, game.speed)
		reached_boost = reached_boost or (game.action_pads_triggered > 0 and game.boost_time > 0.0)
		if game.distance >= 1660.0:
			break
		# Steer towards the middle from the actual local lane; no reposition or
		# direct progress writes. The normal controls drive through the portal.
		game.steering = clampf(-game.lane * 0.5, -0.5, 0.5)
	_require(game.distance >= 1660.0, "physics drive crossed jungle and reached the submerged shipwreck")
	_require(not ocean.fish_pose(0).is_equal_approx(before), "driving advances fish animation")
	var stopped: Transform3D = ocean.fish_pose(0)
	game._pause()
	game._physics_process(1.0 / 60.0)
	_require(ocean.fish_pose(0).is_equal_approx(stopped), "actual pause freezes fish")
	_require(game.action_pads_triggered == 3 and reached_boost, "actual powertrain received all three boosts")
	_require(not game.finished and top_speed > 20.0, "normal acceleration, training doesn't create result")
	_require(not FileAccess.file_exists(game.SESSION), "private training did not persist a real save")
	print("[PortalCityRace] distance %.2f m; pads %d; top %.2f m/s; %d failures" %
		[game.distance, game.action_pads_triggered, top_speed, issues.size()])
	for issue in issues:
		printerr(issue)
	game.abandoned = true
	game.queue_free()
	await process_frame
	await create_timer(0.12).timeout
	quit(1 if not issues.is_empty() else 0)
