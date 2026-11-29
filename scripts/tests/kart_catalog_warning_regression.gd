extends SceneTree
## Actual World builds: warnings must be on grounded road, and supplemental
## features must preserve authored warning, execution and recovery corridors.
## This is an integrated layout check; no lap or visual acceptance is implied.
const WORLD = preload("res://scripts/games/kart_world.gd")
const QUALITY = preload("res://scripts/games/kart_catalog_quality.gd")
const PIECES = preload("res://scripts/games/track_pieces/kart_track_pieces.gd")
const SURFACES = preload("res://scripts/games/kart_road_surfaces.gd")
var checks: int = 0
var failures: Array[String] = []
var output: String = "/tmp/lumo-catalog-warnings.json"
var selected: Array[String] = []


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			output = argument.trim_prefix("--report=")
		elif argument.begins_with("--tracks="):
			for id: String in argument.trim_prefix("--tracks=").split(",", false):
				selected.append(id)
	if selected.is_empty():
		for id: String in QUALITY.PROFILES:
			selected.append(id)
	call_deferred("_run")


func _run() -> void:
	var report: Dictionary = {"status": "ACTUAL_WORLD_WARNING_LAYOUT_NOT_A_DRIVE", "played_lap": false,
		"visual_acceptance": false, "device_measurement": false, "tracks": []}
	for id: String in selected:
		var world := WORLD.new()
		root.add_child(world)
		await world.build(true, id, true, false)
		var thrills: Array = world.THRILLS.of(world)
		var spectacles: Array = world.SPECTACLE.of(world).get("actions", [])
		var pieces: Array = PIECES.pieces_of(world)
		var signs: Array = []
		for piece: Dictionary in pieces:
			var warning: float = float(piece.start) - PIECES.warning_lead_m(piece)
			signs.append({"type": piece.type, "warning_m": warning, "start_m": piece.start})
			_grounded_warning(world, warning, str(piece.type))
			if str(piece.type) == "narrow":
				var middle: float = (float(piece.start) + float(piece.end)) * 0.5
				_check(world.wall_lateral_at(middle) <= float(piece.params.open_width) * 0.5 + 0.001,
					id + ": planned bottleneck has real narrowed contact")
		for entry: Dictionary in spectacles:
			var warning: float = float(entry.start) - float(entry.lead_m)
			if str(entry.kind) in ["crest", "narrow"]:
				_check(float(entry.lead_m) >= 88.0, id + ": supplemental hazard gives 1.6 seconds at 55m/s")
				_grounded_warning(world, warning, "spectacle_" + str(entry.kind))
			for authored: Dictionary in thrills:
				var first: float = minf(float(authored.start), float(authored.get("sign_at", authored.start)))
				var last: float = float(authored.end) + 14.0
				_check(float(entry.end) <= first or warning >= last,
					id + ": supplemental feature preserves " + str(authored.get("id", "authored")) + " warning/execution/recovery")
		if id == "jungle_emerald_3600":
			var ids: Array[String] = []
			for authored: Dictionary in thrills:
				if str(authored.kind) == "crest":
					ids.append(str(authored.id))
			for kept: String in ["startwurzel", "flussbuckel", "wurzelkuppe", "lianenkuppe", "tempelkuppe", "ruinenbuckel", "kronenflug", "zielwurzel"]:
				_check(ids.has(kept), "Dschungelherz keeps its authored " + kept)
		if id == "winter_sprint":
			_check(world.jump.is_empty(), "winter replaces the generic template gap")
			_check(world.get_node_or_null("HazardZone_ice_940") != null, "winter ice has actual visible geometry")
			_check(is_equal_approx(SURFACES.get_surface_grip(world, 960.0, -2.65, -1), 0.18), "winter ice affects player contact")
			_check(is_equal_approx(SURFACES.get_surface_grip(world, 960.0, -2.65, 3), 0.18), "winter ice affects rival contact equally")
			_check(SURFACES.get_surface_grip(world, 960.0, 2.5, -1) == 1.0, "winter keeps its dry escape lane")
			var retained: Array[String] = []
			for authored: Dictionary in thrills:
				retained.append(str(authored.id))
			for kept: String in ["schneebuckel", "lawinenkuppe", "gletscherspalte", "schneewechte"]:
				_check(retained.has(kept), "winter keeps the theme-specific " + kept)
			_check(world.PASSAGES.of(world).size() == 1, "winter keeps its glacier bridge")
		report.tracks.append({"id": id, "length_m": world.length, "spectacle_actions": spectacles,
			"warning_signs": signs, "pieces": pieces, "jump": world.jump,
			"authored_thrills": thrills, "action": world.action})
		print("CATALOG_WARNING_TRACK ", id, " supplemental=", spectacles.size(), " pieces=", pieces.size())
		world.queue_free()
		await process_frame
	report.engine = Engine.get_version_info().string
	report.checks = checks
	report.failures = failures
	report.passed = failures.is_empty()
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
	else:
		failures.append("Unable to save report")
	print("CATALOG_WARNING_REGRESSION checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func _grounded_warning(world, distance: float, kind: String) -> void:
	var id: String = str(world.track_id)
	_check(not world.in_gap(distance), id + ": " + kind + " warning is outside every physical gap")
	_check(world.ramp_height(distance) < 0.02, id + ": " + kind + " warning is outside ramp contact")
	for kicker: Dictionary in world.action.get("kickers", []):
		var end: float = float(kicker.get("landing_road_end", float(kicker.take_off) + 75.0))
		_check(distance <= float(kicker.start) or distance >= end,
			id + ": " + kind + " warning is outside an existing launch/landing corridor")


func _check(condition: bool, text: String) -> void:
	checks += 1
	if not condition:
		failures.append(text)
		printerr("[CatalogWarning] FAIL: ", text)

