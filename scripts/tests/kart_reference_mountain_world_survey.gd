extends SceneTree
## Builds the actual production mine and checks its new exterior / tunnel
## clearance. This is a mesh/camera geometry gate, not a race or art approval.
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const MOUNTAIN = preload("res://scripts/games/kart_reference_mountain_world.gd")
var failures: Array[String] = []
var output: String = "user://reference_mountain_world.json"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _blocked(from: Vector3, to: Vector3, entry: Dictionary) -> bool:
	var inverse: Transform3D = entry.inverse
	var a: Vector3 = inverse * from
	var b: Vector3 = inverse * to
	var bounds: AABB = entry.bounds
	if not bounds.intersects_segment(a, b):
		return false
	var faces: PackedVector3Array = entry.faces
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _run() -> void:
	var script: Script = load("res://scripts/games/kart_world.gd")
	if script == null:
		push_error("The actual production World could not be loaded.")
		quit(1)
		return
	var world = script.new()
	root.add_child(world)
	await world.build(false, "tiefenrausch", false, false)
	var data: Dictionary = world.get_meta(COURSES.META)
	var exterior: Dictionary = world.get_meta(MOUNTAIN.META, {})
	_check(not exterior.is_empty(), "Actual production exterior metadata is missing.")
	_check(str(exterior.get("revision", "")) == MOUNTAIN.REVISION, "Stale exterior source was built.")
	_check(str(exterior.get("tunnel_cut_frame_source", "")) == "world.frame", "Production tunnel cuts must use actual World.frame.")
	_check(int(exterior.get("terrain_tiles", 0)) > 8, "Continuous exterior tiles were not built.")
	_check(exterior.get("huts", []).size() == 3, "The three original kit hut sites were not built.")
	_check(int(exterior.get("tree_count", 0)) >= 16, "Original conifer meshes did not receive outdoor placements.")
	var environment_count: int = 0
	for node: Node in world.get_children():
		if node is WorldEnvironment:
			environment_count += 1
	_check(environment_count == 1, "Exterior builder introduced another world environment.")
	var root_node: Node3D = world.get_node_or_null("ReferenceMountainExterior")
	_check(root_node != null, "Actual exterior root is absent.")
	var meshes: Array[Dictionary] = []
	if root_node != null:
		for node: Node in root_node.get_children():
			if node is MeshInstance3D and (str(node.name).begins_with("MountainTerrain_") or str(node.name) in ["MountainRoadbedVerges", "MountainValleyRiver"]):
				var mesh_node := node as MeshInstance3D
				meshes.append({"name": str(node.name), "inverse": mesh_node.global_transform.affine_inverse(),
					"bounds": mesh_node.mesh.get_aabb(), "faces": mesh_node.mesh.get_faces()})
	_check(meshes.size() == int(exterior.get("terrain_tiles", 0)) + 2, "Actual terrain/verge/river mesh inventory differs from its report.")
	var samples: Array[float] = []
	for interval: Vector2 in exterior.get("intervals", []):
		for i in range(ceili((interval.y - interval.x) / 34.0) + 1):
			samples.append(minf(interval.y - 0.1, interval.x + float(i) * 34.0))
	for tunnel: Dictionary in data.tunnels:
		for i in range(ceili((float(tunnel.end) - float(tunnel.start)) / 12.0) + 1):
			samples.append(minf(float(tunnel.end), float(tunnel.start) + float(i) * 12.0))
	# Outdoor terrain may overlap the cave in plan; check the entire existing
	# road too, not only the daylight interval and its portal tunnels.
	for i in range(ceili(float(world.length) / 34.0)):
		samples.append(float(i) * 34.0)
	var views: Array[Dictionary] = []
	for distance: float in samples:
		var basis: Basis = world.frame(distance)
		var player: Vector3 = world.position_at(distance)
		var camera: Vector3 = player + basis.z * 4.8 + basis.y * 2.52
		var targets: Array[Vector3] = [player + basis.y * 0.78,
			world.position_at(distance + 32.0) + world.frame(distance + 32.0).y * 0.75]
		var blocked: Array[String] = []
		for target: Vector3 in targets:
			for mesh: Dictionary in meshes:
				if _blocked(camera, target, mesh):
					blocked.append(str(mesh.name))
		_check(blocked.is_empty(), "Exterior terrain blocks the normal kart/near-road view at %.3fm: %s" % [distance, str(blocked)])
		views.append({"distance": distance, "camera": camera, "blocked_by": blocked})
	# The mandatory loop is a physical branch outside the base centreline.
	# Query the real solver geometry, including its inverted crown view.
	var loop_script: Script = load("res://scripts/games/kart_physical_loop.gd")
	_check(loop_script != null, "The actual loop geometry could not be loaded.")
	if loop_script != null:
		for index in range(17):
			var u: float = float(index) / 16.0
			var player: Vector3 = loop_script.point(world, world.loop_layout, u)
			var basis: Basis = loop_script.frame_at(world, world.loop_layout, u)
			var camera: Vector3 = player + basis.z * 4.8 + basis.y * 2.52
			var next: Vector3 = loop_script.point(world, world.loop_layout, minf(u + 0.02, 1.0))
			var blocked: Array[String] = []
			for target: Vector3 in [player + basis.y * 0.78, next + basis.y * 0.75]:
				for mesh: Dictionary in meshes:
					if _blocked(camera, target, mesh):
						blocked.append(str(mesh.name))
			_check(blocked.is_empty(), "Exterior terrain blocks the real loop at u=%.4f: %s" % [u, str(blocked)])
			views.append({"loop_u": u, "camera": camera, "blocked_by": blocked})
	var report: Dictionary = {"scope": "actual_production_mine_exterior_mesh_and_camera_geometry",
		"engine": Engine.get_version_info(), "course_revision": data.revision,
		"course_length_m": world.length, "exterior": exterior, "geometry_camera_samples": views,
		"failures": failures, "passed": failures.is_empty(), "images_captured": false,
		"played_lap": false, "visual_acceptance": false, "device_performance": false}
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	else:
		_check(false, "Could not write the actual World survey")
	world.queue_free()
	await process_frame
	if failures.is_empty():
		print("REFERENCE_MOUNTAIN_WORLD_OK")
	else:
		print("REFERENCE_MOUNTAIN_WORLD_FAILED " + JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
