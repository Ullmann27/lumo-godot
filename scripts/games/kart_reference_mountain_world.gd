extends RefCounted
## Continuous exterior relief for Tiefenrausch, authored from the live course
## sections. The mesh is a world-space heightfield, so inner return bends cannot
## fold a wide swept mountain ribbon across the racing lane.
## Road geometry, collisions, progress, grip, obstacles and lighting stay owned
## by the existing course systems. This module only builds visible scenery.
const CUT = preload("res://scripts/games/kart_reference_terrain_cut.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const ARCHITECTURE = preload("res://scripts/games/kart_reference_architecture.gd")
const TERRAIN = preload("res://assets/shaders/kart_reference_mountain.gdshader")
const STONE = preload("res://assets/shaders/kart_reference_stone.gdshader")
const WATER = preload("res://assets/shaders/kart_reference_water.gdshader")
const FALL = preload("res://assets/shaders/kart_waterfall.gdshader")
const META: StringName = &"reference_mountain_exterior"
const REVISION: String = "20261129-mountain-exterior1"
const GRID: float = 12.0
const TILE_CELLS: int = 16
const TILE: float = GRID * TILE_CELLS
const FIELD_RADIUS: float = 348.0
const WATER_LEVEL: float = -50.0
const WOOD: Color = Color("72523b")
const MASONRY: Color = Color("78817d")


static func plan(data: Dictionary) -> Dictionary:
	var entry: Dictionary = {}
	var daylight: Dictionary = {}
	var home: Dictionary = {}
	for section: Dictionary in data.sections:
		match str(section.id):
			"entry": entry = section
			"daylight": daylight = section
			"return": home = section
	var entry_end: float = -1.0
	var exit_end: float = -1.0
	for tunnel: Dictionary in data.tunnels:
		if str(tunnel.kind) == "entry":
			entry_end = float(tunnel.start)
		elif str(tunnel.kind) == "exit":
			exit_end = float(tunnel.end)
	if entry.is_empty() or daylight.is_empty() or home.is_empty() or entry_end <= 0.0 or exit_end <= 0.0:
		return {"error": "Mine exterior requires the actual entry, daylight, return and tunnel bounds."}
	var begin: float = float(home.start)
	var end: float = float(home.end)
	var span: float = end - begin
	var bridge_center: float = begin + span * 0.48
	return {"revision": REVISION, "course_revision": str(data.revision),
		"intervals": [Vector2(float(entry.start), entry_end), Vector2(exit_end, end)],
		"return_start": begin, "return_end": end, "return_length_m": span,
		"bridge": Vector2(bridge_center - 48.0, bridge_center + 48.0),
		"waterfall_distance": lerpf(exit_end, float(daylight.end), 0.40),
		"hut_distances": [begin + span * 0.17, begin + span * 0.58, begin + span * 0.82],
		"review_views": [
			{"key": "mine_daylight_reveal", "distance": exit_end + 28.0, "section": "daylight"},
			{"key": "mine_return_hamlet", "distance": begin + span * 0.17 - 40.0, "section": "return"},
			{"key": "mine_valley_viaduct", "distance": bridge_center - 74.0, "section": "return"},
			{"key": "mine_home_ridge", "distance": begin + span * 0.82 - 40.0, "section": "return"}],
		"status": "RENDER_REVIEW_PENDING", "physics_changed": false,
		"visual_acceptance": false, "measured_device_performance": false}


static func _point(curve: Curve3D, length: float, distance: float) -> Vector3:
	return curve.sample_baked(fposmod(distance, length), true)


static func _right(curve: Curve3D, length: float, distance: float) -> Vector3:
	var forward: Vector3 = _point(curve, length, distance + 0.5) - _point(curve, length, distance - 0.5)
	return Vector3(-forward.z, 0.0, forward.x).normalized()


static func context(data: Dictionary, frame_sampler: Callable = Callable()) -> Dictionary:
	var layout: Dictionary = plan(data)
	if layout.has("error"):
		return layout
	var curve: Curve3D = data.get("curve") as Curve3D
	if curve == null:
		return {"error": "Mountain geometry context requires the actual road Curve3D."}
	var length: float = float(data.get("length", 0.0))
	if length <= 0.0:
		return {"error": "Mountain geometry context requires a positive road length."}
	var samples: Array[Dictionary] = []
	var bounds := Rect2()
	var first: bool = true
	for interval: Vector2 in layout.intervals:
		var count: int = ceili((interval.y - interval.x) / 12.0)
		for index in range(count + 1):
			var d: float = lerpf(interval.x, interval.y, float(index) / float(count))
			var point: Vector3 = _point(curve, length, d)
			var right: Vector3 = _right(curve, length, d)
			samples.append({"d": d, "p": point, "right": right,
				"half": COURSES.width_at("tiefenrausch", d) * 0.5})
			var flat := Vector2(point.x, point.z)
			bounds = Rect2(flat, Vector2.ZERO) if first else bounds.expand(flat)
			first = false
	bounds = bounds.grow(FIELD_RADIUS)
	var ridges: Array[Dictionary] = []
	var river: PackedVector2Array = []
	var outside: Vector2 = layout.intervals[1]
	var ridge_count: int = ceili((outside.y - outside.x) / 175.0)
	for index in range(ridge_count + 1):
		var d: float = lerpf(outside.x, outside.y, float(index) / float(ridge_count))
		var point: Vector3 = _point(curve, length, d)
		var right: Vector3 = _right(curve, length, d)
		var flat_right := Vector2(right.x, right.z)
		for side: float in [-1.0, 1.0]:
			var lateral: float = (-145.0 - 16.0 * sin(float(index) * 1.7)) if side < 0.0 else 288.0
			var center: Vector3 = point + right * lateral
			ridges.append({"center": Vector2(center.x, center.z), "right": flat_right,
				"height": point.y + (108.0 if side < 0.0 else 46.0) + 16.0 * sin(float(index) * 1.31),
				"cross_radius": 96.0 if side < 0.0 else 118.0, "along_radius": 192.0})
	for index in range(ceili((outside.y - outside.x) / 28.0) + 1):
		var d: float = minf(outside.y, outside.x + float(index) * 28.0)
		var point: Vector3 = _point(curve, length, d) + _right(curve, length, d) * 122.0
		river.append(Vector2(point.x, point.z))
	var fall_d: float = float(layout.waterfall_distance)
	var fall_road: Vector3 = _point(curve, length, fall_d)
	var fall_right: Vector3 = _right(curve, length, fall_d)
	var fall_center: Vector3 = fall_road + fall_right * 88.0
	var bridge_d: float = (layout.bridge.x + layout.bridge.y) * 0.5
	var bridge_at: Vector3 = _point(curve, length, bridge_d)
	var result: Dictionary = {"layout": layout, "curve": curve, "length": length,
		"samples": samples, "ridges": ridges, "river": river, "bounds": bounds,
		"height_cache": {}, "normal_cache": {}, "tunnel_cuts": CUT.prepare(data, frame_sampler),
		"fall": {"d": fall_d, "point": fall_center, "right": fall_right, "top": fall_road.y + 60.0},
		"bridge": {"point": bridge_at, "right": _right(curve, length, bridge_d), "span": layout.bridge}}
	return result


static func _nearest(ctx: Dictionary, at: Vector2) -> Dictionary:
	var best_square: float = INF
	var best: Dictionary = {}
	var samples: Array[Dictionary] = ctx.samples
	for index in range(samples.size() - 1):
		var a: Dictionary = samples[index]
		var b: Dictionary = samples[index + 1]
		# Never join the outdoor entrance directly across the underground route
		# to the exit. Each contiguous interval is sampled at <=12 metres.
		if float(b.d) - float(a.d) > 24.0:
			continue
		var pa: Vector3 = a.p
		var pb: Vector3 = b.p
		var flat := Vector2(pa.x, pa.z)
		var segment := Vector2(pb.x - pa.x, pb.z - pa.z)
		var t: float = clampf((at - flat).dot(segment) / maxf(segment.length_squared(), 0.001), 0.0, 1.0)
		var square: float = at.distance_squared_to(flat + segment * t)
		if square < best_square:
			best_square = square
			best = {"d": lerpf(float(a.d), float(b.d), t), "p": pa.lerp(pb, t),
				"right": (a.right as Vector3).lerp(b.right, t).normalized(),
				"half": lerpf(float(a.half), float(b.half), t)}
	var point: Vector3 = best.p
	var offset := at - Vector2(point.x, point.z)
	var right: Vector3 = best.right
	return {"sample": best, "distance": sqrt(best_square),
		"side": offset.dot(Vector2(right.x, right.z))}


static func _river_distance(ctx: Dictionary, at: Vector2) -> float:
	var best: float = INF
	var points: PackedVector2Array = ctx.river
	for index in range(points.size() - 1):
		var a: Vector2 = points[index]
		var segment: Vector2 = points[index + 1] - a
		var t: float = clampf((at - a).dot(segment) / maxf(segment.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, at.distance_squared_to(a + segment * t))
	return sqrt(best)


static func height_at(ctx: Dictionary, at: Vector2) -> float:
	var nearby: Dictionary = _nearest(ctx, at)
	var road: Dictionary = nearby.sample
	var road_point: Vector3 = road.p
	var distance: float = float(nearby.distance)
	var base: float = -47.0 + 3.0 * sin(at.x * 0.021 + at.y * 0.008) + 2.0 * sin(at.y * 0.033)
	for ridge: Dictionary in ctx.ridges:
		var offset: Vector2 = at - (ridge.center as Vector2)
		var right: Vector2 = ridge.right
		var cross: float = offset.dot(right) / float(ridge.cross_radius)
		var along: float = offset.dot(Vector2(-right.y, right.x)) / float(ridge.along_radius)
		var rise: float = (float(ridge.height) + 52.0) * exp(-(cross * cross + along * along))
		base = maxf(base, -52.0 + rise)
	var river_distance: float = _river_distance(ctx, at)
	var river_weight: float = 1.0 - smoothstep(12.0, 28.0, river_distance)
	base = lerpf(base, WATER_LEVEL - 7.0, river_weight)
	# The short, local cliff actually supports the fall's upper watercourse.
	# It lies far outside the racing corridor and joins the same heightfield.
	var fall: Dictionary = ctx.fall
	var fall_position: Vector3 = fall.point
	var fall_right: Vector3 = fall.right
	var fall_offset := at - Vector2(fall_position.x, fall_position.z)
	var fall_side: float = fall_offset.dot(Vector2(fall_right.x, fall_right.z))
	var fall_along: float = fall_offset.dot(Vector2(-fall_right.z, fall_right.x))
	var fall_shape: float = (1.0 - smoothstep(18.0, 58.0, absf(fall_along))) * smoothstep(-5.0, 13.0, fall_side)
	fall_shape *= 1.0 - smoothstep(36.0, 85.0, fall_side)
	base = maxf(base, lerpf(-52.0, float(fall.top) + 8.0, fall_shape))
	var shoulder: float = float(road.half) + 16.0
	var away: float = maxf(distance - shoulder, 0.0)
	var nearby_height: float = road_point.y - 1.15
	if float(nearby.side) < 0.0:
		nearby_height += minf(away * 0.28, 20.0)
	else:
		nearby_height -= away * 0.56 + away * away * 0.004
	var blend: float = smoothstep(shoulder + 8.0, 112.0, distance)
	var result: float = lerpf(nearby_height, base, blend)
	# This is the one intentional ravine under the unchanged viaduct deck.
	var bridge: Dictionary = ctx.bridge
	var bridge_point: Vector3 = bridge.point
	var bridge_right: Vector3 = bridge.right
	var offset := at - Vector2(bridge_point.x, bridge_point.z)
	var along: float = offset.dot(Vector2(-bridge_right.z, bridge_right.x))
	var lateral: float = offset.dot(Vector2(bridge_right.x, bridge_right.z))
	var ravine: float = (1.0 - smoothstep(41.0, 68.0, absf(along))) * (1.0 - smoothstep(90.0, 170.0, absf(lateral)))
	result = minf(result, lerpf(result, bridge_point.y - 36.0, ravine))
	var basin: Vector3 = fall_position - fall_right * 14.0
	var basin_distance: float = at.distance_to(Vector2(basin.x, basin.z))
	var basin_weight: float = 1.0 - smoothstep(14.0, 26.0, basin_distance)
	result = lerpf(result, minf(result, WATER_LEVEL - 6.0), basin_weight)
	return result


static func _grid_height(ctx: Dictionary, key: Vector2i) -> float:
	if not ctx.height_cache.has(key):
		ctx.height_cache[key] = height_at(ctx, Vector2(key) * GRID)
	return float(ctx.height_cache[key])


static func _grid_normal(ctx: Dictionary, key: Vector2i) -> Vector3:
	if not ctx.normal_cache.has(key):
		var dx: float = (_grid_height(ctx, key + Vector2i.RIGHT) - _grid_height(ctx, key + Vector2i.LEFT)) / (GRID * 2.0)
		var dz: float = (_grid_height(ctx, key + Vector2i.DOWN) - _grid_height(ctx, key + Vector2i.UP)) / (GRID * 2.0)
		ctx.normal_cache[key] = Vector3(-dx, 1.0, -dz).normalized()
	return ctx.normal_cache[key]


static func surface_height(ctx: Dictionary, at: Vector2) -> float:
	# Match the emitted triangle, not an independent analytic terrain guess.
	var key := Vector2i(floori(at.x / GRID), floori(at.y / GRID))
	var local: Vector2 = at / GRID - Vector2(key)
	var a: float = _grid_height(ctx, key)
	var b: float = _grid_height(ctx, key + Vector2i.RIGHT)
	var c: float = _grid_height(ctx, key + Vector2i.ONE)
	var d: float = _grid_height(ctx, key + Vector2i.DOWN)
	if local.x >= local.y:
		return a + (b - a) * local.x + (c - b) * local.y
	return a + (d - a) * local.y + (c - d) * local.x


static func terrain_mesh(ctx: Dictionary, tile_key: Vector2i) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base: Vector2i = tile_key * TILE_CELLS
	for z in range(TILE_CELLS):
		for x in range(TILE_CELLS):
			var key := base + Vector2i(x, z)
			var corners: Array[Vector2i] = [key, key + Vector2i.RIGHT, key + Vector2i.ONE, key + Vector2i.DOWN]
			var vertices: Array = []
			for grid_key: Vector2i in corners:
				vertices.append({"p": Vector3(float(grid_key.x) * GRID, _grid_height(ctx, grid_key), float(grid_key.y) * GRID),
					"n": _grid_normal(ctx, grid_key)})
			for triangle: Array in [[vertices[0], vertices[1], vertices[2]], [vertices[0], vertices[2], vertices[3]]]:
				for polygon: Array in CUT.cut_triangle(ctx.tunnel_cuts, triangle):
					for i in range(1, polygon.size() - 1):
						var emitted: Array = [polygon[0], polygon[i], polygon[i + 1]]
						var a: Vector3 = emitted[0].p
						var b: Vector3 = emitted[1].p
						var c: Vector3 = emitted[2].p
						if (b - a).cross(c - a).length_squared() < 0.0000001:
							continue
						for vertex: Dictionary in emitted:
							var point: Vector3 = vertex.p
							var normal: Vector3 = vertex.n
							var meadow: float = smoothstep(0.62, 0.92, normal.y)
							meadow *= 0.76 + 0.16 * sin(point.x * 0.024 + point.z * 0.011)
							tool.set_normal(normal)
							tool.set_color(Color(meadow, 0.0, 0.0, 1.0))
							tool.set_uv(Vector2(point.x, point.z) * 0.125)
							tool.add_vertex(point)
	tool.index()
	return tool.commit()


static func _wet_polygon(vertices: Array) -> Array:
	var result: Array = []
	var previous: Dictionary = vertices[vertices.size() - 1]
	var previous_depth: float = WATER_LEVEL - 0.04 - float(previous.ground)
	for current: Dictionary in vertices:
		var depth: float = WATER_LEVEL - 0.04 - float(current.ground)
		if (depth >= 0.0) != (previous_depth >= 0.0):
			var t: float = previous_depth / (previous_depth - depth)
			result.append({"p": (previous.p as Vector3).lerp(current.p, t), "n": Vector3.UP})
		if depth >= 0.0:
			result.append({"p": current.p, "n": Vector3.UP})
		previous = current
		previous_depth = depth
	return result


static func valley_water_mesh(ctx: Dictionary, tiles: Array[Vector2i]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var written: int = 0
	for tile: Vector2i in tiles:
		var base: Vector2i = tile * TILE_CELLS
		for z in range(TILE_CELLS):
			for x in range(TILE_CELLS):
				var key := base + Vector2i(x, z)
				var vertices: Array = []
				for grid_key: Vector2i in [key, key + Vector2i.RIGHT, key + Vector2i.ONE, key + Vector2i.DOWN]:
					vertices.append({"p": Vector3(float(grid_key.x) * GRID, WATER_LEVEL, float(grid_key.y) * GRID),
						"ground": _grid_height(ctx, grid_key)})
				for triangle: Array in [[vertices[0], vertices[1], vertices[2]], [vertices[0], vertices[2], vertices[3]]]:
					var wet: Array = _wet_polygon(triangle)
					for i in range(1, wet.size() - 1):
						var wet_triangle: Array = [wet[0], wet[i], wet[i + 1]]
						for polygon: Array in CUT.cut_triangle(ctx.tunnel_cuts, wet_triangle):
							for j in range(1, polygon.size() - 1):
								var emitted: Array = [polygon[0], polygon[j], polygon[j + 1]]
								var a: Vector3 = emitted[0].p
								var b: Vector3 = emitted[1].p
								var c: Vector3 = emitted[2].p
								if (b - a).cross(c - a).length_squared() < 0.0000001:
									continue
								for vertex: Dictionary in emitted:
									tool.set_normal(Vector3.UP)
									tool.set_uv(Vector2(vertex.p.x, vertex.p.z) * 0.125)
									tool.add_vertex(vertex.p)
								written += 1
	if written == 0:
		return null
	tool.index()
	return tool.commit()


static func _mesh(parent: Node3D, name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	return node


static func _stone() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = STONE
	material.set_shader_parameter("stone_color", MASONRY)
	return material


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		normal: Vector3, uv: Array[Vector2] = []) -> void:
	var points: Array[Vector3] = [a, b, c, d]
	var order: Array = [0, 2, 1, 0, 3, 2] if (b - a).cross(c - a).dot(normal) > 0.0 else [0, 1, 2, 0, 2, 3]
	for index: int in order:
		tool.set_normal(normal)
		tool.set_uv(uv[index] if uv.size() == 4 else Vector2(points[index].x, points[index].y) * 0.125)
		tool.add_vertex(points[index])


static func _box(tool: SurfaceTool, at: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var points: Array[Vector3] = []
	for z: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			for x: float in [-0.5, 0.5]:
				points.append(at + basis * (Vector3(x, y, z) * size))
	for face: Array in [[0, 2, 3, 1, Vector3.FORWARD], [4, 5, 7, 6, Vector3.BACK],
			[0, 4, 6, 2, Vector3.LEFT], [1, 3, 7, 5, Vector3.RIGHT],
			[0, 1, 5, 4, Vector3.DOWN], [2, 6, 7, 3, Vector3.UP]]:
		_quad(tool, points[face[0]], points[face[1]], points[face[2]], points[face[3]], basis * (face[4] as Vector3))


static func _verges(world, ctx: Dictionary, root: Node3D, material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for interval: Vector2 in ctx.layout.intervals:
		var count: int = ceili((interval.y - interval.x) / 5.0)
		for index in range(count):
			var a: float = lerpf(interval.x, interval.y, float(index) / float(count))
			var b: float = lerpf(interval.x, interval.y, float(index + 1) / float(count))
			var mid: float = (a + b) * 0.5
			if mid > float(ctx.layout.bridge.x) - 22.0 and mid < float(ctx.layout.bridge.y) + 22.0:
				continue
			for side: float in [-1.0, 1.0]:
				var points: Array[Vector3] = []
				for d: float in [a, b]:
					var half: float = float(world.road_width_at(d)) * 0.5
					var basis: Basis = world.frame(d)
					var inner: Vector3 = world.position_at(d, side * (half + 1.20)) - basis.y * 0.03
					var outer: Vector3 = world.position_at(d) + _right(ctx.curve, float(ctx.length), d) * side * (half + 8.0)
					outer.y = surface_height(ctx, Vector2(outer.x, outer.z)) + 0.03
					points.append(inner)
					points.append(outer)
				var normal: Vector3 = (points[1] - points[0]).cross(points[3] - points[0]).normalized()
				if normal.y < 0.0:
					normal = -normal
				tool.set_color(Color(0.58, 0.0, 0.0, 1.0))
				_quad(tool, points[0], points[1], points[3], points[2], normal)
	_mesh(root, "MountainRoadbedVerges", tool.commit(), material)


static func _viaduct(world, ctx: Dictionary, root: Node3D) -> void:
	var span: Vector2 = ctx.layout.bridge
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells: int = 6
	for index in range(cells + 1):
		var d: float = lerpf(span.x, span.y, float(index) / float(cells))
		var basis: Basis = world.frame(d)
		var deck: Vector3 = world.position_at(d)
		var flat_right: Vector3 = Vector3(basis.x.x, 0.0, basis.x.z).normalized()
		var upright := Basis(flat_right, Vector3.UP, flat_right.cross(Vector3.UP))
		for side: float in [-1.0, 1.0]:
			var at: Vector3 = deck + flat_right * side * 6.6
			var ground: float = surface_height(ctx, Vector2(at.x, at.z))
			var spring: float = deck.y - 8.8
			var column_height: float = maxf(spring - ground, 1.0)
			_box(tool, Vector3(at.x, ground + column_height * 0.5 - 0.3, at.z),
				Vector3(3.8, column_height + 0.6, 3.8), upright)
			_box(tool, Vector3(at.x, spring + 0.35, at.z), Vector3(4.3, 0.7, 4.3), upright)
		if index == cells:
			continue
		var end_d: float = lerpf(span.x, span.y, float(index + 1) / float(cells))
		for side: float in [-1.0, 1.0]:
			for step in range(12):
				var u0: float = float(step) / 12.0
				var u1: float = float(step + 1) / 12.0
				var da: float = lerpf(d, end_d, u0)
				var db: float = lerpf(d, end_d, u1)
				var pa: Vector3 = world.position_at(da, side * 6.6)
				var pb: Vector3 = world.position_at(db, side * 6.6)
				pa.y -= 8.8 - 6.2 * sin(u0 * PI)
				pb.y -= 8.8 - 6.2 * sin(u1 * PI)
				var forward: Vector3 = (pb - pa).normalized()
				var right: Vector3 = Vector3(-forward.z, 0.0, forward.x).normalized()
				var up: Vector3 = right.cross(forward).normalized()
				var basis_arc := Basis(right, up, -forward)
				_box(tool, (pa + pb) * 0.5, Vector3(2.5, 1.2, pa.distance_to(pb) + 0.12), basis_arc)
				var dm: float = (da + db) * 0.5
				var deck_mid: Vector3 = world.position_at(dm, side * 6.6)
				var spring_mid: Vector3 = (pa + pb) * 0.5
				var web_height: float = deck_mid.y - 0.65 - (spring_mid.y + 0.48)
				var flat_forward: Vector3 = Vector3(pb.x - pa.x, 0.0, pb.z - pa.z).normalized()
				var web_basis := Basis(flat_forward.cross(Vector3.UP).normalized(), Vector3.UP, -flat_forward)
				_box(tool, Vector3(deck_mid.x, spring_mid.y + 0.48 + web_height * 0.5, deck_mid.z),
					Vector3(2.5, web_height, Vector2(pb.x - pa.x, pb.z - pa.z).length() + 0.12), web_basis)
	var node: MeshInstance3D = _mesh(root, "MountainViaductMasonry", tool.commit(), _stone())
	node.set_meta("source_span", span)
	node.set_meta("drivable_deck_owner", "reference_course")


static func _huts(world, ctx: Dictionary, root: Node3D, report: Dictionary) -> void:
	var stone_tool := SurfaceTool.new()
	stone_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index: int = 0
	for value in ctx.layout.hut_distances:
		var d: float = float(value)
		var right: Vector3 = _right(ctx.curve, float(ctx.length), d)
		var center: Vector3 = world.position_at(d) - right * (33.0 + float(index % 2) * 8.0)
		var basis := Basis.looking_at(-right, Vector3.UP)
		var highest: float = -INF
		var lowest: float = INF
		for x: float in [-6.5, 6.5]:
			for z: float in [-6.3, 6.3]:
				var corner: Vector3 = center + basis * Vector3(x, 0.0, z)
				var level: float = surface_height(ctx, Vector2(corner.x, corner.z))
				highest = maxf(highest, level)
				lowest = minf(lowest, level)
		center.y = highest + 0.12
		var height: float = highest - lowest + 0.8
		_box(stone_tool, center - Vector3.UP * (height * 0.5 + 0.25), Vector3(13.4, height, 13.0), basis)
		ARCHITECTURE.mountain_hut(world, center, basis, index)
		report.huts.append({"distance": d, "position": center, "foundation_height": height,
			"source": "original_sonnenhafen_wood_and_slate_kit"})
		index += 1
	_mesh(root, "MountainHutFoundations", stone_tool.commit(), _stone())


static func _foliage(world, ctx: Dictionary, report: Dictionary) -> void:
	var interval: Vector2 = ctx.layout.intervals[1]
	var spacing: float = 54.0 if world.low_detail else 34.0
	for index in range(ceili((interval.y - interval.x) / spacing)):
		var d: float = interval.x + 18.0 + float(index) * spacing
		if d >= interval.y or (d > float(ctx.layout.bridge.x) - 32.0 and d < float(ctx.layout.bridge.y) + 32.0):
			continue
		for side: float in [-1.0, 1.0]:
			var lateral: float = side * (28.0 + float((index * 7) % 5) * 6.0)
			var at: Vector3 = world.position_at(d) + _right(ctx.curve, float(ctx.length), d) * lateral
			at.y = surface_height(ctx, Vector2(at.x, at.z))
			if at.y < WATER_LEVEL + 2.0 or world._near_road(at, 19.0):
				continue
			var by_hut: bool = false
			for hut: Dictionary in report.huts:
				var hp: Vector3 = hut.position
				if Vector2(hp.x - at.x, hp.z - at.z).length() < 12.0:
					by_hut = true
					break
			if by_hut:
				continue
			world.plant_scenery("nadelbaum", at, 0.90 + float(index % 4) * 0.16,
				float(index) * 2.399, Color("afbea4"), float(index) * 0.27)
			report.tree_count += 1
			if not world.low_detail and index % 2 == 0:
				var fern_at: Vector3 = at + _right(ctx.curve, float(ctx.length), d) * side * 3.5
				fern_at.y = surface_height(ctx, Vector2(fern_at.x, fern_at.z))
				world.plant_scenery("farnflur", fern_at, 1.1, float(index), Color("a9b998"), float(index) * 0.18)


static func waterfall_point(ctx: Dictionary, uv: Vector2) -> Vector3:
	var data: Dictionary = ctx.fall
	var at: Vector3 = data.point
	var away: Vector3 = data.right
	var across := Vector3(-away.z, 0.0, away.x)
	var top: Vector3 = at + away * 13.0
	top.y = maxf(float(data.top) + 0.8, surface_height(ctx, Vector2(top.x, top.z)) + 0.45)
	var bottom: Vector3 = at - away * 14.0
	bottom.y = WATER_LEVEL + 0.15
	var t: float = clampf(uv.y, 0.0, 1.0)
	var point: Vector3 = top.lerp(bottom, pow(t, 0.62))
	point.y = lerpf(top.y, bottom.y, pow(t, 1.16))
	point += across * ((uv.x - 0.5) * lerpf(8.5, 12.0, t))
	point -= away * (sin(uv.x * TAU * 3.0) * 0.13 * sin(PI * t))
	return point


static func _waterfall(ctx: Dictionary, root: Node3D, report: Dictionary) -> void:
	var data: Dictionary = ctx.fall
	var away: Vector3 = data.right
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(24):
		var a: float = float(row) / 24.0
		var b: float = float(row + 1) / 24.0
		for column in range(8):
			var x0: float = float(column) / 8.0
			var x1: float = float(column + 1) / 8.0
			var uv: Array[Vector2] = [Vector2(x0, a), Vector2(x1, a), Vector2(x1, b), Vector2(x0, b)]
			var corners: Array[Vector3] = []
			for sample: Vector2 in uv:
				corners.append(waterfall_point(ctx, sample))
			_quad(tool, corners[0], corners[1], corners[2], corners[3], -away, uv)
	var material := ShaderMaterial.new()
	material.shader = FALL
	material.set_shader_parameter("water", Color("86bbc7"))
	material.set_shader_parameter("foam", Color("ccdedc"))
	material.set_shader_parameter("speed", 0.85)
	_mesh(root, "MountainWaterfall", tool.commit(), material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	report.waterfall = {"distance": data.d, "lip": waterfall_point(ctx, Vector2(0.5, 0.0)),
		"basin": waterfall_point(ctx, Vector2(0.5, 1.0)),
		"shader": FALL.resource_path, "contact_with_road": false}


static func build(world, data: Dictionary) -> void:
	if world.has_meta(META):
		return
	# Reference-course metadata intentionally contains no Resource objects.
	# Bind its sections to the road already built by this World; keep the
	# serializable metadata unchanged and use the same frame for tunnel cuts.
	var geometry_data: Dictionary = data.duplicate(false)
	geometry_data["curve"] = world.curve
	geometry_data["length"] = float(world.length)
	var ctx: Dictionary = context(geometry_data, world.frame)
	if ctx.has("error"):
		push_error(str(ctx.error))
		return
	var root := Node3D.new()
	root.name = "ReferenceMountainExterior"
	world.add_child(root)
	var material := ShaderMaterial.new()
	material.shader = TERRAIN
	material.set_shader_parameter("rock_color", Color("667173"))
	material.set_shader_parameter("meadow_color", Color("456936"))
	material.set_shader_parameter("detail_amount", 0.0 if world.low_detail else 1.0)
	var bounds: Rect2 = ctx.bounds
	var begin := Vector2i(floori(bounds.position.x / TILE), floori(bounds.position.y / TILE))
	var end := Vector2i(ceili(bounds.end.x / TILE), ceili(bounds.end.y / TILE))
	var report: Dictionary = ctx.layout.duplicate(true)
	report["terrain_tiles"] = 0
	report["terrain_triangles"] = 0
	report["huts"] = []
	report["tree_count"] = 0
	var tiles: Array[Vector2i] = []
	for z in range(begin.y, end.y):
		for x in range(begin.x, end.x):
			var key := Vector2i(x, z)
			var center := (Vector2(key) + Vector2.ONE * 0.5) * TILE
			if float(_nearest(ctx, center).distance) > FIELD_RADIUS + TILE * 0.71:
				continue
			tiles.append(key)
			var terrain: ArrayMesh = terrain_mesh(ctx, key)
			var node: MeshInstance3D = _mesh(root, "MountainTerrain_%d_%d" % [x, z], terrain, material)
			node.visibility_range_end = 900.0 if world.low_detail else 1350.0
			node.visibility_range_end_margin = 160.0
			node.set_meta("road_clearance_owner", "same_course_heightfield")
			report.terrain_tiles += 1
			report.terrain_triangles += terrain.surface_get_array_index_len(0) / 3
	var river: ArrayMesh = valley_water_mesh(ctx, tiles)
	var river_material := ShaderMaterial.new()
	river_material.shader = WATER
	river_material.set_shader_parameter("deep_water", Color("153f4c"))
	river_material.set_shader_parameter("shallow_water", Color("397a80"))
	if river != null:
		var river_node: MeshInstance3D = _mesh(root, "MountainValleyRiver", river, river_material)
		river_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		report["water_triangles"] = river.surface_get_array_index_len(0) / 3
	else:
		push_error("The authored mine valley did not produce its water surface.")
	_verges(world, ctx, root, material)
	_viaduct(world, ctx, root)
	_huts(world, ctx, root, report)
	_foliage(world, ctx, report)
	_waterfall(ctx, root, report)
	report["tunnel_cut_frame_source"] = ctx.tunnel_cuts.frame_source
	report["tunnel_cut_prisms"] = ctx.tunnel_cuts.prisms.size()
	report["terrain_root_height_owner"] = "emitted_grid_triangles"
	report["course_and_collision_unchanged"] = true
	report["source_geometry_check_only"] = false
	world.set_meta(META, report)
