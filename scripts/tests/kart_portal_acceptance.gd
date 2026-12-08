extends SceneTree
## Unabhängige Abnahme Portal-Expedition (Bot 4, LUMO-Kart-Auftrag 8.12.2026).
## Prüft NUR, ändert keinen Produktcode. Fehlende Hooks werden als "fehlt"
## gemeldet und zählen als nicht bestanden, nie als bestanden.
##
## Aufruf (headless, Funktion):   godot --headless --path . --script res://scripts/tests/kart_portal_acceptance.gd -- --runs=30 --out=/pfad
## Aufruf (Bild, xvfb+Software):  xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . --script res://scripts/tests/kart_portal_acceptance.gd -- --runs=0 --capture --out=/pfad
## Optionen: --runs=N (Standard 30), --max-steps=N, --capture, --out=DIR, --only=plan|race|quality
## Headless-Läufe sind KEIN Sicht- und KEIN Gerätebeleg; Software-Render ist kein Fold7/Tab-A11+-Beleg.
const PLAN = preload("res://scripts/games/kart_portal/portal_event_plan.gd")
const ROAD = preload("res://scripts/games/kart_portal/portal_road.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const MARK := "[PortalAbnahme]"
const STEP := 1.0 / 60.0
const REQUIRED_EVENTS := 40
const REQUIRED_LAPS := 3
const MAX_DRIVERS := 12
const PROFILES := ["low", "medium", "high"]
const DRIVER_COUNTS := [12, 8, 6, 4, 1]
## Primitive Mesh-Typen gelten an Ereignissen als Platzhalter-Befund (Heinz: hochwertig, keine Ersatzformen).
const PRIMITIVES := ["BoxMesh", "SphereMesh", "CylinderMesh", "CapsuleMesh", "PrismMesh", "TorusMesh"]
## Flächen (Decals, Turbofelder) sind nicht automatisch Platzhalter: nur im Bild beurteilen.
const FLAT_PRIMITIVES := ["PlaneMesh", "QuadMesh"]
## Sprung pro 1/60 s, ab dem ohne Rücksetzer ein Teleport gemeldet wird (150 m/s).
const TELEPORT_M := 2.5

var checks := 0
var failures := 0
var findings: Array = []
var result := {"hooks": {}, "plan": {}, "races": [], "quality": {}, "captures": [], "audio": [], "perf": {}}
var out_dir := ""
var args := {}


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		findings.append(label)
		printerr(MARK, " FAIL: ", label)
	return value


func _arg(name: String, fallback: String) -> String:
	return str(args.get(name, fallback))


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"


func _run() -> void:
	_parse_args()
	out_dir = _arg("out", "user://portal_abnahme")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var only := _arg("only", "")
	var git_out: Array = []
	OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "HEAD"], git_out)
	var dirty_out: Array = []
	OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "status", "--porcelain", "--untracked-files=no"], dirty_out)
	var sha_run := str(git_out[0]).strip_edges() if git_out.size() > 0 else "unbekannt"
	var user_dir := OS.get_user_data_dir()
	print(MARK, " SHA ", sha_run, " dirty=", not str(dirty_out[0]).strip_edges().is_empty() if dirty_out.size() > 0 else "?", " user_dir=", user_dir)
	result.sha = {"git_head": sha_run, "arbeitsbaum_veraendert": (not str(dirty_out[0]).strip_edges().is_empty()) if dirty_out.size() > 0 else null,
		"user_dir": user_dir, "hinweis": "Ergebnis gilt nur für diesen SHA."}
	# Eigener Speicherordner: ein vorhandener Spielstand wäre ein falscher Fehler (Bot 1).
	_check(not FileAccess.file_exists("user://kart_sonnenhafen_session.cfg"), "Start: sauberer user://-Ordner (kein vorhandener Spielstand in %s; XDG_DATA_HOME setzen)" % user_dir)
	var xdg := OS.get_environment("XDG_DATA_HOME")
	_check(not xdg.is_empty() and user_dir.begins_with(xdg), "Start: eigenes XDG_DATA_HOME gesetzt, user:// nicht der geteilte Standardordner (%s)" % user_dir)
	result.meta = {"display": DisplayServer.get_name(), "renderer": RenderingServer.get_current_rendering_driver_name(),
		"godot": Engine.get_version_info().string, "headless_note": "Headless/Software-Render ist kein Sicht- oder Gerätebeleg; Fold7 und Tab A11+ offen."}
	if only in ["", "plan"]:
		_plan_checks()
	var game = await _new_game()
	_probe_hooks(game)
	game.queue_free()
	await _frames(4)
	if only in ["", "quality"]:
		await _quality_and_capture()
	if only in ["", "strecken"]:
		await _track_ideas_quality()
	if only in ["", "race"]:
		var runs := int(_arg("runs", "30"))
		if not bool(result.hooks.get("start_rules_qa_race", false)) and runs > 1:
			# Ohne Renn-Hook ist jede Konfiguration gleich (City-Training, comet, 1 Fahrer):
			# ein Basislauf genügt, die übrigen werden ehrlich als blockiert gezählt.
			result.races_blocked = runs - 1
			_check(false, "Rennen 1..%d nicht ausführbar: Hook start_rules_qa_race fehlt" % (runs - 1))
			runs = 1
		for i in range(runs):
			await _race(i)
	result.summary = {"checks": checks, "failures": failures, "findings_unique": _unique(findings).size()}
	var f := FileAccess.open(out_dir.path_join("portal_abnahme.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(result, "  "))
	print(MARK, " ", JSON.stringify(result.summary))
	for line in _unique(findings).slice(0, 60):
		print(MARK, " BEFUND: ", line)
	quit(1 if failures else 0)


func _unique(items: Array) -> Array:
	var seen := {}
	var outl: Array = []
	for it in items:
		var key := str(it).split(" (")[0]
		if not seen.has(key):
			seen[key] = true
			outl.append(it)
	return outl


func _frames(count: int = 5) -> void:
	for i in range(count):
		await process_frame


func _new_game():
	var host = root.get_node_or_null("HostBridge")
	if host:
		host._options["soundEnabled"] = true
		host._options["childKey"] = "portal_abnahme_%s" % OS.get_process_id()
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(6)
	return game


# ---------------------------------------------------------------- Plan (rein)
func _plan_checks() -> void:
	var stations := 0
	for s in PLAN.STATIONS:
		if str(s[1]) != "finish":
			stations += 1
	_check(stations >= REQUIRED_EVENTS, "Plan: mindestens 40 Ereignisse (%d)" % stations)
	_check(PLAN.LAP_COUNT == REQUIRED_LAPS, "Plan: drei Runden (%d)" % PLAN.LAP_COUNT)
	var kinds := {}
	for s in PLAN.STATIONS:
		kinds[str(s[1])] = int(kinds.get(str(s[1]), 0)) + 1
	var scenery := int(kinds.get("scenery", 0))
	# Kulisse ist kein befahrbares Ereignis; Heinz verlangt 40 ausgelöste UND befahrbare.
	_check(stations - scenery >= REQUIRED_EVENTS, "Plan: 40 befahrbare Ereignisse ohne reine Kulisse (%d, davon Kulisse %d)" % [stations - scenery, scenery])
	var bad_seeds := 0
	var identical_laps := 0
	for seed_value in [0, 1, 7, 42, 1337, -5, 9223372036854775807]:
		var masks: Array = []
		for lap in range(1, 4):
			var ev := PLAN.events_for_lap(lap, seed_value)
			if not PLAN.validate_lap(ev).is_empty():
				bad_seeds += 1
			masks.append(ev.map(func(e): return [e.blocked_lanes, e.routes.size()]))
		if masks[0] == masks[1] or masks[1] == masks[2]:
			identical_laps += 1
		_check(PLAN.events_for_lap(2, seed_value) == PLAN.events_for_lap(2, seed_value), "Plan: Seed %d reproduzierbar" % seed_value)
	_check(bad_seeds == 0, "Plan: validate_lap ohne Fehler (%d)" % bad_seeds)
	_check(identical_laps == 0, "Plan: drei unterschiedliche Runden (%d Seeds gleich)" % identical_laps)
	var finale: Dictionary = PLAN.events_for_lap(1, 3)[38]
	_check(finale.id == "finale_decision" and finale.routes.size() == 3, "Plan: Finale drei Routen")
	result.plan = {"stations_without_finish": stations, "kinds": kinds, "bad_seeds": bad_seeds, "identical_laps": identical_laps}


# ---------------------------------------------------------------- Hooks
## Hook-Namen laut SCHNITTSTELLEN.md (Bot 1: portal_event_log, Bot 3: start_rules_qa_race,
## race_laps, rules_regulator, rules_race_seed, rules_profile).
const HOOKS_GAME := ["start_rules_qa_race", "race_laps"]
const HOOKS_PROPS := ["portal_event_log", "rules_regulator", "rules_race_seed", "rules_profile", "race_seed"]


func _probe_hooks(game) -> void:
	var h := {}
	for m in HOOKS_GAME:
		h[m] = game.has_method(m) or game.get(m) != null
	for p in HOOKS_PROPS:
		h[p] = game.get(p) != null
	h["start_portal_city_qa (Basis)"] = game.has_method("start_portal_city_qa")
	h["portal_in_catalog"] = game._is_catalog_track("portal_expedition_qa") if game.has_method("_is_catalog_track") else false
	h["TOTAL_LAPS"] = int(game.TOTAL_LAPS)
	h["rivalen_basis"] = game.opponent_distances.size()
	result.hooks = h
	for m in ["start_rules_qa_race", "race_laps", "portal_event_log", "rules_race_seed"]:
		_check(bool(h[m]), "Hook fehlt: %s (siehe SCHNITTSTELLEN.md Test-Hooks)" % m)
	print(MARK, " Hooks ", JSON.stringify(h))


# ---------------------------------------------------------------- Rennen
func _config(i: int) -> Dictionary:
	var karts: Array = FLEET.KARTS.map(func(k): return str(k.id))
	return {"kart": karts[i % karts.size()], "driver": "fox", "seed": 1000 + i * 7919,
		"profile": PROFILES[i % PROFILES.size()], "drivers": DRIVER_COUNTS[i % DRIVER_COUNTS.size()],
		"mode": "time_trial" if i % 10 == 9 else "race", "lane_bias": [-1, 0, 1][(i / 3) % 3]}


func _race(i: int) -> void:
	var cfg := _config(i)
	var game = await _new_game()
	var row := {"run": i, "config": cfg}
	var started := false
	if game.has_method("start_rules_qa_race"):
		game.selected_kart = str(cfg.kart)
		game.selected_driver = str(cfg.driver)
		started = bool(game.start_rules_qa_race("portal_expedition_qa", str(cfg.profile), int(cfg.seed), str(cfg.mode)))
		row.entry = "start_rules_qa_race"
		row.kart_used = str(game.player.kart_style) if is_instance_valid(game.player) else ""
		_check(row.kart_used == str(cfg.kart), "Rennen %d fährt gewähltes Kart %s (%s)" % [i, cfg.kart, row.kart_used])
	else:
		# Basis: nur privates City-Training (1 Fahrer, comet, kein Ziel). Ehrlich als Ersatz markiert.
		started = game.start_portal_city_qa()
		row.entry = "start_portal_city_qa (Basis-Ersatz, Konfiguration NICHT anwendbar)"
	if not _check(started, "Rennen %d startet" % i):
		result.races.append(row)
		game.queue_free()
		await _frames(3)
		return
	var laps: int = int(game.race_laps()) if game.has_method("race_laps") else int(game.TOTAL_LAPS)
	var length: float = float(game.track_length)
	var max_steps := int(_arg("max-steps", str(int(length * REQUIRED_LAPS / 12.0 * 60.0))))
	var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC)
	var peak := mem0
	var step_us: Array[int] = []
	var teleports := 0
	var resets0: int = int(game.reset_count)
	var prev_d: float = float(game.distance)
	var prev_rivals: Array = game.opponent_distances.duplicate()
	game.auto_gas = true
	var steps := 0
	var real_race: bool = row.entry == "start_rules_qa_race"
	while steps < max_steps and not game.finished:
		if not real_race and float(game.distance) >= length * REQUIRED_LAPS:
			break
		var target: float = float(cfg.lane_bias) * 3.0
		game.steering = clampf((target - float(game.lane)) * 0.5, -0.5, 0.5)
		var t0 := Time.get_ticks_usec()
		game._physics_process(STEP)
		step_us.append(Time.get_ticks_usec() - t0)
		var resets: int = int(game.reset_count)
		if absf(float(game.distance) - prev_d) > TELEPORT_M and resets == resets0:
			teleports += 1
		resets0 = resets
		prev_d = float(game.distance)
		for r in range(mini(prev_rivals.size(), game.opponent_distances.size())):
			if absf(float(game.opponent_distances[r]) - float(prev_rivals[r])) > TELEPORT_M:
				teleports += 1
		prev_rivals = game.opponent_distances.duplicate()
		steps += 1
		if steps % 600 == 0:
			peak = maxf(peak, Performance.get_monitor(Performance.MEMORY_STATIC))
			await process_frame
	# Auslaufen: nach dem Zieleinlauf fahren die Rivalen regulär weiter, bis alle
	# im Ziel sind (Spiel begrenzt auf RULES_RUNOUT_MAX_S). Gemessen wird danach.
	var runout_steps := 0
	if game.has_method("rules_rivals_running"):
		while game.rules_rivals_running() and runout_steps < int(130.0 / STEP):
			game._physics_process(STEP)
			runout_steps += 1
			if runout_steps % 600 == 0:
				await process_frame
	row.runout_s = snappedf(runout_steps * STEP, 0.1)
	step_us.sort()
	row.steps = steps
	row.distance_m = snappedf(float(game.distance), 0.1)
	row.laps_expected = laps
	row.lap_times = game.lap_times.duplicate()
	row.finished = bool(game.finished)
	row.completed = bool(game.completed_race)
	row.checkpoint_index = int(game.checkpoint_index)
	row.resets = int(game.reset_count)
	row.teleports = teleports
	row.drivers = 1 + game.opponents.size()
	row.sim_step_ms = {"p50": _pct(step_us, 0.5), "p95": _pct(step_us, 0.95), "max": _pct(step_us, 1.0)}
	row.mem_static_mb = {"start": snappedf(mem0 / 1048576.0, 0.1), "peak": snappedf(peak / 1048576.0, 0.1)}
	_check(laps == REQUIRED_LAPS, "Rennen %d drei Runden konfiguriert (%d)" % [i, laps])
	_check(row.finished and row.completed and row.lap_times.size() == REQUIRED_LAPS, "Rennen %d drei Runden vollständig (%.0f m, %d Runden)" % [i, row.distance_m, row.lap_times.size()])
	_check(teleports == 0, "Rennen %d kein Teleport (%d)" % [i, teleports])
	var expected_drivers: int = 1 if cfg.mode == "time_trial" else {"low": 6, "medium": 8, "high": 12}[cfg.profile]
	row.drivers_expected = expected_drivers
	_check(row.drivers == expected_drivers, "Rennen %d Fahrerzahl %d für Profil %s (%d)" % [i, expected_drivers, cfg.profile, row.drivers])
	_events_for_run(game, i, row)
	_gates_for_run(game, i, row, laps)
	await _audio_after_finish(game, i, row)
	result.races.append(row)
	print(MARK, " Rennen ", JSON.stringify(row))
	game.abandoned = true
	game.queue_free()
	await _frames(4)


func _pct(sorted_us: Array[int], q: float) -> float:
	if sorted_us.is_empty():
		return -1.0
	return snappedf(sorted_us[clampi(int(q * (sorted_us.size() - 1)), 0, sorted_us.size() - 1)] / 1000.0, 0.001)


func _events_for_run(game, i: int, row: Dictionary) -> void:
	var log_v: Variant = game.get("portal_event_log")
	if not log_v is Array:
		row.events = "Hook portal_event_log fehlt – Auslösung/Durchfahrt nicht nachweisbar"
		return
	var log: Array = log_v
	var by := {}
	var warned := {}
	for rec in log:
		var key0 := "%s@%d" % [rec.get("id"), int(rec.get("lap", 0))]
		if str(rec.get("kind", "")) == "warning":
			warned[key0] = true
		else:
			by[key0] = rec
	var missing: Array = []
	var not_passed: Array = []
	var no_warning: Array = []
	var hits: Array = []
	for lap in range(1, REQUIRED_LAPS + 1):
		for ev in PLAN.events_for_lap(lap, int(row.config.seed)):
			if ev.kind == "finish":
				continue
			var key := "%s@%d" % [ev.id, lap]
			if not by.has(key):
				missing.append(key)
				continue
			# Durchfahren: Ergebnis vorhanden und Fahrer kam an der Station vorbei (global_m >= Stationsmeter dieser Runde).
			var gm: float = float(by[key].get("global_m", -1.0))
			if str(by[key].get("outcome", "")).is_empty() or gm < float(lap - 1) * float(game.track_length) + float(ev.at_m) - 1.0:
				not_passed.append(key)
			if int(ev.blocked_lanes) != 0 and not warned.has(key):
				no_warning.append(key)
			if str(by[key].get("outcome", "")) == "hit":
				hits.append(key)
	row.events = {"logged": log.size(), "missing": missing.size(), "not_passed": not_passed.size(), "no_warning": no_warning.size(), "hits": hits.size(), "hits_ids": hits.slice(0, 10)}
	_check(missing.is_empty(), "Rennen %d alle Ereignisse ausgelöst (fehlen %d: %s)" % [i, missing.size(), missing.slice(0, 5)])
	_check(not_passed.is_empty(), "Rennen %d alle Ereignisse durchfahren (%d)" % [i, not_passed.size()])
	_check(no_warning.is_empty(), "Rennen %d Warnung vor jeder Sperre (%d)" % [i, no_warning.size()])


func _gates_for_run(game, i: int, row: Dictionary, laps: int) -> void:
	var reg: Variant = game.get("rules_regulator")
	if reg == null or not reg.has_method("snapshot"):
		row.gates = "Hook rules_regulator fehlt; Basis-checkpoint_index=%d (Ziel braucht %d)" % [game.checkpoint_index, laps * 8]
		_check(false, "Rennen %d Gate-Regler nicht prüfbar" % i)
		return
	var snap: Dictionary = reg.snapshot()
	var racers: Dictionary = snap.get("racers", {})
	var me: Dictionary = racers.get(0, racers.get("0", {}))
	var need: int = int(snap.get("gates_per_lap", 0)) * int(snap.get("laps", 0))
	var ai_finished := 0
	var ai_respawns := 0
	var rejected := 0
	for k in racers:
		rejected += int(racers[k].get("rejected_jumps", 0))
		if str(k) != "0":
			ai_finished += 1 if bool(racers[k].get("finished", false)) else 0
			ai_respawns += int(racers[k].get("respawns", 0))
	row.gates = {"gates_per_lap": snap.get("gates_per_lap"), "laps": snap.get("laps"), "player_passed": me.get("gates_passed"),
		"player_respawns": me.get("respawns"), "rejected_jumps": rejected, "ai_finished": ai_finished, "ai_total": racers.size() - 1,
		"ai_respawns": ai_respawns, "missed_events": (reg.get("events_log") as Array).filter(func(e): return str(e.get("kind", "")) == "missed").size() if reg.get("events_log") is Array else -1}
	_check(not row.finished or int(me.get("gates_passed", 0)) >= need, "Rennen %d Ziel erst nach allen Pflicht-Gates (%s/%d)" % [i, me.get("gates_passed"), need])
	_check(rejected == 0, "Rennen %d keine abgelehnten Sprünge/Teleports (%d)" % [i, rejected])
	_check(racers.size() - 1 == 0 or ai_finished == racers.size() - 1, "Rennen %d alle KI-Fahrer im Ziel (%d/%d)" % [i, ai_finished, racers.size() - 1])


func _audio_after_finish(game, i: int, row: Dictionary) -> void:
	if not row.finished:
		row.audio = "nicht prüfbar: Rennen nicht beendet"
		return
	for k in range(600):
		if float(game.finish_cine_left) <= 0.0:
			break
		game._physics_process(STEP)
	await _frames(3)
	var audio = game.kart_audio
	var motors: bool = is_instance_valid(audio.player_motor.body) and audio.player_motor.body.playing
	for v in audio.rival_motors:
		if is_instance_valid(v.body):
			motors = motors or v.body.playing
	row.audio = {"music": str(audio._current), "motors_playing": motors}
	_check(not motors, "Rennen %d Motoren nach Ziellinie aus" % i)


# ---------------------------------------------------------------- Qualität und Bild
func _quality_and_capture() -> void:
	var game = await _new_game()
	if not _check(game.start_portal_city_qa(), "Qualität: Portalwelt baut auf"):
		return
	await _frames(4)
	var stage: Node = game.world.get_node_or_null("LumoCity")
	var q := {"originalmodelle": 0, "primitive": [], "flaechen_im_bild_pruefen": [], "glb_pfade": {}, "fehlende_modelle": 0}
	if stage:
		_scan(stage, q)
	var reused: Array = []
	for p in q.glb_pfade:
		if int(q.glb_pfade[p]) >= 6:
			reused.append("%s x%d" % [p.get_file(), q.glb_pfade[p]])
	q.mehrfach_genutzt = reused
	q.welten = stage.get_children().map(func(c): return str(c.name)) if stage else []
	result.quality = q
	_check(stage != null, "Qualität: Portal-Bühne LumoCity vorhanden")
	_check(q.primitive.is_empty(), "Qualität: keine primitiven Ersatzformen an Ereignissen (%d: %s)" % [q.primitive.size(), q.primitive.slice(0, 6)])
	for w in ["Himmel", "Kristall", "Orbit", "Finale"]:
		var hit := false
		for n in q.welten:
			hit = hit or n.findn(w) >= 0 or n.findn({"Himmel": "Sky", "Kristall": "Crystal", "Orbit": "Space", "Finale": "Final"}[w]) >= 0
		_check(hit, "Qualität: Welt %s gebaut" % w)
	print(MARK, " Qualität ", JSON.stringify(q))
	if "capture" in args:
		await _capture_stations(game)
	game.abandoned = true
	game.queue_free()
	await _frames(4)


func _scan(node: Node, q: Dictionary) -> void:
	if node.name == "Originalmodell":
		q.originalmodelle += 1
		var path := str(node.scene_file_path)
		if not path.is_empty():
			q.glb_pfade[path] = int(q.glb_pfade.get(path, 0)) + 1
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		if mesh != null and not _inside_original(node):
			var label := "%s:%s" % [str(node.get_path()).get_slice("LumoCity", 1), mesh.get_class()]
			if mesh.get_class() in PRIMITIVES:
				q.primitive.append(label)
			elif mesh.get_class() in FLAT_PRIMITIVES:
				q.flaechen_im_bild_pruefen.append(label)
	for c in node.get_children():
		_scan(c, q)


func _inside_original(node: Node) -> bool:
	var n := node
	while n != null:
		if n.name == "Originalmodell":
			return true
		n = n.get_parent()
	return false


func _capture_stations(game) -> void:
	if DisplayServer.get_name() == "headless":
		result.captures.append("übersprungen: headless rendert nicht")
		return
	var curve: Curve3D = game.world.curve
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 1500.0
	game.world.add_child(cam)
	cam.current = true
	var sha := _arg("sha", "unbekannt")
	var frame_ms: Array[int] = []
	for lap in [1]:
		for ev in PLAN.events_for_lap(lap, 1000):
			var at: float = float(ev.at_m)
			var behind := curve.sample_baked(fposmod(at - 22.0, curve.get_baked_length()), true)
			var target := curve.sample_baked(fposmod(at + 8.0, curve.get_baked_length()), true)
			cam.global_position = behind + Vector3(0, 6.5, 0)
			cam.look_at(target + Vector3(0, 2.0, 0), Vector3.UP)
			for f in range(3):
				var t0 := Time.get_ticks_usec()
				await process_frame
				frame_ms.append(Time.get_ticks_usec() - t0)
			var img := root.get_texture().get_image()
			var file := out_dir.path_join("station_%02d_%s_%s.png" % [int(at / 100.0), ev.id, sha.substr(0, 8)])
			img.save_png(file)
			result.captures.append(file.get_file())
	frame_ms.sort()
	result.perf.capture_frame_ms_software = {"p50": _pct(frame_ms, 0.5), "p95": _pct(frame_ms, 0.95), "max": _pct(frame_ms, 1.0),
		"note": "Software-Render (llvmpipe) unter xvfb, freie Kamera an Stationsposition – kein Fahr-, Sicht- oder Gerätebeleg"}
	result.perf.video_mem_mb = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)
	cam.queue_free()


# ---------------------------------------------------------------- Bestehende Strecken (Bot 2): eigene Idee + Qualität
func _track_ideas_quality() -> void:
	var rows: Array = []
	var kinds := {}
	for t in CATALOG.TRACKS:
		var id := str(t.id)
		var game = await _new_game()
		game._start_selected_race({"track": id, "mode": "time_trial", "driver": "fox", "kart": "comet", "difficulty": "gemuetlich"})
		await _frames(3)
		var row := {"track": id, "world": is_instance_valid(game.world)}
		var ideas: Node = game.world.get_node_or_null("TrackIdeas") if is_instance_valid(game.world) else null
		row.ideas = ideas != null
		if ideas:
			var q := {"originalmodelle": 0, "primitive": [], "flaechen_im_bild_pruefen": [], "glb_pfade": {}}
			_scan(ideas, q)
			row.kind = str(ideas.get_meta("track_idea_kind", ""))
			row.primitive = q.primitive.size()
			row.primitive_beispiele = q.primitive.slice(0, 4)
			kinds[row.kind] = int(kinds.get(row.kind, 0)) + 1
			_check(q.primitive.is_empty(), "Strecke %s: Idee ohne primitive Ersatzformen (%d)" % [id, q.primitive.size()])
		_check(row.world, "Strecke %s baut auf" % id)
		_check(row.ideas, "Strecke %s: eigene spielerische Idee vorhanden (TrackIdeas)" % id)
		rows.append(row)
		game.abandoned = true
		game.queue_free()
		await _frames(3)
	var copied: Array = []
	for k in kinds:
		if int(kinds[k]) > 1 and not str(k).is_empty():
			copied.append("%s x%d" % [k, kinds[k]])
	_check(copied.is_empty(), "Strecken: keine kopierten Einheits-Mechaniken (%s)" % [copied])
	result.strecken = {"rows": rows, "kinds": kinds}
	print(MARK, " Strecken ", JSON.stringify(result.strecken))
