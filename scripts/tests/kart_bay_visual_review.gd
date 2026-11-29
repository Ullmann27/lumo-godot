extends SceneTree
## Component art review only. Gameplay collision, course and lap acceptance
## continue to use the production runtime fixtures in the main QA workflow.
const VISUALS = preload("res://scripts/games/kart_reference_bay_visuals.gd")
const SPARKS = preload("res://scripts/games/kart_tyre_sparks.gd")

class RigWorld extends Node3D:
	func frame(_distance: float) -> Basis:
		return Basis.IDENTITY
	func position_at(_distance: float, _lane: float = 0.0) -> Vector3:
		return Vector3.ZERO

var records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := RigWorld.new()
	root.add_child(world)
	var shark: Dictionary = VISUALS.create_shark(world)
	var shape_stats: Dictionary = _inspect(shark.body)
	var result: Dictionary = {"scope": "render component geometry; no gameplay acceptance",
		"engine": Engine.get_version_info(), "shark": shape_stats,
		"mouth_center": shark.mouth.position,
		"mouth_radii": VISUALS.MOUTH_RADII}
	var valid: bool = shape_stats.invalid_values == 0 and shape_stats.triangles < 16000
	valid = valid and shark.mouth.position.is_equal_approx(Vector3(0.0, 2.0, 1.35))
	var body_mesh: ArrayMesh = shark.body.get_node("ContinuousSharkSkin").mesh
	var body_arrays: Array = body_mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = body_arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = body_arrays[Mesh.ARRAY_NORMAL]
	var outward: int = 0
	var inward: int = 0
	for index in range(vertices.size()):
		var radial: Vector3 = vertices[index] - Vector3(0.0, 0.2, -0.28)
		if normals[index].dot(radial) > 0.01:
			outward += 1
		elif normals[index].dot(radial) < -0.01:
			inward += 1
	result.body_outward_vertices = outward
	result.body_inward_vertices = inward
	valid = valid and inward == 0 and outward > 1000
	var cavity: ArrayMesh = shark.mouth.get_node("MouthCavity").mesh
	var cavity_arrays: Array = cavity.surface_get_arrays(0)
	var cavity_normals: PackedVector3Array = cavity_arrays[Mesh.ARRAY_NORMAL]
	var mouth_front: int = 0
	for normal: Vector3 in cavity_normals:
		if normal.z > 0.20:
			mouth_front += 1
	result.mouth_front_vertices = mouth_front
	valid = valid and mouth_front == cavity_normals.size()
	var ring: Node3D = VISUALS.build_fire_ring(world, {"ring_distance": 0.0,
		"ring_height": 7.2, "ring_radius": 5.0, "sea_level": -2.5})
	var ring_stats: Dictionary = _inspect(ring)
	result.ring = ring_stats
	valid = valid and ring_stats.invalid_values == 0 and ring_stats.triangles < 11000
	var metal: TorusMesh = ring.get_node("SharkBayFireRing").mesh
	result.clear_aperture_radius = metal.inner_radius
	valid = valid and is_equal_approx(metal.inner_radius, 5.0)
	for step in range(300):
		var seconds: float = float(step) / 60.0
		VISUALS.animate_shark(shark.body, seconds, {"rise": absf(sin(seconds))})
		VISUALS.advance_fire(world, seconds)
		valid = valid and shark.mouth.position.is_equal_approx(Vector3(0.0, 2.0, 1.35))
	result.geometry_contract = "PASS" if valid else "FAIL"
	var directory: String = OS.get_environment("LUMO_BAY_REVIEW_DIR")
	if directory.is_empty():
		directory = "user://bay-visual-review"
	DirAccess.make_dir_recursive_absolute(directory)
	var out := FileAccess.open(directory.path_join("component_geometry.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify(result, "\t"))
	out.close()
	print("BAY_COMPONENT_GEOMETRY ", JSON.stringify(result))
	if not valid:
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		quit(0)
		return
	_setup_environment(world)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.fov = 48.0
	ring.visible = false
	for view: Dictionary in [
		{"name": "shark_front", "camera": Vector3(0.0, 3.5, 16.0), "target": Vector3(0.0, 0.5, 0.0)},
		{"name": "shark_quarter", "camera": Vector3(10.5, 4.7, 13.0), "target": Vector3(0.0, 0.4, 0.0)},
		{"name": "shark_side", "camera": Vector3(15.0, 3.8, 2.4), "target": Vector3(0.0, 0.3, 0.0)}]:
		camera.position = view.camera
		camera.look_at(view.target, Vector3.UP)
		VISUALS.animate_shark(shark.body, 3.4, {"rise": 0.9})
		await _capture(directory, str(view.name))
	ring.visible = true
	shark.body.position = Vector3(0.0, -1.0, -3.0)
	VISUALS.advance_fire(world, 3.4)
	camera.position = Vector3(13.0, 7.2, 35.0)
	camera.look_at(Vector3(0.0, 6.0, 0.0), Vector3.UP)
	await _capture(directory, "fire_ring_approach")
	ring.visible = false
	shark.body.visible = false
	var floor_node: MeshInstance3D = world.get_node("ReviewFloor")
	floor_node.position.y = -0.02
	var floor_material: StandardMaterial3D = floor_node.material_override
	floor_material.albedo_color = Color("172839")
	camera.position = Vector3(0.65, 0.60, 1.25)
	camera.look_at(Vector3(0.0, 0.04, 0.10), Vector3.UP)
	var spark_nodes: Array[MeshInstance3D] = []
	for side: float in [-1.0, 1.0]:
		var sparks: MeshInstance3D = SPARKS.create(world, Vector3(side * 0.18, 0.015, 0.0), Color("60ceff"))
		sparks.visible = true
		spark_nodes.append(sparks)
	for tier in range(3):
		for sparks: MeshInstance3D in spark_nodes:
			SPARKS.set_tier(sparks, tier)
			SPARKS.update(sparks, 0.483, 32.0, 0.65, false)
		await _capture(directory, "tyre_sparks_tier%d" % tier)
	var manifest := FileAccess.open(directory.path_join("render_manifest.json"), FileAccess.WRITE)
	manifest.store_string(JSON.stringify({"scope": "component visual review only",
		"engine": Engine.get_version_info(), "renderer": RenderingServer.get_current_rendering_method(),
		"lighting": {"kind": "neutral component rig v2", "ambient": 0.30, "sun": 0.75, "fill": 0.18},
		"head_sha": OS.get_environment("GITHUB_SHA"), "resolution": [1280, 720],
		"frames": records, "device_performance": "NOT_MEASURED"}, "\t"))
	manifest.close()
	print("BAY_COMPONENT_RENDER_OK frames=", records.size())
	quit(0)


func _inspect(node: Node) -> Dictionary:
	var result: Dictionary = {"mesh_instances": 0, "triangles": 0, "invalid_values": 0}
	if node is MeshInstance3D and node.mesh != null:
		result.mesh_instances += 1
		for surface in range(node.mesh.get_surface_count()):
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			result.triangles += indices.size() / 3 if not indices.is_empty() else vertices.size() / 3
			for vertex: Vector3 in vertices:
				if not vertex.is_finite():
					result.invalid_values += 1
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for normal: Vector3 in normals:
				if not normal.is_finite() or normal.length_squared() < 0.2:
					result.invalid_values += 1
	elif node is MultiMeshInstance3D and node.multimesh != null:
		result.mesh_instances += 1
		var arrays: Array = node.multimesh.mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		result.triangles += indices.size() / 3 * node.multimesh.instance_count
	for child: Node in node.get_children():
		var child_stats: Dictionary = _inspect(child)
		for key: String in result:
			result[key] += child_stats[key]
	return result


func _setup_environment(parent: Node3D) -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("7ab5d4")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d2dfdf")
	environment.ambient_light_energy = 0.30
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	parent.add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -26.0, 0.0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	parent.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-22.0, 138.0, 0.0)
	fill.light_color = Color("bedff6")
	fill.light_energy = 0.18
	parent.add_child(fill)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(120.0, 100.0)
	var floor_node := MeshInstance3D.new()
	floor_node.name = "ReviewFloor"
	floor_node.mesh = floor_mesh
	floor_node.position.y = -4.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("21545e")
	material.roughness = 0.46
	floor_node.material_override = material
	parent.add_child(floor_node)


func _capture(directory: String, frame_name: String) -> void:
	for frame in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	var path: String = directory.path_join(frame_name + ".png")
	var error: Error = picture.save_png(path)
	assert(error == OK, "Cannot save component review frame")
	records.append({"name": frame_name, "file": path.get_file(),
		"width": picture.get_width(), "height": picture.get_height(),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)})
