extends SceneTree
## Authoring contract. This is a source/geometry check, not a played lap or a device test.
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const ENVIRONMENT = preload("res://scripts/games/kart_reference_environment.gd")
const CATALOG_QUALITY = preload("res://scripts/games/kart_catalog_quality.gd")
var failures: int = 0
var checks: int = 0
var report: Dictionary = {"status": "source_geometry_contract", "played_lap": false,
	"device_test": false, "courses": [], "clearance": []}


func _initialize() -> void:
	_check(CATALOG_QUALITY.PROFILES.size() == 18, "catalog: eighteen individually authored art profiles")
	var themes: Dictionary = {}
	for id: String in CATALOG_QUALITY.PROFILES:
		var profile: Dictionary = CATALOG_QUALITY.PROFILES[id]
		_check(not themes.has(str(profile.theme)), id + ": own landmark language")
		_check(profile.sites.size() >= 3, id + ": orientation landmarks across the lap")
		themes[str(profile.theme)] = true
	for id: String in COURSES.IDS:
		var data: Dictionary = COURSES.plan(id)
		var curve: Curve3D = COURSES.make_curve(id)
		var length: float = curve.get_baked_length()
		_check(length > 1000.0, id + ": real continuous course length")
		_check(curve.get_point_position(0).distance_to(curve.get_point_position(curve.point_count - 1)) < 0.01,
			id + ": closed centerline")
		var start_forward: Vector3 = (curve.sample_baked(1.0, true) - curve.sample_baked(0.0, true)).normalized()
		var end_forward: Vector3 = (curve.sample_baked(length, true) - curve.sample_baked(length - 1.0, true)).normalized()
		_check(start_forward.dot(end_forward) > 0.995, id + ": smooth start/finish tangent")
		var previous: float = 0.0
		for section in data.sections:
			_check(absf(float(section.start) - previous) < 0.01, id + ": connected section " + str(section.id))
			_check(float(section.end) > float(section.start), id + ": positive section span " + str(section.id))
			previous = float(section.end)
		_check(absf(previous - length) < 0.01, id + ": sections cover full lap")
		for i in range(ceili(length / 10.0)):
			var d: float = float(i) * 10.0
			_check(COURSES.width_at(id, d) >= 13.9, id + ": driving width at %.0f m" % d)
		_road_clearance(id, data, curve)
		var jump: Dictionary = data.precision_jump
		_check(float(jump.gap_end) > float(jump.take_off) + 20.0, id + ": open jump gap")
		_check(float(jump.landing_max) > float(jump.landing_min) + 20.0, id + ": readable landing zone")
		_check(float(jump.rival_speed) > 15.0, id + ": nonzero computed rival launch speed")
		_check(bool(jump.spatial_jump), id + ": full spatial jump path enabled")
		if id == "tiefenrausch":
			var loop: Dictionary = data.loop
			var basis_start: Vector3 = curve.sample_baked(float(loop.start) + 5.0, true) - curve.sample_baked(float(loop.start), true)
			var basis_end: Vector3 = curve.sample_baked(float(loop.start) + float(loop.route_advance), true) - curve.sample_baked(float(loop.start) + float(loop.route_advance) - 5.0, true)
			_check(basis_start.normalized().dot(basis_end.normalized()) > 0.999, "mine: straight loop corridor")
			_check(float(data.speed_zone.runout_end) - float(data.speed_zone.runout_start) >= 699.0, "mine: 700m runout")
			_check(float(data.speed_zone.full_end) - float(data.speed_zone.full_start) > 500.0, "mine: sustained 5x window")
			var ends: Array = data.segment_ends
			var mid: float = (float(ends[3]) + float(ends[4])) * 0.5
			var upper: Vector3 = curve.sample_baked(float(ends[3]) + 80.0, true)
			var lower: Vector3 = curve.sample_baked(mid + 80.0, true)
			_check(upper.y - lower.y > 40.0, "mine: separated spiral decks")
		print("REFERENCE_COURSE_DATA ", JSON.stringify({"id": id, "length": length,
			"segment_ends": data.segment_ends, "water_window": data.water_window,
			"shark_bay": data.shark_bay, "precision_jump": data.precision_jump,
			"speed_zone": data.speed_zone, "loop": data.loop}))
		var exported: Dictionary = data.duplicate(true)
		exported.erase("curve")
		report.courses.append(exported)
	print("REFERENCE_COURSE_CONTRACT checks=%d failures=%d" % [checks, failures])
	report.engine = Engine.get_version_info()
	report.checks = checks
	report.failures = failures
	report.date_utc = Time.get_datetime_string_from_system(true)
	report.catalog_profiles = CATALOG_QUALITY.PROFILES.keys()
	var output := FileAccess.open("res://docs/quality_refresh/evidence/course_contract.json", FileAccess.WRITE)
	if output != null:
		output.store_string(JSON.stringify(report, "\t"))
	quit(0 if failures == 0 else 1)


func _road_clearance(id: String, data: Dictionary, curve: Curve3D) -> void:
	var length: float = curve.get_baked_length()
	var samples: Array[Vector3] = []
	var metres: Array[float] = []
	for i in range(ceili(length / 6.0)):
		var d: float = i * 6.0
		var loop: Dictionary = data.loop
		if not loop.is_empty() and d > float(loop.start) and d < float(loop.start) + float(loop.route_advance):
			continue
		samples.append(curve.sample_baked(d, true))
		metres.append(d)
	var nearest: float = INF
	var nearest_pair := Vector2.ZERO
	for i in range(samples.size()):
		for j in range(i + 1, samples.size()):
			var separated: float = minf(metres[j] - metres[i], length - metres[j] + metres[i])
			if separated < 64.0 or absf(samples[i].y - samples[j].y) >= 8.0:
				continue
			var gap: float = Vector2(samples[i].x - samples[j].x, samples[i].z - samples[j].z).length()
			var required: float = (COURSES.width_at(id, metres[i]) + COURSES.width_at(id, metres[j])) * 0.5 + 2.0
			if gap - required < nearest:
				nearest = gap - required
				nearest_pair = Vector2(metres[i], metres[j])
	_check(nearest >= 0.0, id + ": nonadjacent road clearance %.2fm at %s" % [nearest, nearest_pair])
	print("REFERENCE_CLEARANCE ", id, " margin=", nearest, " pair=", nearest_pair)
	report.clearance.append({"id": id, "step_m": 6.0, "vertical_filter_m": 8.0,
		"excluded_nearby_route_m": 64.0, "minimum_margin_m": nearest,
		"pair_m": [nearest_pair.x, nearest_pair.y], "loop_geometry_included": false})


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)
