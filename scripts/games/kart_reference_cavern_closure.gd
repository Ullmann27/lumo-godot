extends RefCounted
## Close the authored mine mantle with real rock surfaces. Every cut is a
## three-dimensional volume sampled from the same World route and road frame.
## The returned triangles are appended to the existing render/collision mesh.
const CUT = preload("res://scripts/games/kart_reference_terrain_cut.gd")
const ROAD_STEP: float = 7.0
const ROAD_SIDE_MARGIN: float = 6.0
const CORRIDOR_BELOW: float = 8.0
const CORRIDOR_ABOVE: float = 34.0
const REVISION: String = "20261129-mine-enclosure1"


static func append_ends(tool: SurfaceTool, world, begin: float, end: float,
		half: float, height: float, envelope: Dictionary, vertex: Callable) -> Dictionary:
	var cuts: Dictionary = road_corridors(world)
	var result: Dictionary = {"revision": REVISION, "caps": [], "triangles": 0,
		"road_cut_prisms": cuts.prisms.size(), "render_collision_same_mesh": true,
		"fog_changed": false, "visual_acceptance": false}
	for at_end: bool in [false, true]:
		var distance: float = end if at_end else begin
		var weight: float = _loop_weight(envelope, distance)
		var width: float = lerpf(half, float(envelope.half), weight)
		var rise: float = lerpf(height, float(envelope.height), weight)
		var position: Vector3 = world.position_at(distance)
		var frame: Basis = world.frame(distance)
		var normal: Vector3 = frame.x.cross(Vector3.UP).normalized() * (1.0 if at_end else -1.0)
		var ring := PackedVector3Array()
		for arc in range(25):
			ring.append(vertex.call(position, frame, distance, PI * float(arc) / 24.0, width, rise))
		var centre: Vector3 = position + Vector3.UP * (rise * 0.35 - 35.0)
		var emitted: int = 0
		for index in range(ring.size()):
			var next: int = (index + 1) % ring.size()
			var polygon: Array = [{"p": centre, "n": normal},
				{"p": ring[index], "n": normal}, {"p": ring[next], "n": normal}]
			for piece: Array in _cut_polygon(cuts, polygon):
				for corner in range(1, piece.size() - 1):
					emitted += _triangle(tool, piece[0].p, piece[corner].p, piece[corner + 1].p, normal)
		result.caps.append({"id": "daylight_exit" if at_end else "precision_entry",
			"distance": distance, "position": position, "normal": normal,
			"ring_vertices": ring.size(), "triangles": emitted})
		result.triangles += emitted
	if not world.loop_layout.is_empty():
		var loop: Script = load("res://scripts/games/kart_physical_loop.gd")
		var data: Dictionary = world.loop_layout
		var origin: Vector3 = world.position_at(float(data.start))
		var axis: Basis = world.frame(float(data.start))
		var farthest: float = 0.0
		for index in range(129):
			var u: float = 0.25 + 0.5 * float(index) / 128.0
			farthest = maxf(farthest, (loop.point(world, data, u) - origin).dot(-axis.z))
		# Two successive rock ribs frame the curved upper passage and its
		# rear wall. Their openings follow the real curve rather than making
		# one oversized straight hole which exposes the far clip to daylight.
		result.bulkheads = []
		for station: float in [-70.0, farthest - 18.0, farthest + 18.0]:
			var centre: Vector3 = origin - axis.z * station + Vector3.UP * (float(envelope.height) * 0.5 - 35.0)
			var extent := Vector3(float(envelope.half) + 8.0, float(envelope.height) * 0.5, 6.0)
			var emitted: int = _rock_block(tool, cuts, centre, axis, extent)
			result.triangles += emitted
			result.bulkheads.append({"station_from_loop_entry": station, "centre": centre,
				"half_extents": extent, "thickness_m": 12.0, "triangles": emitted})
	return result


static func _loop_weight(envelope: Dictionary, distance: float) -> float:
	if float(envelope.end) <= float(envelope.begin):
		return 0.0
	return smoothstep(float(envelope.begin) - 140.0, float(envelope.begin) - 60.0, distance) * (
		1.0 - smoothstep(float(envelope.end) + 24.0, float(envelope.end) + 90.0, distance))


static func road_corridors(world) -> Dictionary:
	var result: Dictionary = {"prisms": [], "buckets": {}, "frame_source": "world.frame",
		"road_step_m": ROAD_STEP, "side_margin_m": ROAD_SIDE_MARGIN,
		"below_m": CORRIDOR_BELOW, "above_m": CORRIDOR_ABOVE}
	var length: float = float(world.length)
	var count: int = ceili(length / ROAD_STEP)
	for index in range(count):
		var da: float = length * float(index) / float(count)
		var db: float = length * float(index + 1) / float(count)
		var d: float = (da + db) * 0.5
		# The reference loop is the actual elevated route. Its flat attachment
		# interval is void, so it must not carve an invented second passage.
		var loop: Dictionary = world.loop_layout
		if bool(loop.get("mandatory", false)) and d > float(loop.start) and d < float(loop.start) + float(loop.route_advance):
			continue
		var a: Vector3 = world.position_at(da)
		var b: Vector3 = world.position_at(db)
		var frame: Basis = world.frame(d)
		var origin: Vector3 = (a + b) * 0.5
		var half: float = maxf(world.road_width_at(da), world.road_width_at(db)) * 0.5 + ROAD_SIDE_MARGIN
		var along: float = a.distance_to(b) * 0.5 + 1.0
		_add_corridor(result, origin, frame, half, CORRIDOR_BELOW, CORRIDOR_ABOVE, along, da, db)
	if not world.loop_layout.is_empty():
		var loop: Script = load("res://scripts/games/kart_physical_loop.gd")
		var data: Dictionary = world.loop_layout
		for index in range(192):
			var ua: float = float(index) / 192.0
			var ub: float = float(index + 1) / 192.0
			var a: Vector3 = loop.point(world, data, ua)
			var b: Vector3 = loop.point(world, data, ub)
			var frame: Basis = loop.frame_at(world, data, (ua + ub) * 0.5)
			_add_corridor(result, (a + b) * 0.5, frame, loop.half_width_of(data) + ROAD_SIDE_MARGIN,
				6.0, 14.0, a.distance_to(b) * 0.5 + 1.0,
				loop.road_distance_at(data, ua), loop.road_distance_at(data, ub))
	return result


static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> int:
	var cross: Vector3 = (b - a).cross(c - a)
	if cross.length_squared() < 0.00000001:
		return 0
	var corners := PackedVector3Array([a, c, b] if cross.dot(normal) > 0.0 else [a, b, c])
	for point: Vector3 in corners:
		tool.set_normal(normal)
		tool.set_uv(Vector2(point.x, point.y) * 0.1)
		tool.add_vertex(point)
	return 1



static func _add_corridor(cuts: Dictionary, origin: Vector3, frame: Basis,
		half: float, below: float, above: float, along: float, start: float, end: float) -> void:
	var centre: Vector3 = origin + frame.y * (above - below) * 0.5
	var extent := Vector3(half, (above + below) * 0.5, along)
	var box: Dictionary = _box(centre, frame, extent)
	box.start = start
	box.end = end
	var index: int = cuts.prisms.size()
	cuts.prisms.append(box)
	var low: Vector3 = box.low
	var high: Vector3 = box.high
	for z in range(floori(low.z / CUT.BUCKET), floori(high.z / CUT.BUCKET) + 1):
		for x in range(floori(low.x / CUT.BUCKET), floori(high.x / CUT.BUCKET) + 1):
			var key := Vector2i(x, z)
			if not cuts.buckets.has(key):
				cuts.buckets[key] = []
			cuts.buckets[key].append(index)


static func _box(centre: Vector3, frame: Basis, half: Vector3) -> Dictionary:
	var axes: Array[Vector3] = [frame.x, frame.y, frame.z]
	var planes: Array[Plane] = []
	var faces: Array = []
	for axis in range(3):
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var normal: Vector3 = axes[axis] * side
			var at: Vector3 = centre + normal * half[axis]
			planes.append(Plane(normal, normal.dot(at)))
			faces.append([
				{"p": at - axes[u] * half[u] - axes[v] * half[v], "n": normal},
				{"p": at + axes[u] * half[u] - axes[v] * half[v], "n": normal},
				{"p": at + axes[u] * half[u] + axes[v] * half[v], "n": normal},
				{"p": at - axes[u] * half[u] + axes[v] * half[v], "n": normal}])
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for polygon: Array in faces:
		for vertex: Dictionary in polygon:
			low = low.min(vertex.p)
			high = high.max(vertex.p)
	return {"planes": planes, "faces": faces, "low": low, "high": high}


static func _emit_polygon(tool: SurfaceTool, polygon: Array, normal: Vector3) -> int:
	var count: int = 0
	for corner in range(1, polygon.size() - 1):
		count += _triangle(tool, polygon[0].p, polygon[corner].p, polygon[corner + 1].p, normal)
	return count


static func _rock_block(tool: SurfaceTool, cuts: Dictionary,
		centre: Vector3, frame: Basis, extent: Vector3) -> int:
	var box: Dictionary = _box(centre, frame, extent)
	var emitted: int = 0
	# Exterior faces retain only solid rock outside every driving corridor.
	for face: Array in box.faces:
		for piece: Array in _cut_polygon(cuts, face):
			emitted += _emit_polygon(tool, piece, face[0].n)
	# Actual jambs close the bored passages through the full rock thickness.
	# Adjacent air volumes remove their shared internal boundaries.
	var nearby: Array[int] = CUT.candidates(cuts, box.low, box.high)
	for own: int in nearby:
		var passage: Dictionary = cuts.prisms[own]
		for boundary: Array in passage.faces:
			var polygon: Array = boundary
			for plane: Plane in box.planes:
				polygon = CUT._split(polygon, plane).inside
				if polygon.size() < 3:
					break
			if polygon.size() < 3:
				continue
			var pieces: Array = [polygon]
			for other: int in nearby:
				if other == own:
					continue
				var next: Array = []
				for piece: Array in pieces:
					next.append_array(_subtract(piece, cuts.prisms[other]))
				pieces = next
				if pieces.is_empty():
					break
			for piece: Array in pieces:
				emitted += _emit_polygon(tool, piece, -(boundary[0].n as Vector3))
	return emitted


static func _cut_polygon(cuts: Dictionary, polygon: Array) -> Array:
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for vertex: Dictionary in polygon:
		low = low.min(vertex.p)
		high = high.max(vertex.p)
	var pieces: Array = [polygon]
	for index: int in CUT.candidates(cuts, low, high):
		var next: Array = []
		for piece: Array in pieces:
			next.append_array(_subtract(piece, cuts.prisms[index]))
		pieces = next
		if pieces.is_empty():
			break
	return pieces


static func _subtract(polygon: Array, prism: Dictionary) -> Array:
	# A separating face proves that this polygon never enters the volume.
	# Preserve it byte-for-byte instead of splitting it on unrelated planes.
	# Dense overlapping route samples otherwise repeatedly tessellate large
	# distant rock faces although no part of those faces is being removed.
	for plane: Plane in prism.planes:
		var separated: bool = true
		for vertex: Dictionary in polygon:
			if plane.distance_to(vertex.p) <= CUT.EPSILON:
				separated = false
				break
		if separated:
			return [polygon]
	return CUT.subtract(polygon, prism)
