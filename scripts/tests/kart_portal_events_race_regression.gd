extends SceneTree
## Real controller drive over three full Portal laps (12 km) with the normal
## powertrain, kickers and steering input only (no position or progress
## writes by the test). Counts every station trigger per lap.
## Lap 1: always the safe middle lane. Lap 2: speed routes at forks.
## Lap 3: expert routes and one deliberate drive into a blocked lane.
const DEFAULT_SEED := 20261208
var SEED := DEFAULT_SEED
var issues: PackedStringArray = []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(test: bool, label: String) -> void:
	checks += 1
	if not test:
		issues.append(label)

func _target(events, lap: int, local: float, deliberate: String) -> float:
	for event in events.plan_for_lap(lap):
		var ahead: float = float(event.at_m) - local
		var reach := 70.0 if str(event.kind) == "hazard" and str(event.id) != deliberate else (260.0 if str(event.kind) == "fork" else 160.0)
		if ahead < -6.0 or ahead > reach:
			continue
		match str(event.kind):
			"fork":
				if lap == 2:
					return -4.6
				if lap == 3 and (event.routes as Array).has("expert"):
					return 4.6
			"hazard":
				if lap == 3 and str(event.id) == deliberate:
					return -4.6 if (int(event.blocked_lanes) & 1) != 0 else 4.6
				return 0.0
			"music":
				return [-4.6, 0.0, 4.6][events._music_target(lap)]
	return 0.0

func _run() -> void:
	if OS.get_environment("PORTAL_SEED").is_valid_int():
		SEED = int(OS.get_environment("PORTAL_SEED"))
	var scene := load("res://scenes/games/kart_island.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	_require(game._is_catalog_track("portal_expedition_qa"), "portal is a regular menu track (since 2026-12-08)")
	_require(game.start_portal_city_qa(SEED), "private portal race entry starts")
	var events = game._portal_events_node()
	if events == null:
		printerr("[PortalEventsRace] events node missing")
		quit(1)
		return
	_require(str(events.descriptor.get("seed", "")) == str(SEED) and events.descriptor.mode == "race", "seed bound to run")
	_require(game.world.action.kickers.size() == 4, "four portal kickers in the real action course")
	var deliberate := ""
	for event in events.plan_for_lap(3):
		if str(event.kind) == "hazard" and int(event.blocked_lanes) in [1, 4] and int(event.at_m) > 1000:
			deliberate = str(event.id)
			break
	_require(deliberate != "", "lap 3 offers a single-lane hazard for the deliberate hit")
	game.auto_gas = true
	var previous_lane: float = game.lane
	var previous_target := 0.0
	var integral := 0.0
	var lap_jumps := [0, 0, 0]
	var was_airborne := false
	var start_ms := Time.get_ticks_msec()
	var frames := 0
	var top := 0.0
	var max_frame_us := 0
	var goal: float = game.track_length * 3.0 + 5.0
	for i in 40000:
		var t0 := Time.get_ticks_usec()
		game._physics_process(1.0 / 60.0)
		max_frame_us = maxi(max_frame_us, Time.get_ticks_usec() - t0)
		frames += 1
		top = maxf(top, game.speed)
		if game.airborne and not was_airborne:
			var lap_now := clampi(int(game.distance / game.track_length), 0, 2)
			lap_jumps[lap_now] += 1
		was_airborne = game.airborne
		if game.distance >= goal:
			break
		var lap := clampi(int(game.distance / game.track_length) + 1, 1, 3)
		var local: float = game.distance - float(lap - 1) * game.track_length
		var target := _target(events, lap, local, deliberate)
		# Damped steering input (the same stick a child uses); no position writes.
		var lane_speed: float = (game.lane - previous_lane) * 60.0
		previous_lane = game.lane
		if target != previous_target:
			integral = 0.0
			previous_target = target
		integral = clampf(integral + (target - game.lane) / 60.0, -5.0, 5.0)
		game.steering = clampf(0.6 * (target - game.lane) - 0.7 * lane_speed + 0.12 * integral, -1.0, 1.0)
	var seconds := float(Time.get_ticks_msec() - start_ms) / 1000.0
	_require(game.distance >= goal, "drove three full laps (%.1f m)" % game.distance)
	var hazards := 0
	for event in events.plan_for_lap(1):
		if int(event.warning_at_m) >= 0:
			hazards += 1
	for lap in [1, 2, 3]:
		var ids: PackedStringArray = events.triggered_ids(lap)
		var unique := {}
		for id in ids:
			unique[id] = true
		_require(ids.size() == 41 and unique.size() == 41, "lap %d: all 40 stations + finish triggered once (%d)" % [lap, ids.size()])
		_require(events.warnings_shown(lap) == hazards, "lap %d: every hazard warned (%d/%d)" % [lap, events.warnings_shown(lap), hazards])
		_require(lap_jumps[lap - 1] >= 4, "lap %d: four real kicker flights (%d)" % [lap, lap_jumps[lap - 1]])
	_require(events.hits(1) == 0 and events.hits(2) == 0, "safe middle lane dodges every hazard in laps 1-2")
	_require(events.hits(3) >= 1, "deliberate blocked-lane drive is detected as a hit")
	var outcomes := {}
	var missed := 0
	var clipped := 0
	for entry in game.portal_event_log:
		var key := "%d:%s" % [int(entry.lap), str(entry.get("outcome", "warning"))]
		outcomes[key] = int(outcomes.get(key, 0)) + 1
		if str(entry.get("outcome", "")) == "missed":
			missed += 1
		if bool(entry.get("clipped", false)):
			clipped += 1
	_require(outcomes.has("2:route:speed") and outcomes.has("3:route:expert"), "alternative routes actually driven")
	_require(outcomes.has("1:jump") and outcomes.has("1:drift") and outcomes.has("1:portal"), "jump, drift and portal outcomes recorded")
	_require(missed == 0, "no boost field missed on the planned line")
	_require(clipped == 0, "planned route lines pass between the route posts (%d clipped)" % clipped)
	_require(game.portal_event_log.size() == events.event_log().size(), "controller log mirrors event log")
	# Run with an isolated XDG_DATA_HOME: user:// is otherwise shared with other runs.
	_require(not FileAccess.file_exists(game.SESSION), "private run did not persist a save")
	print("[PortalEventsRace] seed %d; %.1f m in %d frames (%.1f s wall, max frame %.1f ms); top %.1f m/s" %
		[SEED, game.distance, frames, seconds, max_frame_us / 1000.0, top])
	for lap in [1, 2, 3]:
		print("[PortalEventsRace] lap %d: %d triggers, %d warnings, %d hits, %d jumps" %
			[lap, events.triggered_count(lap), events.warnings_shown(lap), events.hits(lap), lap_jumps[lap - 1]])
	print("[PortalEventsRace] outcomes ", outcomes)
	var lines := PackedStringArray()
	for entry in game.portal_event_log:
		lines.append("%d|%s|%s|%s|%d|%.1f|%.2f" % [int(entry.lap), str(entry.id), str(entry.kind), str(entry.get("outcome", "warning")), int(entry.at_m), float(entry.global_m), float(entry.get("lateral", 0.0))])
	var out := OS.get_environment("PORTAL_EVENT_LOG")
	if out != "":
		var file := FileAccess.open(out, FileAccess.WRITE)
		if file != null:
			file.store_string("\n".join(lines) + "\n")
	print("[PortalEventsRace] %d checks, %d failures" % [checks, issues.size()])
	for issue in issues:
		printerr(issue)
	game.abandoned = true
	game.queue_free()
	await process_frame
	await create_timer(0.12).timeout
	quit(1 if not issues.is_empty() else 0)
