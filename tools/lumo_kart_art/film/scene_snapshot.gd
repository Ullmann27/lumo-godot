extends RefCounted
## CPU film transfer of actual visible geometry. This is an authoring snapshot,
## not a native raster or a replacement for any fleet/driver quality gate.
## The GLTF exporter drops MultiMesh colors and cannot export ShaderMaterial;
## those cases are transferred explicitly and listed in the receipt.

var failures: Array[String] = []
var material_rows: Array[Dictionary] = []
var mesh_rows: Array[Dictionary] = []
var unsupported_nodes: Array[Dictionary] = []
var node_count := 0
var instance_count := 0
var skinned_vertices := 0
var triangle_count := 0
var _mesh_cache := {}
var _material_cache := {}
var _target: Node3D
var _root: Node3D


func build(source: Node3D) -> Node3D:
	_root = source
	_target = Node3D.new()
	_target.name = "OriginalLumoFilmSnapshot"
	_walk(source)
	return _target


func _fail(message: String) -> void:
	failures.append(message)
	push_error("[KartFilmSnapshot] " + message)


func _walk(node: Node) -> void:
	if node is Node3D and not node.is_visible_in_tree():
		return
	if node is MeshInstance3D and node.mesh != null:
		_emit_mesh(node, node.mesh, node.global_transform, Color.WHITE, str(_root.get_path_to(node)))
	elif node is MultiMeshInstance3D and node.multimesh != null:
		var multi: MultiMesh = node.multimesh
		if multi.transform_format != MultiMesh.TRANSFORM_3D or multi.mesh == null:
			_fail("Unsupported MultiMesh format at " + str(node.get_path()))
		elif multi.use_custom_data:
			_fail("Explicit custom-data translation required at " + str(node.get_path()))
		else:
			var count: int = multi.instance_count if multi.visible_instance_count < 0 else mini(multi.instance_count, multi.visible_instance_count)
			for index in range(count):
				var color := multi.get_instance_color(index) if multi.use_colors else Color.WHITE
				_emit_mesh(node, multi.mesh, node.global_transform * multi.get_instance_transform(index), color,
					str(_root.get_path_to(node)) + "/instance_%d" % index)
				instance_count += 1
	elif node is Light3D:
		var light: Light3D = node.duplicate(0) as Light3D
		light.transform = node.global_transform
		_target.add_child(light)
	elif node is GPUParticles3D or node is CPUParticles3D or node is Label3D or node is Sprite3D:
		unsupported_nodes.append({"path": str(_root.get_path_to(node)), "class": node.get_class()})
	for child in node.get_children():
		_walk(child)


func _emit_mesh(owner_node: GeometryInstance3D, source: Mesh, world: Transform3D, color: Color, path: String) -> void:
	var skin_owner := owner_node as MeshInstance3D
	var skinned: bool = skin_owner != null and skin_owner.skin != null
	var materials: Array[Material] = []
	var material_ids: Array[int] = []
	for surface in range(source.get_surface_count()):
		var material: Material = skin_owner.get_active_material(surface) if skin_owner != null else owner_node.material_override
		if material == null:
			material = source.surface_get_material(surface)
		var transferred_material: Material = _material(material, color, path)
		materials.append(transferred_material)
		material_ids.append(transferred_material.get_instance_id())
	var cache_key := str(source.get_instance_id()) + ":" + str(material_ids)
	var transferred: ArrayMesh
	if not skinned and _mesh_cache.has(cache_key):
		transferred = _mesh_cache[cache_key]
	else:
		transferred = ArrayMesh.new()
		var shaped: Mesh = source
		if skin_owner != null and skin_owner.get_blend_shape_count() > 0:
			shaped = skin_owner.bake_mesh_from_current_blend_shape_mix()
			if shaped == null:
				_fail("Actual blend-shape bake failed: " + path)
				return
		var skeleton: Skeleton3D
		var binds: Array[Transform3D] = []
		if skinned:
			skeleton = skin_owner.get_node_or_null(skin_owner.skeleton) as Skeleton3D
			if skeleton == null:
				_fail("Missing live skeleton: " + path)
				return
			for bind in range(skin_owner.skin.get_bind_count()):
				var bone := skin_owner.skin.get_bind_bone(bind)
				if bone < 0:
					bone = skeleton.find_bone(skin_owner.skin.get_bind_name(bind))
				if bone < 0 or bone >= skeleton.get_bone_count():
					_fail("Unresolved original skin bind: " + path)
					return
				binds.append(skeleton.get_bone_global_pose(bone) * skin_owner.skin.get_bind_pose(bind))
			world = skeleton.global_transform
		for surface in range(shaped.get_surface_count()):
			if shaped is ArrayMesh and shaped.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				_fail("Nontriangle original surface needs explicit transfer: " + path)
				continue
			var arrays: Array = shaped.surface_get_arrays(surface).duplicate(true)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if skinned:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
				var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				if vertices.is_empty() or joints.size() != weights.size() or joints.size() % vertices.size() != 0:
					_fail("Invalid actual skin layout: " + path)
					return
				var stride: int = joints.size() / vertices.size()
				for vertex in range(vertices.size()):
					var posed := Vector3.ZERO
					var normal := Vector3.ZERO
					var tangent := Vector3.ZERO
					var total := 0.0
					for influence in range(stride):
						var offset := vertex * stride + influence
						var weight := weights[offset]
						if weight <= 0.0:
							continue
						var joint := joints[offset]
						if joint < 0 or joint >= binds.size():
							_fail("Skin joint outside actual bind table: " + path)
							return
						var pose: Transform3D = binds[joint]
						posed += (pose * vertices[vertex]) * weight
						if normals.size() == vertices.size():
							normal += (pose.basis * normals[vertex]) * weight
						if tangents.size() == vertices.size() * 4:
							tangent += (pose.basis * Vector3(tangents[vertex * 4], tangents[vertex * 4 + 1], tangents[vertex * 4 + 2])) * weight
						total += weight
					if absf(total - 1.0) > 0.002:
						_fail("Original skin weights do not sum to one: " + path)
						return
					vertices[vertex] = posed
					if normals.size() == vertices.size():
						normals[vertex] = normal.normalized()
					if tangents.size() == vertices.size() * 4:
						tangent = tangent.normalized()
						tangents[vertex * 4] = tangent.x
						tangents[vertex * 4 + 1] = tangent.y
						tangents[vertex * 4 + 2] = tangent.z
				arrays[Mesh.ARRAY_VERTEX] = vertices
				arrays[Mesh.ARRAY_NORMAL] = normals if not normals.is_empty() else null
				arrays[Mesh.ARRAY_TANGENT] = tangents if not tangents.is_empty() else null
				arrays[Mesh.ARRAY_BONES] = null
				arrays[Mesh.ARRAY_WEIGHTS] = null
				skinned_vertices += vertices.size()
			transferred.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			transferred.surface_set_material(transferred.get_surface_count() - 1, materials[surface])
			triangle_count += (indices.size() if not indices.is_empty() else vertices.size()) / 3
			mesh_rows.append({"path": path, "surface": surface, "vertices": vertices.size(),
				"indices_sha256": _hash(indices.to_byte_array()), "uv_sha256": _array_hash(arrays[Mesh.ARRAY_TEX_UV]),
				"positions_sha256": _hash(vertices.to_byte_array()), "skinned": skinned,
				"source": source.resource_path})
		if not skinned:
			_mesh_cache[cache_key] = transferred
	var instance := MeshInstance3D.new()
	instance.name = "FilmMesh%06d" % node_count
	instance.mesh = transferred
	instance.transform = world
	instance.cast_shadow = owner_node.cast_shadow
	instance.set_meta("original_path", path)
	_target.add_child(instance)
	node_count += 1


func _material(source: Material, instance_color: Color, path: String) -> Material:
	if source == null:
		_fail("Missing original surface material: " + path)
		return StandardMaterial3D.new()
	var key := str(source.get_instance_id()) + ":" + instance_color.to_html(true)
	if _material_cache.has(key):
		return _material_cache[key]
	var result: StandardMaterial3D
	var note := "original_standard_material"
	var uniform_record := {}
	if source is StandardMaterial3D:
		result = source.duplicate(false)
	elif source is ShaderMaterial:
		uniform_record = _uniforms(source)
		result = StandardMaterial3D.new()
		result.resource_name = "Film_" + source.shader.resource_path.get_file().get_basename()
		var kind: String = source.shader.resource_path.get_file()
		note = "declared_cpu_pbr_translation"
		match kind:
			"kart_asphalt.gdshader":
				result.albedo_color = _color(uniform_record, "road_tint", Color(0.16, 0.20, 0.25))
				result.roughness = 0.38
				result.metallic = 0.12
			"kart_road_marking.gdshader":
				result.albedo_color = _color(uniform_record, "paint", Color(0.96, 0.97, 0.91))
				result.roughness = 0.72
			"kart_water.gdshader":
				result.albedo_color = _color(uniform_record, "deep_water", Color(0.026, 0.23, 0.42)).lerp(_color(uniform_record, "shallow_water", Color(0.10, 0.57, 0.66)), 0.45)
				result.roughness = 0.22
				result.metallic = 0.22
			"kart_coastal_headland.gdshader":
				result.albedo_color = _color(uniform_record, "limestone", Color(0.54, 0.52, 0.44))
				result.roughness = 0.94
			"kart_stylized_vertex_tint.gdshader":
				result.albedo_color = _color(uniform_record, "overall_tint", Color.WHITE)
				result.vertex_color_use_as_albedo = true
				result.roughness = float(uniform_record.get("roughness_value", 0.88))
			"kart_lumo_cinema_high.gdshader", "kart_lumo_cinema_mobile.gdshader":
				result.albedo_color = _color(uniform_record, "base_color", Color.WHITE)
				result.vertex_color_use_as_albedo = bool(uniform_record.get("instance_colors", false))
				result.roughness = float(uniform_record.get("surface_roughness", 0.5))
				result.metallic = float(uniform_record.get("surface_metallic", 0.0))
			"kart_waterfall.gdshader":
				result.albedo_color = _color(uniform_record, "water", Color("73d8ff"))
				result.roughness = 0.30
			_:
				_fail("Unreviewed shader translation: " + source.shader.resource_path + " at " + path)
	else:
		_fail("Unreviewed material class " + source.get_class() + " at " + path)
		result = StandardMaterial3D.new()
	# glTF cannot retain per-MultiMesh colors. Bind an explicit instance color
	# only when the actual original material consumes vertex/instance colors.
	if result.vertex_color_use_as_albedo:
		var linear_instance := instance_color.srgb_to_linear() if result.vertex_color_is_srgb else instance_color
		result.albedo_color = (result.albedo_color.srgb_to_linear() * linear_instance).linear_to_srgb()
	material_rows.append({"source": source.resource_path, "class": source.get_class(),
		"shader": source.shader.resource_path if source is ShaderMaterial else "",
		"shader_sha256": FileAccess.get_sha256(source.shader.resource_path) if source is ShaderMaterial else "",
		"uniforms": uniform_record, "transfer": note, "instance_color": _color_array(instance_color),
		"uses_instance_color": result.vertex_color_use_as_albedo,
		"result_albedo": _color_array(result.albedo_color), "result_roughness": result.roughness,
		"result_metallic": result.metallic, "native_raster_equivalent": false})
	_material_cache[key] = result
	return result


func _uniforms(source: ShaderMaterial) -> Dictionary:
	var result := {}
	var pattern := RegEx.new()
	pattern.compile("uniform\\s+(\\w+)\\s+(\\w+)(?:\\s*:[^;=]+)?(?:\\s*=\\s*([^;]+))?;")
	for match_value in pattern.search_all(source.shader.code):
		var name: String = match_value.get_string(2)
		var value: Variant = source.get_shader_parameter(name)
		if value == null:
			var raw: String = match_value.get_string(3).strip_edges()
			if raw in ["true", "false"]:
				value = raw == "true"
			elif raw.is_valid_float():
				value = float(raw)
			elif raw.begins_with("vec") and raw.ends_with(")"):
				var count := int(raw.substr(3, 1))
				var parts := raw.substr(raw.find("(") + 1).trim_suffix(")").split(",")
				var components: Array = []
				for index in range(count):
					components.append(float(parts[mini(index, parts.size() - 1)].strip_edges()))
				value = components
		if value is Color:
			value = _color_array(value)
		elif value is Vector2:
			value = [value.x, value.y]
		elif value is Vector3:
			value = [value.x, value.y, value.z]
		elif value is Vector4:
			value = [value.x, value.y, value.z, value.w]
		elif value is Resource:
			value = {"resource_path": value.resource_path}
		result[name] = value
	return result


func _color(values: Dictionary, name: String, fallback: Color) -> Color:
	var value: Variant = values.get(name)
	if value is Array and value.size() >= 3:
		return Color(float(value[0]), float(value[1]), float(value[2]), float(value[3]) if value.size() > 3 else 1.0)
	return fallback


func _color_array(value: Color) -> Array:
	return [value.r, value.g, value.b, value.a]


func _array_hash(value: Variant) -> String:
	return _hash(value.to_byte_array()) if value != null else ""


func _hash(data: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	return hash.finish().hex_encode()
