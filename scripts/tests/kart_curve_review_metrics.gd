extends RefCounted
## Curvature at a stable road scale, plus an independent bound on local ripples.
## Raw 2m results remain reported; they are not silently substituted.
static func measure(curve: Curve3D, begin: float, end: float) -> Dictionary:
	var minimum_raw: float = INF
	var minimum_radius: float = INF
	var maximum_deviation: float = 0.0
	var minimum_at: float = 0.0
	var deviation_at: float = 0.0
	for index in range(ceili(begin / 2.0), floori((end - 21.0) / 2.0)):
		var d: float = index * 2.0
		var p0: Vector3 = curve.sample_baked(d, true)
		var p2: Vector3 = curve.sample_baked(d + 2.0, true)
		var p4: Vector3 = curve.sample_baked(d + 4.0, true)
		var p8: Vector3 = curve.sample_baked(d + 8.0, true)
		var p16: Vector3 = curve.sample_baked(d + 16.0, true)
		var a := Vector2(p2.x-p0.x, p2.z-p0.z)
		var b := Vector2(p4.x-p2.x, p4.z-p2.z)
		var angle: float = absf(a.normalized().angle_to(b.normalized()))
		if angle > 0.000001:
			minimum_raw = minf(minimum_raw, 2.0 / angle)
		var first := Vector2(p8.x-p0.x, p8.z-p0.z)
		var second := Vector2(p16.x-p8.x, p16.z-p8.z)
		angle = absf(first.normalized().angle_to(second.normalized()))
		if angle > 0.000001:
			var radius: float = (first.length()+second.length()) * 0.5 / angle
			if radius < minimum_radius:
				minimum_radius = radius
				minimum_at = d
		# Compare short samples with the local quadratic through the actual
		# 0/8/16m points. A small tight wiggle cannot hide in the longer radius.
		for offset: float in [2.0, 4.0, 6.0, 10.0, 12.0, 14.0]:
			var u: float = offset / 8.0
			var expected: Vector2 = first * (-u * (u-2.0)) + (first+second) * (0.5*u*(u-1.0))
			var actual: Vector3 = curve.sample_baked(d + offset, true) - p0
			var deviation: float = Vector2(actual.x, actual.z).distance_to(expected)
			if deviation > maximum_deviation:
				maximum_deviation = deviation
				deviation_at = d + offset
	return {"radius_span_m":8.0, "minimum_radius_m":minimum_radius, "minimum_at_m":minimum_at,
		"raw_2m_minimum_radius_m":minimum_raw, "maximum_local_deviation_m":maximum_deviation,
		"maximum_deviation_at_m":deviation_at, "local_deviation_reference":"quadratic through actual 0/8/16m road samples"}
