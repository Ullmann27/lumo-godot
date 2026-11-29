extends RefCounted
## Read-only scene inventory at an already rendered capture pose.
## Frustum candidates are conservative world-space AABBs. This is not a
## RenderingServer draw-call attribution, automatic-LOD query or GPU timer.


static func capture(scene: Node, world: Node3D, camera: Camera3D) -> Dictionary:
	var groups: Dictionary = {}
	var meshes: Dictionary = {}
	var materials: Dictionary = {}
	var rows: Array[Dictionary] = []
	var others: Dictionary = {}
	var water_surfaces: Array[Dictionary] = []
	var directional_lights: Array[Dictionary] = []
	var planes: Array[Plane] = camera.get_frustum()
	var screen: Vector2 = Vector2(camera.get_viewport().get_visible_rect().size) * 0.5
	var interior: Vector3 = camera.project_position(screen, (camera.near + camera.far) * 0.5)
	var nodes: Array[Node] = [scene]
	var counts := {"geometry_nodes": 0, "mesh_nodes": 0, "multimesh_nodes": 0,
		"tree_visible_nodes": 0, "candidate_nodes": 0, "candidate_surface_slots": 0,
		"candidate_instances": 0, "candidate_base_triangles_upper_bound": 0}
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		nodes.append_array(node.get_children())
		if node is DirectionalLight3D:
			var light: DirectionalLight3D = node as DirectionalLight3D
			directional_lights.append({"path": str(scene.get_path_to(light)),
				"tree_visible": light.is_visible_in_tree(), "rotation_radians": _vector(light.global_rotation),
				"properties": _selected_properties(light, ["light_color", "light_energy", "light_indirect_energy",
					"light_cull_mask", "shadow_enabled", "shadow_bias", "shadow_normal_bias",
					"directional_shadow_max_distance"])})
		if not node is GeometryInstance3D:
			continue
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		counts.geometry_nodes += 1
		var tree_visible: bool = geometry.is_visible_in_tree()
		if tree_visible:
			counts.tree_visible_nodes += 1
		var mesh: Mesh
		var instances: int = 1
		var kind: String = "mesh"
		if geometry is MeshInstance3D:
			mesh = (geometry as MeshInstance3D).mesh
			counts.mesh_nodes += 1
		elif geometry is MultiMeshInstance3D:
			var multi: MultiMesh = (geometry as MultiMeshInstance3D).multimesh
			counts.multimesh_nodes += 1
			kind = "multimesh"
			if multi != null:
				mesh = multi.mesh
				instances = multi.instance_count if multi.visible_instance_count < 0 else mini(multi.instance_count, multi.visible_instance_count)
		else:
			var type: String = geometry.get_class()
			others[type] = int(others.get(type, 0)) + 1
			continue
		if mesh == null:
			continue
		var mesh_id: int = mesh.get_instance_id()
		if not meshes.has(mesh_id):
			meshes[mesh_id] = _mesh_counts(mesh)
		var info: Dictionary = meshes[mesh_id]
		var local_bounds: AABB = geometry.custom_aabb
		if local_bounds == AABB():
			local_bounds = geometry.get_aabb()
		local_bounds = local_bounds.grow(geometry.extra_cull_margin)
		var bounds: AABB = geometry.global_transform * local_bounds
		var metres: float = camera.global_position.distance_to(bounds.get_center())
		var in_layers: bool = (geometry.layers & camera.cull_mask) != 0
		var in_frustum: bool = _bounds_in_frustum(bounds, planes, interior)
		var in_range: bool = _in_conservative_range(geometry, metres)
		var surface_visible: bool = geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var candidate: bool = tree_visible and in_layers and in_frustum and in_range and surface_visible and instances > 0
		var bucket: String = _builder_group(scene, world, node)
		if not groups.has(bucket):
			groups[bucket] = {"builder": bucket, "mesh_nodes": 0, "multimesh_nodes": 0,
				"tree_visible_nodes": 0, "candidate_nodes": 0, "candidate_instances": 0,
				"candidate_surface_slots": 0, "candidate_base_triangles_upper_bound": 0,
				"candidate_shadow_casting_nodes": 0, "mesh_ids": {}, "material_ids": {}}
		var group: Dictionary = groups[bucket]
		group[kind + "_nodes"] = int(group[kind + "_nodes"]) + 1
		group.mesh_ids[mesh_id] = true
		if tree_visible:
			group.tree_visible_nodes += 1
		var material_ids: Array[int] = []
		for surface in range(mesh.get_surface_count()):
			var material: Material = geometry.material_override
			if geometry is MeshInstance3D:
				material = (geometry as MeshInstance3D).get_active_material(surface)
			elif material == null:
				material = mesh.surface_get_material(surface)
			_add_material(material, materials, group.material_ids, material_ids)
		_add_material(geometry.material_overlay, materials, group.material_ids, material_ids)
		for material_id: int in material_ids:
			var descriptor: Dictionary = materials[material_id]
			if descriptor.has("water_uniforms"):
				water_surfaces.append({"path": str(scene.get_path_to(node)), "builder": bucket,
					"tree_visible": tree_visible, "conservative_frustum_candidate": candidate,
					"material": descriptor.duplicate(true)})
		if not candidate:
			continue
		var triangles: int = int(info.base_triangles) * instances
		counts.candidate_nodes += 1
		counts.candidate_instances += instances
		counts.candidate_surface_slots += int(info.surfaces)
		counts.candidate_base_triangles_upper_bound += triangles
		group.candidate_nodes += 1
		group.candidate_instances += instances
		group.candidate_surface_slots += int(info.surfaces)
		group.candidate_base_triangles_upper_bound += triangles
		if geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			group.candidate_shadow_casting_nodes += 1
		rows.append({"path": str(scene.get_path_to(node)), "builder": bucket, "kind": kind,
			"mesh_resource": mesh.resource_path, "instances": instances, "surfaces": info.surfaces,
			"base_triangles_upper_bound": triangles, "unknown_primitive_surfaces": info.unknown_primitive_surfaces,
			"unique_active_materials": material_ids.size(), "shadow_mode": geometry.cast_shadow,
			"distance_to_bounds_center_m": metres, "bounds_position": _vector(bounds.position),
			"bounds_size": _vector(bounds.size), "layer_mask": geometry.layers,
			"visibility_range_begin_m": geometry.visibility_range_begin,
			"visibility_range_end_m": geometry.visibility_range_end})
	var grouped: Array[Dictionary] = []
	for group: Dictionary in groups.values():
		group.unique_mesh_resources = group.mesh_ids.size()
		group.unique_material_resources = group.material_ids.size()
		group.erase("mesh_ids")
		group.erase("material_ids")
		grouped.append(group)
	grouped.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.candidate_base_triangles_upper_bound) > int(b.candidate_base_triangles_upper_bound))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.base_triangles_upper_bound) > int(b.base_triangles_upper_bound))
	var material_types: Dictionary = {}
	for material: Dictionary in materials.values():
		material_types[material.type] = int(material_types.get(material.type, 0)) + 1
	return {"schema": 2, "scope": "read_only_scene_at_captured_gameplay_pose",
		"engine": Engine.get_version_info(), "camera_path": str(scene.get_path_to(camera)),
		"camera_position": _vector(camera.global_position), "camera_cull_mask": camera.cull_mask,
		"counts": counts, "builder_groups": grouped, "largest_candidate_nodes": rows.slice(0, 60),
		"unique_mesh_resources": meshes.size(), "unique_material_resources": materials.size(),
		"material_types": material_types, "other_geometry_node_types": others,
		"reference_water_surfaces": water_surfaces, "active_environment": _environment_profile(camera, world),
		"directional_lights": directional_lights, "renderer": RenderingServer.get_current_rendering_method(),
		"gpu_draw_attribution": false, "gpu_timing_measured": false, "device_performance_measured": false,
		"limitations": ["Conservative bounds candidates; renderer occlusion and visibility dependencies are not queried.",
			"Base mesh triangles are upper bounds; the renderer may select automatic mesh LODs.",
			"A MultiMesh bound includes every visible instance; this is not per-instance occlusion.",
			"Material overlays, next passes and shadow passes are not estimated as draw calls.",
			"Particles, labels and sprite geometry are counted separately without guessed triangle totals."]}


static func _mesh_counts(mesh: Mesh) -> Dictionary:
	var triangles: int = 0
	var unknown: int = 0
	for surface in range(mesh.get_surface_count()):
		var entries: int = 0
		var primitive: int = Mesh.PRIMITIVE_TRIANGLES
		if mesh is ArrayMesh:
			var arrays: ArrayMesh = mesh as ArrayMesh
			entries = arrays.surface_get_array_index_len(surface)
			if entries == 0:
				entries = arrays.surface_get_array_len(surface)
			primitive = arrays.surface_get_primitive_type(surface)
		elif mesh is PrimitiveMesh:
			var arrays: Array = mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			entries = indices.size() if not indices.is_empty() else vertices.size()
		else:
			unknown += 1
			continue
		if primitive == Mesh.PRIMITIVE_TRIANGLES:
			triangles += floori(float(entries) / 3.0)
		elif primitive == Mesh.PRIMITIVE_TRIANGLE_STRIP:
			triangles += maxi(0, entries - 2)
		else:
			unknown += 1
	return {"surfaces": mesh.get_surface_count(), "base_triangles": triangles,
		"unknown_primitive_surfaces": unknown}


static func _bounds_in_frustum(bounds: AABB, planes: Array[Plane], interior: Vector3) -> bool:
	for plane: Plane in planes:
		var sign_to_interior: float = 1.0 if plane.distance_to(interior) >= 0.0 else -1.0
		var all_outside: bool = true
		for corner in range(8):
			if plane.distance_to(bounds.get_endpoint(corner)) * sign_to_interior >= -0.0001:
				all_outside = false
				break
		if all_outside:
			return false
	return true


static func _in_conservative_range(node: GeometryInstance3D, distance_m: float) -> bool:
	var begin: float = maxf(0.0, node.visibility_range_begin - node.visibility_range_begin_margin)
	var end: float = node.visibility_range_end + node.visibility_range_end_margin
	return distance_m >= begin and (node.visibility_range_end == 0.0 or distance_m <= end)


static func _builder_group(scene: Node, world: Node3D, node: Node) -> String:
	var root: Node = node
	while root.get_parent() != null and root.get_parent() != scene and root.get_parent() != world:
		root = root.get_parent()
	var key: String = str(root.name)
	if key.begins_with("Decor_"):
		var cell: int = key.find("_(")
		if cell >= 0:
			var close: int = key.find(")", cell)
			if close >= 0:
				key = key.substr(0, cell) + key.substr(close + 1)
	return ("world/" if root.get_parent() == world else "scene/") + key


static func _add_material(material: Material, catalogue: Dictionary, group: Dictionary, node_ids: Array[int]) -> void:
	if material == null:
		return
	var id: int = material.get_instance_id()
	if not catalogue.has(id):
		catalogue[id] = _material_description(material)
	group[id] = true
	if id not in node_ids:
		node_ids.append(id)


static func _material_description(material: Material) -> Dictionary:
	var result := {"type": material.get_class(), "resource_path": material.resource_path}
	if not material is ShaderMaterial:
		return result
	var shader_material: ShaderMaterial = material as ShaderMaterial
	if shader_material.shader == null:
		return result
	result["shader_resource"] = shader_material.shader.resource_path
	var uniforms: Dictionary = {}
	for property: Dictionary in shader_material.shader.get_shader_uniform_list():
		uniforms[str(property.name)] = true
	# Restrict material values to the actual reference water contract. Other
	# shaders and textures are not serialized into the diagnostic sidecar.
	if not uniforms.has("deep_water") or not uniforms.has("shallow_water"):
		return result
	var values: Dictionary = {}
	var missing: Array[String] = []
	for key: String in ["deep_water", "shallow_water", "open_sea", "roughness", "specular"]:
		if uniforms.has(key):
			values[key] = _json_value(shader_material.get_shader_parameter(key))
		else:
			missing.append(key)
	result["water_uniforms"] = values
	result["not_declared_as_uniforms"] = missing
	result["color_encoding"] = "Godot Color RGBA values returned by the material; no extra color-space conversion"
	return result


static func _environment_profile(camera: Camera3D, world: Node3D) -> Dictionary:
	var runtime_world: World3D = camera.get_world_3d()
	var environment: Environment = camera.environment
	var owner: String = "camera"
	if environment == null:
		environment = runtime_world.environment
		owner = "world"
	if environment == null:
		environment = runtime_world.fallback_environment
		owner = "fallback"
	var result := {"owner": owner if environment != null else "none",
		"declared_reference_profile": world.get_meta("reference_lighting_profile", {}).duplicate(true)}
	if environment != null:
		result["resource_path"] = environment.resource_path
		result["properties"] = _selected_properties(environment, [
			"background_mode", "background_color", "background_energy_multiplier", "reflected_light_source",
			"ambient_light_source", "ambient_light_color", "ambient_light_energy", "ambient_light_sky_contribution",
			"tonemap_mode", "tonemap_exposure", "tonemap_white", "glow_enabled",
			"adjustment_enabled", "adjustment_brightness", "adjustment_contrast", "adjustment_saturation",
			"fog_enabled", "fog_density", "fog_light_color", "fog_light_energy",
			"fog_sun_scatter", "fog_aerial_perspective", "fog_sky_affect"])
		if environment.sky != null and environment.sky.sky_material != null:
			var sky_material: Material = environment.sky.sky_material
			result["sky_material"] = {"type": sky_material.get_class(), "resource_path": sky_material.resource_path,
				"properties": _selected_properties(sky_material, [
					"sky_top_color", "sky_horizon_color", "sky_curve", "sky_energy_multiplier",
					"ground_bottom_color", "ground_horizon_color", "ground_curve", "ground_energy_multiplier",
					"sun_angle_max", "sun_curve"])}
	var attributes: CameraAttributes = camera.attributes
	var attribute_owner: String = "camera"
	if attributes == null:
		attributes = runtime_world.camera_attributes
		attribute_owner = "world"
	result["camera_attributes_owner"] = attribute_owner if attributes != null else "none"
	if attributes != null:
		result["camera_attributes"] = {"type": attributes.get_class(), "resource_path": attributes.resource_path,
			"properties": _selected_properties(attributes, [
				"exposure_multiplier", "exposure_sensitivity", "auto_exposure_enabled",
				"auto_exposure_scale", "auto_exposure_speed", "dof_blur_far_enabled", "dof_blur_near_enabled"])}
	return result


static func _selected_properties(object: Object, keys: Array) -> Dictionary:
	var available: Dictionary = {}
	for property: Dictionary in object.get_property_list():
		available[str(property.name)] = true
	var values: Dictionary = {}
	for key: String in keys:
		if available.has(key):
			values[key] = _json_value(object.get(key))
	return values


static func _json_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_COLOR:
			var color: Color = value
			return [color.r, color.g, color.b, color.a]
		TYPE_VECTOR2:
			var point: Vector2 = value
			return [point.x, point.y]
		TYPE_VECTOR3:
			return _vector(value)
		TYPE_VECTOR4:
			var point: Vector4 = value
			return [point.x, point.y, point.z, point.w]
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_NIL:
			return value
		_:
			return {"unserialized_variant_type": type_string(typeof(value))}


static func _vector(point: Vector3) -> Array[float]:
	return [point.x, point.y, point.z]
