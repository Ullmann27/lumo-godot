extends SceneTree
## Real World mesh/camera geometry, not a screenshot or device-performance test.
## Every 45-degree loop attitude and both steering limits use the same chase
## offsets as kart_island.gd. Mesh visibility and shell contact share triangles.
const WORLD = preload("res://scripts/games/kart_world.gd")
const LOOP = preload("res://scripts/games/kart_physical_loop.gd")
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
var checks: int = 0
var failures: Array[String] = []
var output: String = "/tmp/lumo-reference-visibility.json"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			output = argument.trim_prefix("--report=")
	call_deferred("_run")


func _run() -> void:
	var report: Dictionary = {"status": "ACTUAL_WORLD_MESH_AND_CAMERA_GEOMETRY_ONLY",
		"visual_acceptance": false, "played_lap": false, "device_measurement": false, "courses": []}
	for id: String in ["apex_lagune", "tiefenrausch"]:
		var world := WORLD.new()
		root.add_child(world)
		await world.build(false, id, false, false)
		var environment: WorldEnvironment = world.get_node_or_null("ReferenceEnvironment")
		_check(environment != null and environment.environment != null, id + ": actual reference environment exists")
		_check(_environments(world) == 1, id + ": one authoritative environment")
		_check(environment.environment.fog_sky_affect <= 0.10, id + ": fog preserves the sky gradient")
		var sun: DirectionalLight3D = world.get_node_or_null("ReferenceSun")
		_check(sun != null and sun.shadow_enabled, id + ": high profile keeps its directional shadows")
		var triangles: int = 0
		var backwards: int = 0
		for node: Node in world.find_children("*", "MeshInstance3D", true, false):
			if str(node.name) != "Asphalt" and str(node.name) != "LoopDeck":
				continue
			var winding: Vector2i = _winding(node as MeshInstance3D)
			triangles += winding.x
			backwards += winding.y
		_check(triangles > 1000, id + ": measured the actual complete road mesh")
		_check(backwards == 0, id + ": every front winding agrees with the contact normal")
		var entry: Dictionary = {"id": id, "road_triangles": triangles,
			"backwards_triangles": backwards, "fog_sky_affect": environment.environment.fog_sky_affect}
		if id == "tiefenrausch":
			entry.loop = _loop_visibility(world)
		else:
			entry.shark_sign = await _shark_sign_visibility(world)
		report.courses.append(entry)
		print("REFERENCE_VISIBILITY_TRACK ", JSON.stringify(entry))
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
		failures.append("Unable to write visibility report")
	print("REFERENCE_VISIBILITY_REGRESSION checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func _shark_sign_visibility(world) -> Dictionary:
	var runtime = world.get_node_or_null("ReferenceCourseRuntime")
	_check(runtime != null, "Apex has its real race-clock runtime")
	if runtime == null:
		return {}
	var board: Node3D = runtime.get_node_or_null("SharkSignalBoard")
	var label: Label3D = runtime.shark_signal
	_check(board != null and label != null, "shark warning uses a compact physical roadside board")
	if board == null or label == null:
		return {}
	var panel: MeshInstance3D = board.get_node("Panel")
	var panel_bounds: AABB = panel.mesh.get_aabb()
	_check(panel_bounds.size.x <= 3.5 and panel_bounds.size.y <= 1.8,
		"actual shark panel remains smaller than a kart-length roadside sign")
	var zone: Dictionary = runtime.course.shark_bay
	var distance: float = float(zone.take_off) - 13.0
	var half_width: float = float(world.road_width_at(distance)) * 0.5
	var road_inverse: Transform3D = Transform3D(world.frame(distance), world.position_at(distance)).affine_inverse()
	var panel_minimum_side: float = INF
	for corner: int in range(8):
		panel_minimum_side = minf(panel_minimum_side,
			(road_inverse * (panel.global_transform * panel_bounds.get_endpoint(corner))).x)
	_check(panel_minimum_side >= half_width + 0.5, "the whole warning panel is outside the actual driving deck")
	var prepare: float = float(zone.get("prepare_s", 2.0))
	var warning: float = float(zone.get("warn_s", 1.5))
	var attack: float = float(zone.get("active_s", 1.15))
	var phases: Array = []
	for seconds: float in [0.0, prepare + warning * 0.5, prepare + warning + attack * 0.5]:
		var state: Dictionary = RULES.shark_state(zone, seconds)
		runtime._update_shark_cues(seconds, state)
		await process_frame
		await process_frame
		var bounds: AABB = label.get_aabb()
		_check(bounds.size.x > 0.1 and bounds.size.y > 0.1,
			"actual warning glyph geometry exists in phase " + str(state.phase))
		_check(bounds.size.x <= panel_bounds.size.x - 0.2 and bounds.size.y <= panel_bounds.size.y - 0.15,
			"actual warning glyphs fit their panel in phase " + str(state.phase))
		var minimum_side: float = INF
		for corner: int in range(8):
			minimum_side = minf(minimum_side,
				(road_inverse * (label.global_transform * bounds.get_endpoint(corner))).x)
		_check(minimum_side >= half_width + 0.5,
			"complete warning text stays outside the driving deck in phase " + str(state.phase))
		phases.append({"phase": state.phase, "text": label.text,
			"actual_glyph_metres": bounds.size, "nearest_text_edge": minimum_side})
	return {"road_half_width": half_width, "panel_metres": panel_bounds.size,
		"nearest_panel_edge": panel_minimum_side, "phases": phases}


func _loop_visibility(world) -> Dictionary:
	var data: Dictionary = world.loop_layout
	var shell: MeshInstance3D = world.get_node_or_null("GreatMineCavern")
	var body: StaticBody3D = world.get_node_or_null("GreatMineCavernCollision")
	_check(shell != null and body != null, "loop chamber has render and physical geometry")
	var faces: PackedVector3Array = shell.mesh.get_faces()
	var collision: CollisionShape3D = body.get_child(0) as CollisionShape3D
	var collision_faces: PackedVector3Array = (collision.shape as ConcavePolygonShape3D).get_faces()
	_check(faces == collision_faces, "loop chamber collision matches every rendered triangle")
	var all_shells: Array = []
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		if str(node.name) in ["GreatMineCavern", "SharedSpiralChamberWalls", "SharedSpiralChamberRoof"] or str(node.name).begins_with("MineTunnel"):
			var mesh_node := node as MeshInstance3D
			all_shells.append({"name": str(node.name), "transform": mesh_node.global_transform, "faces": mesh_node.mesh.get_faces()})
	var rows: Array = []
	for u: float in [0.0, 0.125, 0.25, 0.3125, 0.375, 0.4375, 0.5, 0.5625, 0.625, 0.6875, 0.75, 0.875, 1.0]:
		var frame: Basis = LOOP.frame_at(world, data, u)
		for lane: float in [-7.5, 0.0, 7.5]:
			var player: Vector3 = LOOP.point(world, data, u, lane)
			var camera: Vector3 = player + frame.z * 7.2 + frame.y * 3.5
			var future: float = minf(1.0, u + 0.019)
			var targets: Array[Vector3] = [player + frame.y * 1.1,
				LOOP.point(world, data, future, -6.0) + LOOP.frame_at(world, data, future).y * 0.6,
				LOOP.point(world, data, future, 6.0) + LOOP.frame_at(world, data, future).y * 0.6]
			var blocked: Array[String] = []
			for target: Vector3 in targets:
				for mesh: Dictionary in all_shells:
					if _blocked(camera, target, mesh):
						blocked.append(str(mesh.name))
			_check(blocked.is_empty(), "loop camera u=%.4f lane=%.1f has a clear kart/road view: %s" % [u, lane, str(blocked)])
			rows.append({"u": u, "ring_degrees": clampf((u - 0.25) * 2.0, 0.0, 1.0) * 360.0,
				"lane": lane, "camera": camera, "blocked_by": blocked})
	return {"chamber": world.get_meta("reference_loop_cavern_envelope"), "camera_views": rows,
		"physical_shell_triangles": faces.size() / 3}


func _blocked(from: Vector3, to: Vector3, mesh: Dictionary) -> bool:
	var transform: Transform3D = mesh.transform
	var a: Vector3 = transform.affine_inverse() * from
	var b: Vector3 = transform.affine_inverse() * to
	var faces: PackedVector3Array = mesh.faces
	for index in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, faces[index], faces[index + 1], faces[index + 2]) != null:
			return true
	return false


func _winding(node: MeshInstance3D) -> Vector2i:
	var count: int = 0
	var backwards: int = 0
	for surface in range(node.mesh.get_surface_count()):
		var arrays: Array = node.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		var size: int = indices.size() if not indices.is_empty() else vertices.size()
		for corner in range(0, size, 3):
			var ia: int = indices[corner] if not indices.is_empty() else corner
			var ib: int = indices[corner + 1] if not indices.is_empty() else corner + 1
			var ic: int = indices[corner + 2] if not indices.is_empty() else corner + 2
			var cross: Vector3 = (vertices[ib] - vertices[ia]).cross(vertices[ic] - vertices[ia])
			if cross.length_squared() < 0.00000001:
				continue
			count += 1
			if cross.dot(normals[ia] + normals[ib] + normals[ic]) >= 0.0:
				backwards += 1
	return Vector2i(count, backwards)


func _environments(node: Node) -> int:
	var count: int = 1 if node is WorldEnvironment else 0
	for child: Node in node.get_children():
		count += _environments(child)
	return count


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("[ReferenceVisibility] FAIL: ", message)


