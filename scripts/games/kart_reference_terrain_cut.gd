extends RefCounted
## Subtract the existing mine-tunnel interior from a decorative heightfield.
## The production caller supplies World.frame. Polygon clipping preserves real
## openings; it never hides a complete terrain tile or changes tunnel collision.
const BUCKET: float = 96.0
const EPSILON: float = 0.00001


static func prepare(data: Dictionary, frame_sampler: Callable = Callable()) -> Dictionary:
	var result: Dictionary = {"prisms": [], "buckets": {},
		"frame_source": "world.frame" if frame_sampler.is_valid() else "curve_component_probe"}
	var curve: Curve3D = data.curve
	var length: float = float(data.length)
	for zone: Dictionary in data.tunnels:
		var start: float = float(zone.start)
		var end: float = float(zone.end)
		var count: int = maxi(2, ceili((end - start) / 7.0))
		for index in range(count):
			var da: float = lerpf(start, end, float(index) / float(count))
			var db: float = lerpf(start, end, float(index + 1) / float(count))
			var d: float = (da + db) * 0.5
			var a: Vector3 = curve.sample_baked(fposmod(da, length), true)
			var b: Vector3 = curve.sample_baked(fposmod(db, length), true)
			var origin: Vector3 = (a + b) * 0.5
			var basis: Basis
			if frame_sampler.is_valid():
				basis = frame_sampler.call(d)
			else:
				var forward: Vector3 = (b - a).normalized()
				var right: Vector3 = forward.cross(Vector3.UP).normalized()
				basis = Basis(right, right.cross(forward).normalized(), -forward)
			var half: float = _width(data, d) * 0.5 + 2.85
			var height: float = float(zone.height) + 0.35
			var along: float = a.distance_to(b) * 0.5 + 0.75
			var planes: Array[Plane] = []
			for arc in range(12):
				var angle: float = PI * (float(arc) + 0.5) / 12.0
				var local := Vector3(cos(angle) / half, sin(angle) / height, 0.0)
				var size: float = local.length()
				var normal: Vector3 = basis * (local / size)
				planes.append(Plane(normal, normal.dot(origin) + cos(PI / 24.0) / size))
			planes.append(Plane(-basis.y, (-basis.y).dot(origin) + 0.8))
			planes.append(Plane(basis.z, basis.z.dot(origin) + along))
			planes.append(Plane(-basis.z, (-basis.z).dot(origin) + along))
			var low := Vector3(INF, INF, INF)
			var high := Vector3(-INF, -INF, -INF)
			for x: float in [-half, half]:
				for y: float in [-0.8, height]:
					for z: float in [-along, along]:
						var corner: Vector3 = origin + basis * Vector3(x, y, z)
						low = low.min(corner)
						high = high.max(corner)
			var prism: Dictionary = {"planes": planes, "low": low, "high": high,
				"zone": str(zone.kind), "start": da, "end": db}
			var prism_index: int = result.prisms.size()
			result.prisms.append(prism)
			for z in range(floori(low.z / BUCKET), floori(high.z / BUCKET) + 1):
				for x in range(floori(low.x / BUCKET), floori(high.x / BUCKET) + 1):
					var key := Vector2i(x, z)
					if not result.buckets.has(key):
						result.buckets[key] = []
					result.buckets[key].append(prism_index)
	return result


static func _width(data: Dictionary, distance: float) -> float:
	var keys: Array = data.width_keys
	for index in range(1, keys.size()):
		var a: Array = keys[index - 1]
		var b: Array = keys[index]
		if distance <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), smoothstep(float(a[0]), float(b[0]), distance))
	return float(keys[keys.size() - 1][1])


static func candidates(cuts: Dictionary, low: Vector3, high: Vector3) -> Array[int]:
	var result: Array[int] = []
	for z in range(floori(low.z / BUCKET), floori(high.z / BUCKET) + 1):
		for x in range(floori(low.x / BUCKET), floori(high.x / BUCKET) + 1):
			for index: int in cuts.buckets.get(Vector2i(x, z), []):
				if index in result:
					continue
				var prism: Dictionary = cuts.prisms[index]
				var p_low: Vector3 = prism.low
				var p_high: Vector3 = prism.high
				if high.x < p_low.x or low.x > p_high.x or high.y < p_low.y or low.y > p_high.y or high.z < p_low.z or low.z > p_high.z:
					continue
				result.append(index)
	return result


static func contains(cuts: Dictionary, point: Vector3, margin: float = 0.0) -> bool:
	for index: int in candidates(cuts, point, point):
		var inside: bool = true
		for plane: Plane in cuts.prisms[index].planes:
			if plane.distance_to(point) > -margin:
				inside = false
				break
		if inside:
			return true
	return false


static func _split(polygon: Array, plane: Plane) -> Dictionary:
	var inside: Array = []
	var outside: Array = []
	if polygon.is_empty():
		return {"inside": inside, "outside": outside}
	var previous: Dictionary = polygon[polygon.size() - 1]
	var previous_distance: float = plane.distance_to(previous.p)
	var previous_inside: bool = previous_distance <= EPSILON
	for current: Dictionary in polygon:
		var distance: float = plane.distance_to(current.p)
		var current_inside: bool = distance <= EPSILON
		if current_inside != previous_inside:
			var t: float = clampf(previous_distance / (previous_distance - distance), 0.0, 1.0)
			var intersection: Dictionary = {
				"p": (previous.p as Vector3).lerp(current.p, t),
				"n": (previous.n as Vector3).lerp(current.n, t).normalized()}
			inside.append(intersection)
			outside.append(intersection)
		if current_inside:
			inside.append(current)
		else:
			outside.append(current)
		previous = current
		previous_distance = distance
		previous_inside = current_inside
	return {"inside": inside, "outside": outside}


static func subtract(polygon: Array, prism: Dictionary) -> Array:
	var result: Array = []
	var inside: Array = polygon
	for plane: Plane in prism.planes:
		if inside.size() < 3:
			break
		var parts: Dictionary = _split(inside, plane)
		if parts.outside.size() >= 3:
			result.append(parts.outside)
		inside = parts.inside
	# The final inside polygon belongs to the existing tunnel's enclosed
	# space and is the sole discarded piece. Every outside part is retained.
	return result


static func cut_triangle(cuts: Dictionary, vertices: Array) -> Array:
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for vertex: Dictionary in vertices:
		var point: Vector3 = vertex.p
		low = low.min(point)
		high = high.max(point)
	var polygons: Array = [vertices]
	for index: int in candidates(cuts, low, high):
		var next: Array = []
		for polygon: Array in polygons:
			next.append_array(subtract(polygon, cuts.prisms[index]))
		polygons = next
		if polygons.is_empty():
			break
	return polygons
