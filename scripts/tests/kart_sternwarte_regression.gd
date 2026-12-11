extends SceneTree
## Sternwarten-Gipfel (Arbeitspaket LUMO-KART-B): Regressionstest der neuen Strecke in der
## echten Rennszene, gefahren nur über die sichtbaren Bedienelemente (Gas, Lenkrad, Bremse).
##
##   1. Katalog und Geometrie: Strecke im Menükatalog, geschlossene Runde, gemessene Länge,
##      keine Selbstüberschneidung, kinderfreundliche Breite und Steigung.
##   2. Zeitfahren „breit“: zwei Runden über die Gipfelstraße (Vergleichswert).
##   3. Zeitfahren „Gratweg“: zwei Runden über die Abkürzung – messbar schneller.
##   4. Zeitfahren „Fehlversuch“: Runde 1 in den Gratweg und über die offene Kante – Sturz,
##      Rücksetzer auf die Fahrbahn hinter dem Sturzpunkt-Abschnitt, Rundenzählung bleibt
##      richtig, der Fehler kostet messbar Zeit.
##   5. Rennen mit fünf Rivalen: alle Rivalen beenden beide Runden, keiner steht im Felsgrat.
##
##   godot --headless --path . --script res://scripts/tests/kart_sternwarte_regression.gd \
##     [-- --only=wide|grat|fall|race] [--loadtime=<track_id>]
const COURSE = preload("res://scripts/games/sternwarte/stern_course.gd")
const SIGNATURE = preload("res://scripts/games/kart_signature/kart_signature_tracks.gd")
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const STEP := 1.0 / 60.0
## Messstrecke um die Gipfelkurve (lokale Meter): beide Wege beginnen und enden gemeinsam.
## Das Ende liegt 240 m hinter der Zusammenführung: der Schwung der Turbofelder zählt mit.
const SECTION := Vector2(1190.0, 1700.0)
const RECORDS_FILE := "user://kart_holographic_records.cfg"
## Die Abkürzung muss je Runde mindestens so viel bringen, der Sturz mindestens so viel kosten.
const MIN_GAIN_S := 1.7
const MAX_GAIN_S := 2.4
const MIN_COST_S := 1.5
## Sichere Linie der breiten Gipfelstraße (2,1 m neben dem Felsgrat-Abstand).
const WIDE_LANE := -1.0
var failures: Array[String] = []
var game
var only := ""
var loadtime := ""


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var text := str(argument)
		if text.begins_with("--only="):
			only = text.trim_prefix("--only=")
		elif text.begins_with("--loadtime="):
			loadtime = text.trim_prefix("--loadtime=")
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		printerr("[Sternwarte] FAIL: " + label)


func _touch(finger: int, control: Control, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = (
		control.get_global_rect().get_center() * Vector2(root.size) / root.get_visible_rect().size
	)
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _steer(value: float) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	var at: Vector2 = game.joystick.get_global_rect().get_center()
	at.x += game.joystick.size.x * .31 * value
	drag.position = at * Vector2(root.size) / root.get_visible_rect().size
	Input.parse_input_event(drag)
	Input.flush_buffered_events()


## Wunschspur des Testfahrers: plan je Runde "wide", "grat" oder "fall".
func _lane(world, s: float, lap: int, plan: Array) -> float:
	var d: float = fposmod(s, world.length)
	var split: Dictionary = COURSE.SPLITS[0]
	var lane := 0.0
	if d > float(split.start) - 70.0 and d < float(split.end) + 4.0:
		var choice: String = str(plan[mini(lap, plan.size() - 1)])
		if choice == "fall" and game.reset_count > 0:
			choice = "wide"
		lane = WIDE_LANE if choice == "wide" else float(COURSE.GRAT_LANE)
		if choice == "fall" and d > 1330.0:
			return -30.0
	# 2,4 m Abstand zur Kante: in der Aufweitung vor der Gabelung folgt die Linie der Kante
	# ohne Überschwingen in die Leitplanke.
	var room: float = minf(world.road_width_at(d), world.road_width_at(d + 11.0)) * 0.5 - 2.4
	return clampf(lane, -room, room)


## Kurventempo: aus der stärksten Richtungsänderung der nächsten 60 m.
func _corner_speed(world, s: float) -> float:
	var sharpest: float = 0.0
	var a: Vector3 = world.forward(s)
	for ahead in [12.0, 24.0, 36.0, 48.0, 60.0]:
		var b: Vector3 = world.forward(s + ahead)
		sharpest = maxf(sharpest, a.angle_to(b) / ahead)
	if sharpest < 0.002:
		return 80.0
	return clampf(sqrt(26.0 / sharpest), 20.0, 80.0)


func _run() -> void:
	if not loadtime.is_empty():
		await _measure_load(loadtime)
		quit(0)
		return
	if only.is_empty():
		_catalog_and_geometry()
	var results: Dictionary = {}
	for run in [
		{"id": "wide", "mode": "time_trial", "plan": ["wide", "wide"]},
		{"id": "grat", "mode": "time_trial", "plan": ["grat", "grat"]},
		{"id": "fall", "mode": "time_trial", "plan": ["fall", "wide"]},
		{"id": "race", "mode": "race", "plan": ["grat", "wide"]},
	]:
		if not only.is_empty() and only != str(run.id):
			continue
		results[run.id] = await _drive(run)
	if results.has("wide") and results.has("grat"):
		var wide: Dictionary = results.wide
		var grat: Dictionary = results.grat
		for lap in range(2):
			var gain: float = float(wide.sections[lap]) - float(grat.sections[lap])
			var lap_gain: float = float(wide.laps[lap]) - float(grat.laps[lap])
			print(
				(
					"[Sternwarte] Runde %d: Gipfelabschnitt breit %.2f s, Gratweg %.2f s → Vorteil %.2f s; "
					+ "Rundenzeit breit %.2f s, Gratweg %.2f s → Vorteil %.2f s"
				)
				% [lap + 1, wide.sections[lap], grat.sections[lap], gain, wide.laps[lap], grat.laps[lap], lap_gain]
			)
			check(gain >= MIN_GAIN_S and gain <= MAX_GAIN_S, "Zeitvorteil der Abkürzung in Runde %d: %.2f s" % [lap + 1, gain])
			check(lap_gain >= MIN_GAIN_S * 0.75, "Rundenzeit-Vorteil Runde %d nur %.2f s" % [lap + 1, lap_gain])
		check(float(grat.time) < float(wide.time), "Gratweg-Fahrt insgesamt schneller")
	if results.has("wide") and results.has("fall"):
		var cost: float = float(results.fall.sections[0]) - float(results.wide.sections[0])
		var total_cost: float = float(results.fall.time) - float(results.wide.time)
		print(
			"[Sternwarte] Fehlversuch: Gipfelabschnitt %.2f s statt %.2f s → kostet %.2f s (gesamt %.2f s)"
			% [results.fall.sections[0], results.wide.sections[0], cost, total_cost]
		)
		check(cost >= MIN_COST_S, "Sturz kostet nur %.2f s" % cost)
		check(total_cost >= MIN_COST_S * 0.6, "Sturz kostet über das Rennen nur %.2f s" % total_cost)
	print("[Sternwarte] ", "PASS" if failures.is_empty() else failures)
	quit(0 if failures.is_empty() else 1)


# ------------------------------------------------------------------ Katalog und Geometrie


func _catalog_and_geometry() -> void:
	var listed := false
	for entry in CATALOG.TRACKS:
		if str(entry.id) == COURSE.ID:
			listed = true
			check(str(entry.name) == COURSE.NAME, "Katalogname")
			check(not str(entry.description).is_empty() and not str(entry.tag).is_empty(), "Katalogtext")
	check(listed, "Strecke steht im Menükatalog (kart_catalog.TRACKS)")
	check(SIGNATURE.has(COURSE.ID), "Strecke ist als Signatur-Strecke registriert")
	var world = load("res://scripts/games/kart_world.gd").new()
	root.add_child(world)
	world.build(true, COURSE.ID, true)
	var length: float = world.length
	check(absf(length - float(COURSE.LENGTH)) < 0.5, "Rundenlänge %.2f m" % length)
	var first: Vector3 = world.position_at(0.0)
	var last: Vector3 = world.position_at(length - 0.01)
	check(first.distance_to(last) < 0.2, "Runde geschlossen (%.3f m)" % first.distance_to(last))
	var turn_gap: float = world.forward(0.0).angle_to(world.forward(length - 0.6))
	check(turn_gap < 0.02, "Start/Ziel ohne Knick (%.4f rad)" % turn_gap)
	# Kein Kreuzen: zwei Stellen, die auf der Bahn weit auseinander liegen, bleiben auch im
	# Gelände deutlich getrennt (Fahrbahnbreite beider Stellen plus 20 m).
	var nearest := INF
	var steepest := 0.0
	var narrowest := INF
	var points: Array[Vector3] = []
	var d := 0.0
	while d < length:
		points.append(world.position_at(d))
		narrowest = minf(narrowest, world.road_width_at(d))
		steepest = maxf(steepest, absf(world.forward(d).y))
		d += 5.0
	for i in range(points.size()):
		for j in range(i + 24, points.size()):
			if (points.size() - j + i) < 24:
				continue
			nearest = minf(nearest, Vector2(points[i].x - points[j].x, points[i].z - points[j].z).length())
	check(nearest > 50.0, "kein Kreuzen der Fahrbahn (kleinster Abstand %.1f m)" % nearest)
	check(narrowest >= 13.0 - 0.01, "Fahrbahn mindestens 13 m breit (%.2f m)" % narrowest)
	check(steepest < 0.14, "Steigung höchstens 14 %% (%.3f)" % steepest)
	var split: Dictionary = COURSE.SPLITS[0]
	var edge: Dictionary = COURSE.OPEN_EDGES[0]
	check(world.open_edge_side(float(edge.start) + 20.0) == -1.0, "Gratweg: offene Kante innen")
	check(world.open_edge_side(float(edge.start) - 5.0) == 0.0, "vor dem Gratweg Geländer")
	check(world.open_edge_side(float(edge.end) + 5.0) == 0.0, "nach dem Gratweg Geländer")
	var mid: float = (float(split.start) + float(split.end)) * 0.5
	var free_room: float = (
		world.road_width_at(mid) * 0.5 - (absf(float(split.lateral)) + float(split.half))
	)
	check(free_room >= 5.0 and free_room <= 7.0, "Gratweg %.1f m breit (schmal, aber fahrbar)" % free_room)
	check(world.action.kickers.size() >= 3, "drei Sprünge je Runde (%d)" % world.action.kickers.size())
	print(
		"[Sternwarte] Geometrie: Länge %.2f m, kleinster Abstand %.1f m, Breite ≥ %.1f m, Steigung ≤ %.1f %%, Gratweg %.1f m"
		% [length, nearest, narrowest, steepest * 100.0, free_room]
	)
	world.free()


# ------------------------------------------------------------------ Ladezeit


## Kaltstart einer Strecke in einem frischen Prozess: Szene laden und Rennen starten.
func _measure_load(track: String) -> void:
	root.get_node("HostBridge")._options["childKey"] = "sternwarte_load_%d" % Time.get_ticks_usec()
	var started := Time.get_ticks_msec()
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var scene_ms: int = Time.get_ticks_msec() - started
	started = Time.get_ticks_msec()
	game._start_selected_race(
		{"mode": "race", "driver": "fox", "kart": "comet", "track": track, "difficulty": "flott"}
	)
	await process_frame
	await process_frame
	var race_ms: int = Time.get_ticks_msec() - started
	print("[Sternwarte] Ladezeit %s: Szene %d ms, Rennstart %d ms" % [track, scene_ms, race_ms])
	await TEARDOWN.release_scene(self, game, "[Sternwarte]")


# ------------------------------------------------------------------ Fahrt


func _drive(run: Dictionary) -> Dictionary:
	var label: String = str(run.id)
	var requested_size := root.size
	root.get_node("HostBridge")._options["childKey"] = "sternwarte_%s_%d" % [label, Time.get_ticks_usec()]
	# Jede Messfahrt beginnt ohne gespeicherten Rekord: gleiche Bedingungen, kein Geisterkart.
	DirAccess.remove_absolute(RECORDS_FILE)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	root.size = requested_size
	await process_frame
	game.auto_gas = false
	game._start_selected_race(
		{"mode": str(run.mode), "driver": "fox", "kart": "comet", "track": COURSE.ID, "difficulty": "flott"}
	)
	await process_frame
	await process_frame
	var world = game.world
	var length: float = game.track_length
	check(game.track_id == COURSE.ID and game.TOTAL_LAPS == 2, "%s: Rennen gestartet" % label)
	check(absf(length - float(COURSE.LENGTH)) < 0.5, "%s: Rundenlänge %.2f m" % [label, length])
	check(world.has_node("SignatureEnvironment"), "%s: Welt mit Kulisse" % label)
	var environment = world.get_node("SignatureEnvironment")
	var lake := environment.get_node("Sternensee") as MeshInstance3D
	var rim: float = world.position_at((COURSE.SUMMIT.x + COURSE.SUMMIT.y) * 0.5).y
	check(lake.visible and rim - lake.position.y > 5.0 and rim - lake.position.y < 16.0,
		"%s: Sternensee liegt unter dem Grat auf Sichthöhe der Gipfelanfahrt" % label)
	check(lake.position.y > environment.ground_height(lake.position.x, lake.position.z),
		"%s: Wasserfläche liegt über dem Grund des Sternenkessels" % label)
	check(
		game.item_boxes.size() >= 5 and game.catalog_boxes.size() >= 12,
		"%s: Item-Ringe %d, Zufallsprismen %d" % [label, game.item_boxes.size(), game.catalog_boxes.size()]
	)
	for i in range(1200):
		game._physics_process(STEP)
		if game.racing:
			break
	await process_frame
	_touch(1, game.joystick, true)
	_touch(2, game.gas_button, true)
	check(game.gas_held and game.joystick.touch_id == 1, "%s: Gas und Lenkrad aktiv" % label)
	var braking := false
	var farthest_step := 0.0
	var last_at: Vector3 = game.player.position
	var top_speed := 0.0
	var laps: Array[float] = []
	var section_in: Array[float] = [-1.0, -1.0]
	var sections: Array[float] = [-1.0, -1.0]
	var grat_outermost: Array[float] = [-INF, -INF]
	var divider_hits := 0
	var rival_sides: Dictionary = {}
	var rival_off_road := 0
	var fall: Dictionary = {}
	var resets_before := 0
	var plan: Array = run.plan
	for tick in range(30000):
		var s: float = game.previous_road_distance
		var lap: int = int(game.distance / length)
		var local: float = fposmod(game.distance, length)
		var lane: float = _lane(world, s, lap, plan)
		var aim: Vector3 = world.position_at(s + 11.0, lane) - game.player.position
		_steer(clampf(-angle_difference(game.player_heading, atan2(-aim.x, -aim.z)) * 2.5, -1, 1))
		var target: float = _corner_speed(world, s + 6.0)
		var brake: bool = not game.airborne and game.speed > target + (0.0 if braking else 2.0)
		if brake != braking:
			braking = brake
			_touch(3, game.brake_button, brake)
		var before: Dictionary = {"distance": game.distance, "lane": game.lane, "local": local}
		game._physics_process(STEP)
		top_speed = maxf(top_speed, game.speed)
		if game.reset_count > resets_before:
			# Rücksetzer: wo stand das Kart davor, wo steht es jetzt?
			resets_before = game.reset_count
			var road: Dictionary = world.sample_road(game.player.position)
			fall = {
				"from": float(before.local),
				"from_lane": float(before.lane),
				"to": float(road.distance),
				"to_lane": float(road.lateral),
				"height": game.player.position.y - world.position_at(float(road.distance), float(road.lateral)).y,
				"speed": game.speed,
				"lap": lap,
				"checkpoints": game.checkpoint_index,
			}
		else:
			farthest_step = maxf(farthest_step, last_at.distance_to(game.player.position))
		last_at = game.player.position
		if laps.size() < int(game.distance / length):
			laps.append(game.elapsed)
		if lap < 2:
			var now_local: float = fposmod(game.distance, length)
			if section_in[lap] < 0.0 and now_local >= SECTION.x and now_local < SECTION.y:
				section_in[lap] = game.elapsed
			if section_in[lap] >= 0.0 and sections[lap] < 0.0 and now_local >= SECTION.y:
				sections[lap] = game.elapsed - section_in[lap]
			if now_local > 1280.0 and now_local < 1440.0:
				grat_outermost[lap] = maxf(grat_outermost[lap], game.lane)
		for i in range(game.opponents.size()):
			var wall: Vector2 = SIGNATURE.divider(COURSE.ID, game.opponent_distances[i])
			var rival_lane: float = float(game.opponent_lanes[i])
			if wall.x > 0.3:
				if absf(rival_lane - wall.y) < wall.x + 0.4:
					divider_hits += 1
				var key := "gratweg" if rival_lane < wall.y else "breit"
				rival_sides[key] = int(rival_sides.get(key, 0)) + 1
			if absf(rival_lane) > world.road_width_at(game.opponent_distances[i]) * 0.5:
				rival_off_road += 1
		if game.finished:
			break
		if tick % 240 == 0:
			await process_frame
	var player_time: float = game.elapsed
	check(
		game.finished and game.checkpoint_index == 16,
		"%s: zwei Runden, 16 Checkpoints (%d)" % [label, game.checkpoint_index]
	)
	check(laps.size() == 2, "%s: zwei Runden gezählt (%d)" % [label, laps.size()])
	check(farthest_step < 3.5, "%s: durchgehende Fahrt ohne Sprungstelle (%.2f m)" % [label, farthest_step])
	check(
		game.action_kicker_jumps >= 6 and game.landing_count >= 6,
		"%s: Sprünge %d, Landungen %d" % [label, game.action_kicker_jumps, game.landing_count]
	)
	if label == "fall":
		check(game.reset_count == 1, "fall: genau ein Rücksetzer (%d)" % game.reset_count)
		check(game.action_edge_falls == 1, "fall: Sturz von der offenen Kante gezählt (%d)" % game.action_edge_falls)
		check(not fall.is_empty(), "fall: Rücksetzer beobachtet")
		if not fall.is_empty():
			check(int(fall.lap) == 0, "fall: Sturz in Runde 1")
			check(
				float(fall.from) > 1330.0 and float(fall.from) < float(COURSE.OPEN_EDGES[0].end) + 40.0,
				"fall: Sturz am Gratweg (%.1f m)" % float(fall.from)
			)
			check(
				float(fall.to) <= float(fall.from) + 1.0 and float(fall.to) > float(fall.from) - 120.0,
				"fall: Rücksetzpunkt hinter dem Sturzpunkt (%.1f → %.1f m)" % [fall.from, fall.to]
			)
			check(absf(float(fall.to_lane)) <= 3.6, "fall: Rücksetzer auf der breiten Straße (quer %.2f m)" % float(fall.to_lane))
			check(absf(float(fall.height)) < 0.5, "fall: Kart steht auf der Fahrbahn (%.2f m)" % float(fall.height))
			check(float(fall.speed) <= 6.5, "fall: Neustart mit wenig Schwung (%.1f m/s)" % float(fall.speed))
			print(
				"[Sternwarte] fall: Sturz bei %.1f m (quer %.1f m) → Rücksetzer bei %.1f m (quer %.2f m), %.1f m/s, Checkpoints %d"
				% [fall.from, fall.from_lane, fall.to, fall.to_lane, fall.speed, fall.checkpoints]
			)
	else:
		check(game.reset_count == 0, "%s: ohne Rücksetzer (%d)" % [label, game.reset_count])
	if label == "grat":
		for lap in range(2):
			check(
				grat_outermost[lap] < float(COURSE.SPLITS[0].lateral) - float(COURSE.SPLITS[0].half),
				"grat: Runde %d wirklich auf dem Gratweg (äußerste Querlage %.2f m)" % [lap + 1, grat_outermost[lap]]
			)
	if label == "wide":
		for lap in range(2):
			check(
				grat_outermost[lap] > float(COURSE.SPLITS[0].lateral) + float(COURSE.SPLITS[0].half),
				"wide: Runde %d auf der Gipfelstraße (%.2f m)" % [lap + 1, grat_outermost[lap]]
			)
	var finish_times: Array = []
	if str(run.mode) == "race":
		check(game.opponents.size() == 5, "race: fünf Rivalen (%d)" % game.opponents.size())
		finish_times.resize(game.opponents.size())
		for i in range(game.opponents.size()):
			finish_times[i] = player_time if game.opponent_distances[i] >= length * 2.0 else -1.0
		var after := player_time
		for tick in range(60 * 150):
			game._drive_opponents(STEP)
			after += STEP
			var done := true
			for i in range(game.opponents.size()):
				if finish_times[i] < 0.0 and game.opponent_distances[i] >= length * 2.0:
					finish_times[i] = after
				done = done and finish_times[i] >= 0.0
				var wall: Vector2 = SIGNATURE.divider(COURSE.ID, game.opponent_distances[i])
				if wall.x > 0.3 and absf(float(game.opponent_lanes[i]) - wall.y) < wall.x + 0.4:
					divider_hits += 1
			if done:
				break
			if tick % 600 == 0:
				await process_frame
		check(
			finish_times.all(func(t): return float(t) > 0.0),
			"race: alle fünf Rivalen beenden beide Runden %s" % str(finish_times)
		)
		check(divider_hits == 0, "race: kein Rivale im Felsgrat (%d)" % divider_hits)
		check(rival_off_road == 0, "race: kein Rivale neben der Fahrbahn (%d)" % rival_off_road)
		print(
			"[Sternwarte] race: Platz %d, Rivalen im Ziel nach %s s, Wege an der Gipfelkurve %s"
			% [game._place(), str(finish_times.map(func(t): return snappedf(float(t), 0.01))), str(rival_sides)]
		)
	var lap_times: Array[float] = []
	for i in range(laps.size()):
		lap_times.append(laps[i] - (laps[i - 1] if i > 0 else 0.0))
	print(
		(
			"[Sternwarte] %s (%s): Zeit %.2f s, Runden %s, Gipfelabschnitt %s, Spitze %.1f m/s, "
			+ "Sprünge %d, Wandkontakte %d, Rücksetzer %d, Item-Ringe %d, Zufallsprismen %d"
		)
		% [
			label,
			str(run.mode),
			player_time,
			str(lap_times.map(func(t): return snappedf(t, 0.01))),
			str(sections.map(func(t): return snappedf(t, 0.01))),
			top_speed,
			game.action_kicker_jumps,
			game.wall_contacts,
			game.reset_count,
			game.item_boxes.size(),
			game.catalog_boxes.size()
		]
	)
	_touch(2, game.gas_button, false)
	_touch(1, game.joystick, false)
	_touch(3, game.brake_button, false)
	check(await TEARDOWN.release_scene(self, game, "[Sternwarte]"), "%s: Szene freigegeben" % label)
	return {"time": player_time, "laps": lap_times, "sections": sections}
