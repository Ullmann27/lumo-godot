extends SceneTree
## Source geometry on the actual authored mine curve and original kit assets.
## Does not instantiate a substitute World or claim a played / rendered result.
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const MOUNTAIN = preload("res://scripts/games/kart_reference_mountain_world.gd")
const ARCH = preload("res://scripts/games/kart_reference_architecture.gd")
var failures: Array[String] = []
var failure_count: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failure_count += 1
		if failures.size() < 32:
			failures.append(message)


func _run() -> void:
	var data: Dictionary = COURSES.plan("tiefenrausch")
	var ctx: Dictionary = MOUNTAIN.context(data)
	if ctx.has("error"):
		push_error(str(ctx.error))
		quit(1)
		return
	var layout: Dictionary = ctx.layout
	_check(layout.intervals.size() == 2, "Exactly the two exterior intervals are required.")
	_check(layout.review_views.size() == 4, "Four distinct exterior review views must resolve.")
	for view: Dictionary in layout.review_views:
		var d: float = float(view.distance)
		_check(d > float(layout.intervals[1].x) and d < float(layout.return_end),
			"Review view is outside the actual exterior: " + str(view.key))
	var began: int = Time.get_ticks_usec()
	var road_samples: int = 0
	var highest_intrusion: float = -INF
	var worst_distance: float = 0.0
	for interval: Vector2 in layout.intervals:
		for index in range(ceili((interval.y - interval.x) / 4.0) + 1):
			var d: float = minf(interval.y, interval.x + float(index) * 4.0)
			var road: Vector3 = MOUNTAIN._point(ctx.curve, float(ctx.length), d)
			var right: Vector3 = MOUNTAIN._right(ctx.curve, float(ctx.length), d)
			var half: float = COURSES.width_at("tiefenrausch", d) * 0.5
			for lane: float in [-half, -half * 0.5, 0.0, half * 0.5, half]:
				var p: Vector3 = road + right * lane
				var terrain: float = MOUNTAIN.surface_height(ctx, Vector2(p.x, p.z))
				var intrusion: float = terrain - road.y
				if intrusion > highest_intrusion:
					highest_intrusion = intrusion
					worst_distance = d
				_check(intrusion < -0.18, "Emitted terrain intrudes into the road at %.3fm lane%.2f: %.3f" % [d, lane, intrusion])
				road_samples += 1
	var bridge: Vector2 = layout.bridge
	var bridge_d: float = (bridge.x + bridge.y) * 0.5
	var bridge_road: Vector3 = MOUNTAIN._point(ctx.curve, float(ctx.length), bridge_d)
	var ravine: float = MOUNTAIN.surface_height(ctx, Vector2(bridge_road.x, bridge_road.z))
	_check(bridge_road.y - ravine >= 32.0, "The viaduct must visibly span the actual terrain ravine.")
	var terrain_triangles: int = 0
	var bad_winding: int = 0
	var bad_normals: int = 0
	var tunnel_intrusions: int = 0
	var mesh_tiles: int = 0
	var tiles: Array[Vector2i] = []
	var bounds: Rect2 = ctx.bounds
	var begin := Vector2i(floori(bounds.position.x / MOUNTAIN.TILE), floori(bounds.position.y / MOUNTAIN.TILE))
	var end := Vector2i(ceili(bounds.end.x / MOUNTAIN.TILE), ceili(bounds.end.y / MOUNTAIN.TILE))
	for z in range(begin.y, end.y):
		for x in range(begin.x, end.x):
			var key := Vector2i(x, z)
			var center := (Vector2(key) + Vector2.ONE * 0.5) * MOUNTAIN.TILE
			if float(MOUNTAIN._nearest(ctx, center).distance) > MOUNTAIN.FIELD_RADIUS + MOUNTAIN.TILE * 0.71:
				continue
			tiles.append(key)
			var mesh: ArrayMesh = MOUNTAIN.terrain_mesh(ctx, key)
			var arrays: Array = mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(vertices.size()):
				if not vertices[i].is_finite() or not normals[i].is_finite() or normals[i].y <= 0.0 or absf(normals[i].length() - 1.0) > 0.001:
					bad_normals += 1
			for i in range(0, indices.size(), 3):
				var a: Vector3 = vertices[indices[i]]
				var b: Vector3 = vertices[indices[i + 1]]
				var c: Vector3 = vertices[indices[i + 2]]
				if (b - a).cross(c - a).y > 0.000001:
					bad_winding += 1
				for sample: Vector3 in [(a + b + c) / 3.0, (a + b) * 0.5, (b + c) * 0.5, (a + c) * 0.5]:
					if MOUNTAIN.CUT.contains(ctx.tunnel_cuts, sample, 0.02):
						tunnel_intrusions += 1
			terrain_triangles += indices.size() / 3
			mesh_tiles += 1
	_check(bad_normals == 0, "Nonfinite / inverted / non-unit terrain normals: " + str(bad_normals))
	_check(bad_winding == 0, "Terrain fronts do not use Godot clockwise up-facing triangles: " + str(bad_winding))
	_check(tunnel_intrusions == 0, "Terrain triangles remain in an existing tunnel interior: " + str(tunnel_intrusions))
	_check(terrain_triangles < 70000, "The return terrain exceeded its explicit triangle budget.")
	var water: ArrayMesh = MOUNTAIN.valley_water_mesh(ctx, tiles)
	_check(water != null, "The valley must contain the actual water surface.")
	var water_triangles: int = 0
	var water_tunnel_intrusions: int = 0
	if water != null:
		var faces: PackedVector3Array = water.get_faces()
		water_triangles = faces.size() / 3
		for i in range(0, faces.size(), 3):
			var center: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
			if MOUNTAIN.CUT.contains(ctx.tunnel_cuts, center, 0.02):
				water_tunnel_intrusions += 1
			_check(absf(center.y - MOUNTAIN.WATER_LEVEL) < 0.001, "Water does not share its actual basin height.")
	_check(water_tunnel_intrusions == 0, "Valley water intersects an existing mine tunnel.")
	var huts: Array[Dictionary] = []
	for variant in range(3):
		var mesh: ArrayMesh = ARCH.mountain_hut_mesh(variant)
		var bounds_hut: AABB = mesh.get_aabb()
		var arrays: Array = mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		_check(mesh.get_surface_count() == 1 and int(mesh.get_meta("lod_count", 0)) > 0,
			"Original kit hut must be one indexed surface with actual geometric LODs.")
		_check(bounds_hut.size.x < 13.4 and bounds_hut.size.z < 13.0 and bounds_hut.end.y > 7.5 and bounds_hut.end.y < 11.0,
			"Original kit hut exceeds its supported foundation or roof scale.")
		huts.append({"variant": variant, "triangles": indices.size() / 3, "lods": mesh.get_meta("lod_count"),
			"bounds_min": var_to_str(bounds_hut.position), "bounds_max": var_to_str(bounds_hut.end)})
	var min_fall_clearance: float = INF
	for i in range(1, 24):
		var point: Vector3 = MOUNTAIN.waterfall_point(ctx, Vector2(0.5, float(i) / 24.0))
		var clearance: float = point.y - MOUNTAIN.surface_height(ctx, Vector2(point.x, point.z))
		min_fall_clearance = minf(min_fall_clearance, clearance)
		_check(clearance > -0.10, "Waterfall center is buried inside its terrain at step" + str(i))
	var report: Dictionary = {"scope": "authored_curve_original_assets_emitted_geometry",
		"engine": Engine.get_version_info(), "course_revision": data.revision, "course_length_m": data.length,
		"layout": layout, "road_clearance_samples": road_samples, "highest_terrain_relative_to_road_m": highest_intrusion,
		"worst_road_distance_m": worst_distance, "viaduct_ravine_depth_m": bridge_road.y - ravine,
		"terrain_tiles": mesh_tiles, "terrain_triangles": terrain_triangles,
		"valley_water_triangles": water_triangles, "water_tunnel_intrusions": water_tunnel_intrusions, "bad_winding": bad_winding,
		"bad_normals": bad_normals, "tunnel_intrusions": tunnel_intrusions,
		"tunnel_cut_frame_source": ctx.tunnel_cuts.frame_source, "huts": huts, "minimum_waterfall_clearance_m": min_fall_clearance,
		"component_build_ms": float(Time.get_ticks_usec() - began) / 1000.0,
		"failure_count": failure_count, "failures": failures, "passed": failure_count == 0,
		"production_world_built": false, "rendered": false, "visual_acceptance": false, "device_performance": false}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			var path: String = argument.trim_prefix("--output=")
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file != null:
				file.store_string(JSON.stringify(report, "\t") + "\n")
				file.close()
			else:
				_check(false, "Cannot write source geometry report")
	print(JSON.stringify(report))
	if failure_count == 0:
		print("REFERENCE_MOUNTAIN_GEOMETRY_OK")
	else:
		print("REFERENCE_MOUNTAIN_GEOMETRY_FAILED")
	quit(0 if failure_count == 0 else 1)
