extends "res://scripts/tests/kart_reference_touch_route_regression.gd"
## Native Menüauswahl → zwei Rennen auf identischer Startaufstellung. Keine
## Positionsvorgabe: Gas per Touch, Lenken/Bremsen über den vorhandenen Testfahrer.
const DINO = preload("res://scripts/games/dino/kart_dino_course.gd")
const BENCH_FRACTIONS := [0.10, 0.22, 0.43]
const BENCH_FRAMES := 40
const VIEWPORT := Vector2i(1280, 720)
const SHOTS := {"herde": 25.0, "anfahrt": 84.0, "eingang": 128.0, "fossilien": 179.0, "bruecke": 371.0}
var bench := false
var film := false
var inner := false
var after_reset := false
var results: Array[Dictionary] = []


func _initialize() -> void:
	course = DINO.ID
	output = OS.get_environment("LUMO_CAPTURE_DIR")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bench="):
			bench = true
			course = arg.trim_prefix("--bench=")
		film = film or arg == "--film"
	call_deferred("_run")


func _advance() -> float:
	var began := Time.get_ticks_usec()
	if game.racing and not game.finished:
		if course == DINO.ID:
			var ahead: float = game.previous_road_distance + clampf(absf(game.speed) * 0.32, 8.0, 34.0)
			driver.drive({"lane": DINO.racing_lane(ahead, inner and not after_reset)})
		else:
			driver.drive()
	game._physics_process(STEP)
	game.player._process(STEP)
	for kart in game.opponents:
		kart._process(STEP)
	return float(Time.get_ticks_usec() - began) / 1000.0


func _grid() -> bool:
	if not is_instance_valid(game.world) or game.world.track_id != course or game.opponents.size() != 5:
		_require(false, "Gewählte Rennwelt und fünf Produktionsgegner fehlen: " + course)
		return false
	game.set_physics_process(false)
	game.player.set_process(false)
	for kart in game.opponents:
		kart.set_process(false)
	driver = INPUT_DRIVER.new(game)
	for i in range(1500):
		if game.racing:
			break
		_advance()
	_touch(game.gas_button, true, 1)
	_require(game.racing and game.gas_held, "Startampel und Touch-Gas")
	return game.racing and game.gas_held


func _result_action(id: String) -> bool:
	var button: Control = game.modal_column.find_child(id, true, false)
	if is_instance_valid(button):
		game.modal_scroll.ensure_control_visible(button)
		await _frames(3)
	return await _tap(button)


func _boundaries() -> void:
	var w = game.world
	var d := 201.0
	var left := DINO.RIDGE - DINO.ridge_half(d)
	var right := DINO.RIDGE + DINO.ridge_half(d)
	for pair: Vector2 in [Vector2(left - 2, right + 2), Vector2(right + 2, left - 2)]:
		var hit: Dictionary = w.resolve_tunnel_motion(w.position_at(d, pair.x), w.position_at(d, pair.y), d)
		var sample: Dictionary = w.sample_road(hit.position, d)
		var expected := left - 0.85 if pair.x < DINO.RIDGE else right + 0.85
		_require(hit.collided and absf(float(sample.lateral) - expected) < 0.05, "Beide Felsflanken halten das Kart an ihrer gezeichneten Kante")
	for open in [DINO.ENTRY - 2.0, DINO.JOIN + 2.0]:
		var hit: Dictionary = w.resolve_tunnel_motion(w.position_at(open, 3.0), w.position_at(open, 12.0), open)
		_require(not hit.collided, "Abzweig und Einmündung sind wirklich offen")
	var tip := DINO.ENTRY + 8.0
	var above := Vector3.UP * (DINO.SPLITTER_HEIGHT + 0.25)
	var air: Dictionary = w.resolve_tunnel_motion(w.position_at(tip, 2.0) + above, w.position_at(tip, 12.0) + above, tip)
	_require(not air.collided, "Keine unsichtbare Wand über der niedrigen Trennspitze")
	var centre: Vector3 = w.position_at(d, DINO.TUNNEL_LANE)
	var roof: Dictionary = w.resolve_tunnel_motion(centre, centre + Vector3.UP * DINO.ROOF, d)
	_require(roof.collided and absf(roof.position.y + 2.0 - centre.y - DINO.ROOF) < 0.02,
		"Die Kartkapsel berührt die sichtbare Tunneldecke")


func _bridge_clearance() -> void:
	# Der Dummy-Renderer behält die MultiMesh-Puffer nicht; hier werden die
	# tatsächlich hochgeladenen Pfeilerecken gegen das befahrbare Deck geprüft.
	var w = game.world
	var posts := 0
	for node in w.get_children():
		if not node is MultiMeshInstance3D or not node.name.begins_with("Decor_box_"):
			continue
		var mm: MultiMesh = node.multimesh
		var bounds := mm.mesh.get_aabb()
		for i in mm.instance_count:
			var xf: Transform3D = node.transform * mm.get_instance_transform(i)
			var size := xf.basis.get_scale().abs()
			if size.y < 10.0 or size.x > 2.0 or size.z > 2.0:
				continue
			var s: Dictionary = w.sample_road(xf.origin)
			if absf(absf(float(s.distance) - DINO.BRIDGE) - DINO.SPAN * 0.5) > 2.0:
				continue
			posts += 1
			for j in 8:
				var edge: Dictionary = w.sample_road(xf * bounds.get_endpoint(j), s.distance)
				_require(absf(edge.lateral) > w.road_width_at(edge.distance) * 0.5,
					"Brückenpfeiler ragt bei %.1f m in die Fahrbahn" % edge.distance)
	_require(posts == 4, "Vier gerenderte Brückenpfeiler erfasst")


func _benchmark() -> void:
	var cpu: Array[float] = []
	var wall: Array[float] = []
	var windows: Array[Dictionary] = []
	inner = course == DINO.ID
	for fraction: float in BENCH_FRACTIONS:
		var target: float = game.track_length * fraction
		var reached := false
		for i in range(MAX_STEPS):
			if float(game.distance) >= target:
				reached = true
				break
			_advance()
			if i % 60 == 0:
				await process_frame
		_require(reached, "Messfenster auf der gefahrenen Runde erreicht: %.0f %%" % (fraction * 100.0))
		if not reached:
			return
		var section: Array[float] = []
		for i in range(BENCH_FRAMES + 6):
			var before := Time.get_ticks_usec()
			var step := _advance()
			if rendered:
				await process_frame
				await RenderingServer.frame_post_draw
			if i >= 6:
				cpu.append(step)
				if rendered:
					section.append((Time.get_ticks_usec() - before) / 1000.0)
		wall.append_array(section)
		windows.append({"fraction": fraction, "from_m": target, "to_m": game.distance, "wall": _summary(section)})
	results.append({"course": course, "seed": SEED, "display": DisplayServer.get_name(),
		"adapter": RenderingServer.get_video_adapter_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"viewport": str(root.size), "scale_3d": root.scaling_3d_scale, "profile": game.graphics_profile,
		"world_low_detail": game.world.low_detail,
		"cpu_step": _summary(cpu), "render_frame_wall": _summary(wall), "windows": windows})


func _drive_race(tunnel: bool) -> void:
	inner = tunnel
	after_reset = false
	var last_gate := 0
	var split_t := -1.0
	var split_m := 0.0
	var sector_times: Array[float] = []
	var sector_paths: Array[float] = []
	var wrong_side := 0
	var interior_steps := 0
	var rivals_in: Dictionary = {}
	var rivals_out: Dictionary = {}
	var rivals_joined: Dictionary = {}
	var reset_checked := false
	var camera_misses := 0
	var screen := root.get_visible_rect()
	var captured: Dictionary = {}
	var shots := SHOTS.duplicate()
	var banks: Array = game.world.THRILLS.of(game.world).filter(func(entry): return entry.kind == "bank")
	_require(banks.size() == 1, "Eine ausgewiesene Schlucht-Steilkurve im Rennaufbau")
	if banks.size() == 1:
		var bank: Dictionary = banks[0]
		_require(float(bank.start) > maxf(DINO.BRIDGE + DINO.SPAN * 0.5, DINO.JOIN + 52.0),
			"Steilkurve beginnt erst hinter Brücke und Einmündung")
		shots["steilkurve"] = (float(bank.start) + float(bank.end)) * 0.5
	for step in range(18000):
		var p: Vector3 = game.player.position
		var prior: float = game.previous_road_distance
		_advance()
		var d: float = game.previous_road_distance
		if game.checkpoint_index != last_gate:
			_require(game.checkpoint_index == last_gate + 1, "Checkpoint-Reihenfolge")
			last_gate = game.checkpoint_index
		if prior < DINO.ENTRY and d >= DINO.ENTRY:
			split_t = game.elapsed
			split_m = 0.0
		if split_t >= 0.0:
			split_m += p.distance_to(game.player.position)
		if d >= DINO.JOIN and split_t >= 0.0:
			sector_times.append(game.elapsed - split_t)
			sector_paths.append(split_m)
			split_t = -1.0
		if d > DINO.PORTAL and d < DINO.EXIT:
			interior_steps += 1
			var side_ok: bool = game.lane > DINO.RIDGE + DINO.ridge_half(d) if inner and not after_reset \
				else game.lane < DINO.RIDGE - DINO.ridge_half(d)
			if not side_ok:
				wrong_side += 1
			if inner and not after_reset:
				var focus: Vector3 = game.player.position + game.player.basis.y
				if game.camera.is_position_behind(focus) or not screen.has_point(game.camera.unproject_position(focus)):
					camera_misses += 1
		for i in game.opponents.size():
			var rd := fposmod(float(game.opponent_distances[i]), game.track_length)
			var lap := floori(game.opponent_distances[i] / game.track_length)
			var key := Vector2i(i, lap)
			if rd >= DINO.PORTAL and rd <= DINO.PORTAL + 6.0:
				rivals_in[key] = game.opponent_lanes[i] > DINO.RIDGE
			if rd >= DINO.EXIT - 6.0 and rd <= DINO.EXIT and rivals_in.has(key):
				var inside: bool = game.opponent_lanes[i] > DINO.RIDGE
				_require(rivals_in[key] == inside, "KI kreuzt keine Tunnelwand")
				rivals_out[key] = inside
			if rd >= DINO.JOIN and rd <= DINO.JOIN + 6.0 and rivals_out.has(key):
				rivals_joined[key] = rivals_out[key]
		if tunnel and not reset_checked and game.checkpoint_index >= 10 and d >= 242.0 and d < DINO.EXIT:
			var gate: int = game.checkpoint_index
			var lap_count: int = game.lap_times.size()
			_touch(game.gas_button, false, 1)
			_touch(game.top_reset_button, true, 0)
			await process_frame
			_touch(game.top_reset_button, false, 0)
			await _frames(3)
			_require(game.reset_count == 1 and game.checkpoint_index == gate and game.lap_times.size() == lap_count
				and game.lane < DINO.RIDGE - DINO.ridge_half(d)
				and game.previous_road_distance <= d + 0.1, "Tunnel-Reset landet ohne Fortschrittsgewinn auf dem Hauptweg")
			_touch(game.gas_button, true, 1)
			after_reset = true
			reset_checked = true
		if rendered and inner and game.lap_times.is_empty():
			for shot in shots:
				var at: float = shots[shot]
				if d >= at and not captured.has(shot):
					captured[shot] = true
					await _capture(shot)
			if film and d <= DINO.BRIDGE + DINO.SPAN * 0.5 + 8.0 and step % 5 == 0:
				await _capture("fahrt_%05d" % step)
		if game.finished:
			break
		if step % 60 == 0:
			await process_frame
	_touch(game.gas_button, false, 1)
	_require(game.finished and last_gate == 16 and game.lap_times.size() == 2, "Reguläres Zwei-Runden-Ziel")
	_require(interior_steps > 0 and wrong_side == 0 and camera_misses == 0, "Gewählte Linie und Kamerasicht über die ganze Kurve")
	_require(game.reset_count == int(tunnel) and reset_checked == tunnel, "Keine ungewollte Rettung")
	var joined: Dictionary = {}
	for key: Vector2i in rivals_joined:
		joined[key.x] = true
	_require(joined.size() == 5 and rivals_joined.values().has(true) and rivals_joined.values().has(false),
		"Alle fünf KI-Fahrer passieren die Gabelung; Innen- und Außenlinie werden gefahren")
	results.append({"tunnel": tunnel, "laps_s": game.lap_times.duplicate(), "sector_s": sector_times,
		"sector_m": sector_paths, "checkpoints": last_gate, "resets": game.reset_count,
		"interior_steps": interior_steps, "wrong_side_steps": wrong_side, "camera_misses": camera_misses,
		"rivals_through": joined.size(), "rival_tunnel_passes": rivals_joined.values().count(true),
		"rival_main_passes": rivals_joined.values().count(false)})
	for i in range(600):
		if game.finish_cine_left <= 0.0:
			break
		_advance()


func _run() -> void:
	if OS.get_environment("XDG_DATA_HOME").is_empty() or course not in [DINO.ID, "apex_lagune"]:
		push_error("[DinoRace] Isoliertes XDG_DATA_HOME und unterstützte Strecke erforderlich")
		quit(1)
		return
	rendered = DisplayServer.get_name() != "headless"
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	root.size = VIEWPORT
	root.get_node("HostBridge")._options["childKey"] = "kart_dino_probe"
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game._show_reference_landing(true)
	await _frames(4)
	game.race_seed = SEED
	game.auto_gas = false
	game.graphics_profile = "low" if bench else "high"
	game.lightweight = bench
	LumoQuality.set_graphics_choice(game.graphics_profile, false)
	game.garage.setup.driver = "fox"
	game.garage.setup.kart = "comet"
	game.garage.setup.difficulty = "flott"
	var tracks: Control = game.reference_landing.find_child("Feature_world", true, false)
	if not is_instance_valid(tracks) or not tracks.is_visible_in_tree():
		tracks = game.reference_landing.find_child("Open_world", true, false)
	if not await _tap(tracks) or (await _choose_track(course)).is_empty():
		quit(1)
		return
	_require(game.garage.track_stage._map_track == course, "Minikarte gehört zur ausgewählten Strecke")
	if not await _tap(game.garage.next_button) or not _grid():
		quit(1)
		return
	if bench:
		_require(root.size == VIEWPORT and game.world.low_detail and game.graphics_profile == "low",
			"Beide Messstrecken in 1280×720 im niedrigen Profil")
		await _benchmark()
	else:
		_boundaries()
		if rendered:
			_bridge_clearance()
		await _drive_race(false)
		if await _result_action("ResultPrimary") and _grid():
			_require(game.checkpoint_index == 0 and game.lap_times.is_empty(), "Neustart ohne alte Zählstände")
			await _drive_race(true)
			var main: Dictionary = results[0]
			var cut: Dictionary = results[1]
			_require(main.sector_s.size() == 2 and cut.sector_s.size() == 2
				and main.sector_m[0] - cut.sector_m[0] > 20.0 and main.sector_s[0] - cut.sector_s[0] > 0.5,
				"Erste Runde ab gleicher Startaufstellung: kürzerer und schnellerer Tunnel-Sektor")
			_require(main.laps_s.size() == 2 and cut.laps_s.size() == 2 and cut.laps_s[0] < main.laps_s[0],
				"Zeitgewinn bleibt über die ganze ununterbrochene erste Runde erhalten")
			if await _result_action("ResultSecondary"):
				_require(game.menu_active and game.garage.step == 3 and game.garage.setup.track == DINO.ID,
					"Ziel führt zurück zur selben Streckenwahl")
				await _tap(game.garage.back_button)
				_require(game.reference_landing.is_visible_in_tree() and game.garage.preview_problem().is_empty(),
					"Zurück im bestehenden Kart-Hauptmenü")
	game.abandoned = true
	_require(await TEARDOWN.release_scene(self, game, "[DinoRace]"), "Szene freigegeben")
	var report := {"seed": SEED, "display": DisplayServer.get_name(), "runs": results, "failures": failures}
	print("[DinoRace] ", JSON.stringify(report))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join(course + ("_bench" if bench else "_rennen") + ".json"), FileAccess.WRITE)
		if file == null:
			push_error("[DinoRace] Bericht nicht schreibbar")
			quit(1)
			return
		file.store_string(JSON.stringify(report, "  "))
	print("[DinoRace] PASS" if failures.is_empty() else "[DinoRace] FAIL")
	quit(0 if failures.is_empty() else 1)
