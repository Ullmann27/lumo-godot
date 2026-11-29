extends SceneTree
## Diagnostic only: reports the actual Godot-baked r3 road at multiple scales.
## It neither relaxes the contract nor changes the course or controller.
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const METRICS = preload("res://scripts/tests/kart_curve_review_metrics.gd")
func _initialize() -> void:
	var data: Dictionary = COURSES.plan("tiefenrausch")
	var curve: Curve3D = data.curve
	var begin: float = float(data.segment_ends[7])
	var end: float = float(data.segment_ends[8])
	var rows: Array[Dictionary] = []
	for cubic: bool in [false, true]:
		for span: float in [2.0, 4.0, 8.0, 16.0]:
			var worst: Array[Dictionary] = []
			for index in range(ceili(begin / 2.0), floori((end - span * 2.0 - 5.0) / 2.0)):
				var d: float = index * 2.0
				var a: Vector3 = curve.sample_baked(d, cubic)
				var b: Vector3 = curve.sample_baked(d + span, cubic)
				var c: Vector3 = curve.sample_baked(d + span * 2.0, cubic)
				var ab := Vector2(b.x - a.x, b.z - a.z)
				var bc := Vector2(c.x - b.x, c.z - b.z)
				var yaw: float = absf(ab.normalized().angle_to(bc.normalized()))
				if yaw < 0.000001:
					continue
				var radius: float = span / yaw
				var row: Dictionary = {"metres":d,"radius_m":radius,
					"horizontal_chord_radius_m":(ab.length()+bc.length())*0.5/yaw,
					"turn_radians":yaw,"a":[a.x,a.y,a.z],"b":[b.x,b.y,b.z],"c":[c.x,c.y,c.z]}
				worst.append(row)
			worst.sort_custom(func(a, b): return float(a.radius_m) < float(b.radius_m))
			rows.append({"cubic":cubic,"span_m":span,"minimum_samples":worst.slice(0,5)})
	var report: Dictionary = {"engine":Engine.get_version_info(),"revision":data.revision,
		"scope":"actual Curve3D diagnostic; no driving or gate relaxation",
		"start":begin,"end":end,"length":data.length,"rows":rows,"stable_metrics":METRICS.measure(curve,begin,end)}
	print("MINE_RHYTHM_CURVATURE " + JSON.stringify(report))
	quit()
