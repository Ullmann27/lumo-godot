
extends SceneTree
## Drive the normal catalog selection with the production chase camera.
## Set LUMO_PORTAL_EVIDENCE to an isolated output directory. Headless checks
## the actual environment state and physics, not rendered pixels.
## No teleports, replacement viewer, environment mutation or position writes.
const TRACK := "portal_expedition_qa"
const SAMPLES := [70, 300, 590, 900, 1190, 1500, 1790, 2110, 2390, 2700, 2990, 3300, 3590, 3860, 3980]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_environment("LUMO_PORTAL_EVIDENCE")
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		printerr("Portal probe needs an output directory")
		quit(1)
		return
	var rendered := DisplayServer.get_name() != "headless"
	if rendered:
		root.size = Vector2i(1280, 576)
	var scene := load("res://scenes/games/kart_island.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game._start_selected_race({"track": TRACK, "mode": "time_trial", "driver": "fox",
		"kart": "comet", "difficulty": "gemuetlich"})
	game.set_physics_process(false)
	game.auto_gas = true
	await process_frame
	if not is_instance_valid(game.world) or game.world.track_id != TRACK:
		printerr("Normal selection did not start the Portal course")
		quit(1)
		return
	var worlds = game.world.get_node_or_null("LumoCity/PortalWelten")
	if worlds == null:
		printerr("Portal environment not attached to the race")
		quit(1)
		return
	var next := 0
	var prior_lane: float = game.lane
	var integral := 0.0
	var rows: Array[Dictionary] = []
	var failures: PackedStringArray = []
	for step in 24000:
		var lane_speed: float = (game.lane - prior_lane) * 60.0
		prior_lane = game.lane
		integral = clampf(integral - game.lane / 60.0, -5.0, 5.0)
		game.steering = clampf(-0.6 * game.lane - 0.7 * lane_speed + 0.12 * integral, -1.0, 1.0)
		game._physics_process(1.0 / 60.0)
		if game.distance < SAMPLES[next]:
			continue
		if root.get_camera_3d() != game.camera or worlds._env == null:
			printerr("Not the driving camera or no active Portal environment: ", game.distance)
			quit(1)
			return
		var env: Environment = worlds._env
		var p: Vector3 = game.world.position_at(game.distance + 32.0)
		var screen: Vector2 = game.camera.unproject_position(p)
		var row := {
			"target_m": SAMPLES[next], "distance_m": game.distance, "world": worlds.last_world,
			"step": step, "lane_m": game.lane, "speed_m_s": game.speed,
			"fog_density": env.fog_density, "fog_sky_affect": env.fog_sky_affect,
			"fog_light": env.fog_light_color.to_html(false), "ambient_energy": env.ambient_light_energy,
			"sun_energy": worlds._sun.light_energy, "tonemap_exposure": env.tonemap_exposure,
			"road_target_px": [screen.x, screen.y], "camera": str(game.camera.get_path()),
			"wall_contacts": game.wall_contacts, "resets": game.reset_count,
		}
		if rendered:
			await process_frame
			await RenderingServer.frame_post_draw
			var filename := "%04d-%s.png" % [SAMPLES[next], worlds.last_world]
			if root.get_texture().get_image().save_png(out.path_join(filename)) != OK:
				printerr("Cannot save ", filename)
				quit(1)
				return
			row["image"] = filename
		if env.fog_density > 0.00681 or env.fog_sky_affect > 0.481:
			failures.append("Visibility cap exceeded at %d m (%s)" % [SAMPLES[next], worlds.last_world])
		if game.wall_contacts > 0 or game.reset_count > 0:
			failures.append("Center road drive touched a wall or reset at %d m" % SAMPLES[next])
		rows.append(row)
		print("[PortalChase] ", JSON.stringify(row))
		next += 1
		if next == SAMPLES.size():
			break
	var result := FileAccess.open(out.path_join("portal-chase.json"), FileAccess.WRITE)
	result.store_string(JSON.stringify({"renderer": RenderingServer.get_current_rendering_method(),
		"display": DisplayServer.get_name(), "seed": game.race_seed, "samples": rows}, "  "))
	result.close()
	game.abandoned = true
	game.queue_free()
	await process_frame
	for failure in failures:
		printerr("[PortalChase] ", failure)
	print("[PortalChase] %d/%d checkpoints, %d visibility or driving failures" %
		[next, SAMPLES.size(), failures.size()])
	quit(0 if next == SAMPLES.size() and failures.is_empty() else 1)
