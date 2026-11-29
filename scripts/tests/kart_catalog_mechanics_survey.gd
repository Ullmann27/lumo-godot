extends SceneTree
## Reads the actual integrated course plans. Counts and empty event intervals
## do not measure enjoyment and do not constitute a played-lap acceptance.
const WORLD = preload("res://scripts/games/kart_world.gd")
const QUALITY = preload("res://scripts/games/kart_catalog_quality.gd")
const SURFACES = preload("res://scripts/games/kart_road_surfaces.gd")
var output: String = ""
var selected: Array[String] = []
var failed: bool = false


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--tracks="):
			for id: String in argument.trim_prefix("--tracks=").split(",", false):
				selected.append(id)
		elif argument.begins_with("--report="):
			output = argument.trim_prefix("--report=")
	if selected.is_empty():
		for id: String in QUALITY.PROFILES:
			selected.append(id)
	call_deferred("_run")


func _run() -> void:
	var report: Dictionary = {"status": "INTEGRATED_PLANS_ONLY_NOT_A_DRIVE", "accepted": false,
		"engine": Engine.get_version_info().string, "played_lap": false,
		"visual_acceptance": false, "tracks": []}
	for id: String in selected:
		var world := WORLD.new()
		root.add_child(world)
		await world.build(true, id, true, false)
		var data: Dictionary = _read(world)
		report.tracks.append(data)
		print("CATALOG_MECHANICS_TRACK ", JSON.stringify({"id": id, "length_m": data.length_m,
			"counts": data.counts, "surface": data.surface_review}))
		world.queue_free()
		await process_frame
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output.get_base_dir())
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "\t") + "\n")
		else:
			failed = true
	print("CATALOG_MECHANICS_SURVEY_RECORDED ", report.tracks.size())
	quit(1 if failed else 0)


func _read(world) -> Dictionary:
	var action: Dictionary = world.action.duplicate(true)
	var passages: Array = world.PASSAGES.of(world)
	var thrills: Array = world.THRILLS.of(world)
	var spectacle: Dictionary = world.SPECTACLE.of(world)
	var pieces: Array = world.TRACK_PIECES.pieces_of(world)
	var data: Dictionary = {"id": world.track_id, "name": world.track_name,
		"length_m": world.length, "action": action, "passages": passages,
		"thrills": thrills, "spectacle_actions": spectacle.get("actions", []),
		"track_pieces": pieces, "adventure_tunnel": world.adventure_tunnel,
		"production_tunnel": world.production_tunnel_layout,
		"surface_review": {}, "jump": world.jump.duplicate(true), "loop": {}}
	for key: String in ["start", "radius", "lane", "mandatory", "route_advance"]:
		if world.loop_layout.has(key):
			data.loop[key] = world.loop_layout[key]
	data.counts = {"passages": passages.size(), "thrills": thrills.size(),
		"spectacle": spectacle.get("actions", []).size(), "pieces": pieces.size()}
	for key: String in ["kickers", "pads", "gates", "dives", "edges", "trials"]:
		data.counts[key] = action.get(key, []).size()
	data.unoccupied_event_intervals = _unoccupied(world, action, passages, thrills, pieces)
	if str(world.track_id) == "winter_sprint":
		var worst_grade: float = 0.0
		var worst_turn: float = 0.0
		for distance in range(820, 1001, 2):
			var a: Vector3 = world.position_at(float(distance))
			var b: Vector3 = world.position_at(float(distance + 2))
			var movement: Vector3 = b - a
			worst_grade = maxf(worst_grade, absf(movement.y) / maxf(Vector2(movement.x, movement.z).length(), 0.001))
			worst_turn = maxf(worst_turn, rad_to_deg(world.forward(float(distance)).angle_to(world.forward(float(distance + 10)))))
		data.surface_review = {"authored_markers": SURFACES.authored_markers(world),
			"ice_grip": SURFACES.get_surface_grip(world, 960.0, -2.65),
			"dry_grip": SURFACES.get_surface_grip(world, 960.0, 2.5),
			"warning_and_ice_max_grade": worst_grade, "max_turn_degrees_per_10m": worst_turn,
			"ice_mesh_present": world.get_node_or_null("HazardZone_ice_940") != null}
	return data


func _unoccupied(world, action: Dictionary, passages: Array, thrills: Array, pieces: Array) -> Array:
	var busy: Array[Vector2] = [Vector2(0.0, 80.0), Vector2(float(world.length) - 50.0, float(world.length))]
	for key: String in ["pads", "dives", "edges", "trials"]:
		for item: Dictionary in action.get(key, []):
			busy.append(Vector2(float(item.start) - 12.0, float(item.end) + 12.0))
	for kicker: Dictionary in action.get("kickers", []):
		busy.append(Vector2(float(kicker.start) - 35.0,
			float(kicker.get("landing_road_end", float(kicker.take_off) + 35.0)) + 20.0))
	for gate: Dictionary in action.get("gates", []):
		busy.append(Vector2(float(gate.distance) - 15.0, float(gate.distance) + 15.0))
	# Bank/leap entries can change the road without appearing in action.kickers.
	for entries: Array in [passages, thrills, pieces]:
		for item: Dictionary in entries:
			var first: float = float(item.get("zone_start", item.get("start", 0.0)))
			var last: float = float(item.get("zone_end", item.get("end", first)))
			busy.append(Vector2(first - 35.0, last + 30.0))
	if not world.adventure_tunnel.is_empty():
		busy.append(Vector2(float(world.adventure_tunnel.start) - 35.0, float(world.adventure_tunnel.end) + 30.0))
	if not world.loop_layout.is_empty():
		var first: float = float(world.loop_layout.start)
		busy.append(Vector2(first - 35.0, first + float(world.loop_layout.get("route_advance", 70.0)) + 35.0))
	busy.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var result: Array = []
	var cursor: float = 0.0
	for interval: Vector2 in busy:
		if interval.x - cursor >= 60.0:
			result.append({"start": cursor, "end": interval.x, "length_m": interval.x - cursor,
				"constant_30mps_seconds": (interval.x - cursor) / 30.0,
				"note": "May contain meaningful curves; assess while driving."})
		cursor = maxf(cursor, interval.y)
	return result
