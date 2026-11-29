extends SceneTree
## Build the actual mine once. Probe its shared render/collision rock against
## unchanged camera transforms recorded during the 81b production-engine run.
## This is geometry validation; it does not claim a new rendered frame or FPS.
const WORLD = preload("res://scripts/games/kart_world.gd")
const QUALITY = preload("res://scripts/systems/render/lumo_quality.gd")
const FIXTURE: String = "res://docs/quality_refresh/evidence/mine_81b_cavern_camera_probes.json"
var output: String = "/tmp/lumo-cavern-enclosure-world.json"
var failures: Array[String] = []
var checks: int = 0


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			output = argument.trim_prefix("--report=")
	call_deferred("_run")


func _run() -> void:
	var report: Dictionary = {"scope": "ACTUAL_WORLD_CAVERN_GEOMETRY",
		"actual_world_build_completed": false, "new_rendered_frames": false,
		"visual_acceptance": false, "device_measurement": false, "cameras": []}
	var fixture: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not fixture is Dictionary or not fixture.has("cameras"):
		_check(false, "Recorded camera fixture must parse")
		_finish(report)
		return
	_check(fixture.cameras.size() == 6, "Six original camera transforms are present")
	var world := WORLD.new()
	root.add_child(world)
	await world.build(false, "tiefenrausch", false, false)
	report.actual_world_build_completed = true
	_check(absf(float(world.length) - float(fixture.course_length_m)) < 0.01,
		"Pinned camera probes still belong to this unchanged mine route")
	var shell: MeshInstance3D = world.get_node_or_null("GreatMineCavern")
	var body: StaticBody3D = world.get_node_or_null("GreatMineCavernCollision")
	if shell == null or body == null:
		_check(false, "Actual mine shell has both render and collision nodes")
		_finish(report)
		return
	var faces: PackedVector3Array = shell.mesh.get_faces()
	var shape: CollisionShape3D = body.get_child(0) as CollisionShape3D
	_check(shape != null and shape.shape is ConcavePolygonShape3D,
		"Actual mine collision uses the emitted triangle shell")
	if shape != null and shape.shape is ConcavePolygonShape3D:
		_check(faces == (shape.shape as ConcavePolygonShape3D).get_faces(),
			"Every visible rock triangle is the same physical triangle")
	report.shell_triangles = faces.size() / 3
	# A disjoint-clip regression previously produced 180k needless triangles.
	# This budget is for this bounded shell, not a claim about device speed.
	_check(faces.size() / 3 <= 12000, "Bounded mine shell stays within 12000 triangles")
	var closure: Dictionary = world.get_meta("reference_cavern_closure", {})
	_check(not closure.is_empty(), "Actual builder reported the authored rock closure")
	report.closure = closure
	var shells: Array = []
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		# Include the real opaque driving deck. Rays through a jump's gap can
		# be hidden by its rising ramp before reaching distant rock; ignoring
		# that ramp would incorrectly classify occupied pixels as sky.
		if str(node.name) not in ["GreatMineCavern", "SharedSpiralChamberWalls", "SharedSpiralChamberRoof", "Asphalt", "LoopDeck"] and not str(node.name).begins_with("MineTunnel") and not str(node.name).begins_with("TrackRamp_"):
			continue
		var item := node as MeshInstance3D
		var triangles: PackedVector3Array = item.mesh.get_faces()
		for index in range(triangles.size()):
			triangles[index] = item.global_transform * triangles[index]
		shells.append({"name": str(item.name), "faces": triangles,
			"bounds": item.global_transform * item.get_aabb()})
	var profile_far: Dictionary = {}
	for profile: String in ["low", "medium", "high"]:
		profile_far[profile] = float(QUALITY.budget(profile).camera_far)
	report.actual_profile_far_m = profile_far
	var remaining_reduced_profile_rays: int = 0
	for camera: Dictionary in fixture.cameras:
		var row: Dictionary = _camera_rays(camera, shells, profile_far)
		report.cameras.append(row)
		_check(int(row.open_rays) == 0, str(camera.name) + ": every sampled view reaches real rock or opaque road")
		_check(int(row.clipped.high) == 0, str(camera.name) + ": opaque scene geometry is inside the actual high-profile far plane")
		remaining_reduced_profile_rays += int(row.clipped.low) + int(row.clipped.medium)
	report.reduced_profile_enclosure_complete = remaining_reduced_profile_rays == 0
	report.reduced_profile_remaining_rays = remaining_reduced_profile_rays
	report.source_commit = fixture.source_commit
	report.source_run_id = fixture.source_run_id
	world.queue_free()
	await process_frame
	_finish(report)


func _camera_rays(camera: Dictionary, shells: Array, profile_far: Dictionary) -> Dictionary:
	var origin: Vector3 = _vector(camera.origin)
	var right: Vector3 = _vector(camera.right)
	var up: Vector3 = _vector(camera.up)
	var forward: Vector3 = -_vector(camera.back)
	var tangent: float = tan(deg_to_rad(float(camera.fov)) * 0.5)
	var clipped: Dictionary = {"low": 0, "medium": 0, "high": 0}
	var open: int = 0
	var maximum_depth: float = 0.0
	for yy in range(17):
		for xx in range(31):
			var x: float = lerpf(-0.985, 0.985, float(xx) / 30.0)
			var y: float = lerpf(-0.985, 0.985, float(yy) / 16.0)
			var direction: Vector3 = (forward + right * x * tangent * 16.0 / 9.0 + up * y * tangent).normalized()
			var point: Variant = _nearest(origin, origin + direction * 10000.0, shells)
			if point == null:
				open += 1
				continue
			var depth: float = ((point as Vector3) - origin).dot(forward)
			maximum_depth = maxf(maximum_depth, depth)
			for profile: String in clipped:
				if depth > float(profile_far[profile]):
					clipped[profile] += 1
	return {"name": camera.name, "rays": 527, "open_rays": open,
		"clipped": clipped, "maximum_opaque_depth_m": maximum_depth}


func _nearest(a: Vector3, b: Vector3, shells: Array) -> Variant:
	var nearest: Variant = null
	var best: float = INF
	for item: Dictionary in shells:
		var bounds: AABB = item.bounds
		if not bounds.intersects_segment(a, b) and not bounds.has_point(a):
			continue
		var faces: PackedVector3Array = item.faces
		for index in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(a, b,
				faces[index], faces[index + 1], faces[index + 2])
			if hit != null and a.distance_squared_to(hit) < best:
				best = a.distance_squared_to(hit)
				nearest = hit
	return nearest


func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("[CavernEnclosure] FAIL: ", message)


func _finish(report: Dictionary) -> void:
	report.engine = Engine.get_version_info().string
	report.checks = checks
	report.failures = failures
	report.high_profile_geometry_passed = failures.is_empty()
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		_check(false, "Unable to save actual-world enclosure report")
	else:
		file.store_string(JSON.stringify(report, "\t"))
	print("CAVERN_ENCLOSURE_WORLD checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
