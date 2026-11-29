extends SceneTree
const INVENTORY = preload("res://scripts/tests/kart_scene_render_inventory.gd")
var failures: Array[String] = []
var checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Node3D.new()
	scene.name = "InventoryFixture"
	root.add_child(scene)
	var world := Node3D.new()
	world.name = "World"
	scene.add_child(world)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.near = 0.1
	camera.far = 100.0
	camera.cull_mask = 1
	scene.add_child(camera)
	camera.make_current()
	var box := BoxMesh.new()
	var paint := StandardMaterial3D.new()
	_box(world, "Front", box, paint, Vector3(0.0, 0.0, -10.0))
	_box(world, "Behind", box, paint, Vector3(0.0, 0.0, 10.0))
	var masked := _box(world, "OtherLayer", box, paint, Vector3(0.0, 0.0, -10.0))
	masked.layers = 2
	var ranged := _box(world, "OutsideRange", box, paint, Vector3(0.0, 0.0, -20.0))
	ranged.visibility_range_end = 5.0
	var hidden := Node3D.new()
	hidden.name = "HiddenParent"
	hidden.visible = false
	world.add_child(hidden)
	_box(hidden, "HiddenChild", box, paint, Vector3(0.0, 0.0, -10.0))
	var shadow := _box(world, "OnlyShadow", box, paint, Vector3(0.0, 0.0, -10.0))
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = box
	multi.instance_count = 4
	for i in range(4):
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(float(i) - 1.5, 0.0, -10.0)))
	multi.visible_instance_count = 3
	var batch := MultiMeshInstance3D.new()
	batch.name = "Decor_box_(1, 0)"
	batch.multimesh = multi
	batch.material_override = paint
	batch.custom_aabb = AABB(Vector3(-2.0, -0.5, -10.5), Vector3(4.0, 1.0, 1.0))
	world.add_child(batch)
	var enveloping := _box(world, "BoundsContainCamera", box, paint, Vector3.ZERO)
	enveloping.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	var triangle := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0.0, 0.0), Vector3(0.5, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	triangle.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_box(world, "IndexedTriangle", triangle, paint, Vector3(1.0, 0.0, -5.0))
	var particles := GPUParticles3D.new()
	particles.name = "UnestimatedParticles"
	particles.emitting = false
	world.add_child(particles)
	await process_frame
	var before: Dictionary = _state(scene)
	var report: Dictionary = INVENTORY.capture(scene, world, camera)
	var counts: Dictionary = report.counts
	_check(counts.geometry_nodes == 10, "Every geometry node is inventoried")
	_check(counts.mesh_nodes == 8 and counts.multimesh_nodes == 1, "Mesh and MultiMesh ownership stays separate")
	_check(counts.tree_visible_nodes == 9, "Hidden parent excludes its child from tree visibility")
	_check(counts.candidate_nodes == 4, "Layer, behind-camera, distance, shadow-only and parent visibility filters")
	_check(counts.candidate_instances == 6, "MultiMesh visible_instance_count is respected")
	_check(counts.candidate_surface_slots == 4, "A MultiMesh surface is not counted as one draw per instance")
	_check(counts.candidate_base_triangles_upper_bound == 61, "Base triangle upper bound accounts for index arrays and visible instances")
	_check(report.unique_mesh_resources == 2, "Shared mesh resources are deduplicated")
	_check(report.unique_material_resources == 1, "Shared active materials are deduplicated")
	_check(report.other_geometry_node_types.get("GPUParticles3D", 0) == 1, "Particle triangles are not invented")
	_check(report.builder_groups.any(func(row: Dictionary) -> bool: return row.builder == "world/Decor_box"), "Spatial batch cells share their builder bucket")
	_check(report.largest_candidate_nodes.any(func(row: Dictionary) -> bool: return str(row.path).ends_with("BoundsContainCamera")), "An enclosing box remains conservatively visible")
	_check(_state(scene) == before, "Read-only inventory preserves every fixture transform and property")
	_check(not report.gpu_draw_attribution and not report.gpu_timing_measured and not report.device_performance_measured, "Inventory does not claim actual GPU attribution or device timing")
	var frustum: Array[Plane] = camera.get_frustum()
	var inside: Vector3 = camera.project_position(Vector2(640.0, 360.0), 50.0)
	_check(INVENTORY._bounds_in_frustum(AABB(Vector3(-0.5, -0.5, -10.5), Vector3.ONE), frustum, inside), "Front box intersects the actual camera frustum")
	_check(not INVENTORY._bounds_in_frustum(AABB(Vector3(-0.5, -0.5, 9.5), Vector3.ONE), frustum, inside), "Behind-camera box is rejected")
	_check(not INVENTORY._bounds_in_frustum(AABB(Vector3(500.0, 0.0, -10.0), Vector3.ONE), frustum, inside), "Lateral box is rejected")
	_check(INVENTORY._bounds_in_frustum(AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0), frustum, inside), "All-corners-outside does not wrongly reject a camera-enclosing volume")
	ranged.visibility_range_end_margin = 2.0
	_check(INVENTORY._in_conservative_range(ranged, 6.0), "Hysteresis margin is kept conservatively")
	_check(not INVENTORY._in_conservative_range(ranged, 8.0), "Outside the full distance margin is rejected")
	ranged.visibility_range_end = 0.0
	_check(INVENTORY._in_conservative_range(ranged, 1000.0), "Zero end range remains unlimited")
	# Material/environment evidence comes from the live resources and retains
	# override precedence. It does not evaluate a shader's fragment output.
	var water_shader := Shader.new()
	water_shader.code = "shader_type spatial; uniform vec4 deep_water : source_color = vec4(0.125, 0.25, 0.5, 1.0); uniform vec4 shallow_water : source_color = vec4(0.25, 0.5, 0.75, 1.0); uniform bool open_sea = false; void fragment() { ALBEDO = mix(deep_water.rgb, shallow_water.rgb, open_sea ? 0.25 : 0.5); }"
	var water_material := ShaderMaterial.new()
	water_material.shader = water_shader
	water_material.set_shader_parameter("deep_water", Color(0.125, 0.25, 0.5, 1.0))
	water_material.set_shader_parameter("shallow_water", Color(0.25, 0.5, 0.75, 1.0))
	water_material.set_shader_parameter("open_sea", true)
	_box(world, "ObservedWater", box, water_material, Vector3(-2.0, 0.0, -8.0))
	var atmosphere := WorldEnvironment.new()
	atmosphere.name = "WorldAtmosphere"
	atmosphere.environment = Environment.new()
	atmosphere.environment.tonemap_exposure = 0.73
	world.add_child(atmosphere)
	var sunlight := DirectionalLight3D.new()
	sunlight.name = "ObservedSun"
	sunlight.light_energy = 1.25
	world.add_child(sunlight)
	await process_frame
	var material_state_before: Dictionary = _state(scene)
	var observed: Dictionary = INVENTORY.capture(scene, world, camera)
	_check(observed.reference_water_surfaces.size() == 1, "Only actual reference water uniforms select a water descriptor")
	var water: Dictionary = observed.reference_water_surfaces[0]
	_check(str(water.path).ends_with("ObservedWater") and water.material.shader_resource == water_shader.resource_path, "Material evidence retains its actual scene node and shader resource")
	_check(water.material.water_uniforms.deep_water == [0.125, 0.25, 0.5, 1.0] and water.material.water_uniforms.open_sea == true, "Material overrides are serialized as actual numeric values")
	_check(water.material.not_declared_as_uniforms.has("roughness") and water.material.not_declared_as_uniforms.has("specular"), "Shader constants are not invented as material uniforms")
	_check(observed.active_environment.owner == "world" and is_equal_approx(float(observed.active_environment.properties.tonemap_exposure), 0.73), "World environment is recorded when the camera has no override")
	_check(observed.directional_lights.size() == 1 and is_equal_approx(float(observed.directional_lights[0].properties.light_energy), 1.25), "Actual directional light energy is recorded")
	_check(_state(scene) == material_state_before and water_material.get_shader_parameter("open_sea") == true and is_equal_approx(atmosphere.environment.tonemap_exposure, 0.73), "Material evidence leaves scene properties and live materials unchanged")
	var camera_environment := Environment.new()
	camera_environment.tonemap_exposure = 0.91
	camera.environment = camera_environment
	var camera_observed: Dictionary = INVENTORY._environment_profile(camera, world)
	_check(camera_observed.owner == "camera" and is_equal_approx(float(camera_observed.properties.tonemap_exposure), 0.91), "Camera environment overrides WorldEnvironment evidence")
	camera.environment = null
	var fallback := Environment.new()
	fallback.tonemap_exposure = 0.37
	camera.get_world_3d().fallback_environment = fallback
	atmosphere.environment = null
	await process_frame
	var fallback_observed: Dictionary = INVENTORY._environment_profile(camera, world)
	_check(fallback_observed.owner == "fallback" and is_equal_approx(float(fallback_observed.properties.tonemap_exposure), 0.37), "Fallback environment is used only without camera or world environments")
	var encoded: Variant = JSON.parse_string(JSON.stringify(observed))
	_check(encoded is Dictionary and encoded.reference_water_surfaces[0].material.water_uniforms.deep_water is Array, "Evidence serializes to JSON without opaque Color strings")
	camera.get_world_3d().fallback_environment = null
	print("SCENE_INVENTORY_REGRESSION ", JSON.stringify({"checks": checks, "failures": failures, "inventory": report}))
	scene.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("[KartSceneInventory] PASS %d checks" % checks)
		quit(0)
	else:
		print("[KartSceneInventory] FAIL ", failures)
		quit(1)


func _box(parent: Node3D, name: String, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	node.position = at
	return node


func _state(root_node: Node) -> Dictionary:
	var result: Dictionary = {}
	var nodes: Array[Node] = [root_node]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		nodes.append_array(node.get_children())
		if node is Node3D:
			var spatial: Node3D = node as Node3D
			var entry := {"transform": spatial.transform, "visible": spatial.visible, "child_count": node.get_child_count()}
			if node is GeometryInstance3D:
				var geometry: GeometryInstance3D = node as GeometryInstance3D
				entry["bounds"] = geometry.custom_aabb
				entry["layers"] = geometry.layers
				entry["material"] = geometry.material_override.get_instance_id() if geometry.material_override != null else 0
			result[str(root_node.get_path_to(node))] = entry
	return result


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		print("[KartSceneInventory] CHECK_FAIL ", message)
