extends SceneTree
## Geometry guard for the shorter r3 return. This does not claim a played lap.
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const WORLD = preload("res://scripts/games/kart_world.gd")
const LOOP = preload("res://scripts/games/kart_physical_loop.gd")
const METRICS = preload("res://scripts/tests/kart_curve_review_metrics.gd")
const BASELINE = "res://docs/quality_refresh/evidence/mine_r2_geometry_baseline.json"
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	var data: Dictionary = COURSES.plan("tiefenrausch")
	var curve: Curve3D = data.curve
	var ends: Array = data.segment_ends
	var world := WORLD.new()
	world.track_id = "tiefenrausch"
	world.curve = curve
	world.length = float(data.length)
	world.definition = COURSES.definition("tiefenrausch")
	var before: Variant = JSON.parse_string(FileAccess.get_file_as_string(BASELINE))
	_check(before is Dictionary and before.has("points"), "Readable original r2 geometry provenance")
	var largest_baseline_error: float = 0.0
	if before is Dictionary:
		for sample: Dictionary in before.get("points", []):
			var xyz: Array = sample.xyz
			var expected := Vector3(float(xyz[0]), float(xyz[1]), float(xyz[2]))
			largest_baseline_error = maxf(largest_baseline_error,
				curve.sample_baked(float(sample.metres)).distance_to(expected))
		_check(before.get("points", []).size() >= 57, "Original entry through loop has sufficient independent baseline samples")
	_check(largest_baseline_error < 0.002, "Entry, spiral, precision and x5/loop corridor retain original geometry")
	_check(str(data.revision) == "20261129-r3", "Changed return receives its own record revision")
	_check(float(data.length) < 5400.0 and float(data.length) > 5100.0, "Shortened authored road length")
	_check(curve.sample_baked(0.0).distance_to(curve.sample_baked(float(data.length))) < 0.001, "Connected start/finish")
	var runout: Dictionary = {}
	var homeward: Dictionary = {}
	for section: Dictionary in data.sections:
		if str(section.id) == "runout":
			runout = section
		elif str(section.id) == "return":
			homeward = section
	_check(not runout.is_empty() and not homeward.is_empty(), "Both revised sections exist")
	if runout.is_empty() or homeward.is_empty():
		world.free()
		_finish({})
		return
	var runout_metres: float = float(runout.end) - float(runout.start)
	var return_metres: float = float(homeward.end) - float(homeward.start)
	_check(runout_metres >= 1000.0, "Braking distance is preserved and increased")
	_check(return_metres < 950.0 and return_metres > 700.0, "Return removes the former 2098m empty detour")
	var steepest: float = 0.0
	var runout_radius: float = INF
	for index in range(ceili(float(ends[7]) / 2.0), floori(float(data.length) / 2.0) - 2):
		var d: float = index * 2.0
		var a: Vector3 = curve.sample_baked(d, true)
		var b: Vector3 = curve.sample_baked(d + 2.0, true)
		var c: Vector3 = curve.sample_baked(d + 4.0, true)
		var first: Vector2 = Vector2(b.x - a.x, b.z - a.z).normalized()
		var second: Vector2 = Vector2(c.x - b.x, c.z - b.z).normalized()
		steepest = maxf(steepest, absf(b.y - a.y) / maxf(Vector2(b.x - a.x, b.z - a.z).length(), 0.0001))
		if d < float(runout.end) - 5.0:
			var yaw: float = absf(first.angle_to(second))
			if yaw > 0.000001:
				runout_radius = minf(runout_radius, 2.0 / yaw)
	_check(steepest <= 0.18, "No new return gradient exceeds eighteen percent")
	# The original 2m Float32/cubic sample gave a false minimum near400m.
	# Independent 4/8/16m sampling converged to450m; a separate short-sample
	# displacement bound prevents a genuine tight wiggle from being averaged away.
	var stable_metrics: Dictionary = METRICS.measure(curve, float(runout.start), float(runout.end))
	_check(float(stable_metrics.minimum_radius_m) >= 410.0, "Wide braking bend keeps the x5-compatible radius")
	_check(float(stable_metrics.maximum_local_deviation_m) <= 0.01, "No hidden local ripple exceeds one centimetre")
	for index in range(31):
		_check(absf(curve.sample_baked(float(ends[7]) + index * 2.0, true).y + 78.0) < 0.002,
			"Loop exit remains level through its 60m contact corridor")
	# Use the actual World frame and physical-loop solver, not the flattened
	# route map. The normal route under the loop is deliberately removed.
	var loop_points: PackedVector3Array = PackedVector3Array()
	for index in range(257):
		loop_points.append(LOOP.point(world, data.loop, float(index) / 256.0))
	var smallest_margin: float = INF
	var nearest_road_m: float = 0.0
	var nearest_loop_u: float = 0.0
	for index in range(ceili((float(ends[7]) + 64.0) / 6.0), floori(float(data.length) / 6.0)):
		var d: float = index * 6.0
		var p: Vector3 = world.position_at(d)
		for loop_index in range(loop_points.size()):
			var q: Vector3 = loop_points[loop_index]
			if absf(p.y - q.y) >= 12.0:
				continue
			var required: float = COURSES.width_at("tiefenrausch", d) * 0.5 + LOOP.half_width_of(data.loop) + 6.0
			var margin: float = Vector2(p.x - q.x, p.z - q.z).length() - required
			if margin < smallest_margin:
				smallest_margin = margin
				nearest_road_m = d
				nearest_loop_u = float(loop_index) / 256.0
	_check(smallest_margin > 0.0, "New braking/return road keeps conservative clearance from the actual 3D loop")
	var facts: Dictionary = {"length_m": data.length, "runout_m": runout_metres,
		"return_m": return_metres, "maximum_return_grade": steepest,
		"minimum_runout_radius_m": stable_metrics.minimum_radius_m, "raw_2m_minimum_runout_radius_m": runout_radius,
		"stable_curvature_measurement": stable_metrics, "baseline_maximum_error_m": largest_baseline_error,
		"loop_clearance_margin_m": smallest_margin, "nearest_road_m": nearest_road_m,
		"nearest_loop_u": nearest_loop_u, "road_sample_step_m": 6.0, "loop_sample_intervals": 256,
		"loop_clearance_extra_margin_m": 6.0, "vertical_separation_filter_m": 12.0}
	world.free()
	_finish(facts)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		print("[MineRhythm] CHECK_FAIL: " + message)


func _finish(facts: Dictionary) -> void:
	var report: Dictionary = {"engine": Engine.get_version_info().string,
		"scope": "Authored geometry and actual World/PhysicalLoop path; no played lap, render or device timing",
		"checks": checks, "failures": failures, "passed": failures.is_empty(), "geometry": facts}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			var path: String = argument.trim_prefix("--report=")
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file == null:
				_check(false, "Geometry evidence can be saved")
			else:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	print("[MineRhythm] %s %d checks %s" % ["PASS" if failures.is_empty() else "FAIL", checks, JSON.stringify(facts)])
	quit(0 if failures.is_empty() else 1)
