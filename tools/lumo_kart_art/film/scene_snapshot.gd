extends RefCounted
## CPU film transfer of actual visible geometry. This is an authoring snapshot,
## not a native raster or a replacement for any fleet/driver quality gate.
## The GLTF exporter drops MultiMesh colors and cannot export ShaderMaterial;
## those cases are transferred explicitly and listed in the receipt.

var failures: Array[String] = []
var material_rows: Array[Dictionary] = []
var mesh_rows: Array[Dictionary] = []
var unsupported_nodes: Array[Dictionary] = []
var text_rows: Array[Dictionary] = []
var shader_time := 0.0
var node_count := 0
var instance_count := 0
var skinned_vertices := 0
var triangle_count := 0
var _mesh_cache := {}
var _material_cache := {}
var _target: Node3D
var _root: Node3D
var _view: Transform3D
var _spark_alpha: Texture2D


func build(source: Node3D, presentation_time: float = 0.0, view: Transform3D = Transform3D.IDENTITY) -> Node3D:
	_root = source
	shader_time = presentation_time
	_view = view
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
		else:
			var count: int = multi.instance_count if multi.visible_instance_count < 0 else mini(multi.instance_count, multi.visible_instance_count)
			for index in range(count):
				var color := multi.get_instance_color(index) if multi.use_colors else Color.WHITE
				var custom := multi.get_instance_custom_data(index) if multi.use_custom_data else Color(0, 0, 0, 0)
				_emit_mesh(node, multi.mesh, node.global_transform * multi.get_instance_transform(index), color,
					str(_root.get_path_to(node)) + "/instance_%d" % index, custom, multi.use_custom_data)
				instance_count += 1
	elif node is Light3D:
		var light: Light3D = node.duplicate(0) as Light3D
		light.transform = node.global_transform
		_target.add_child(light)
	elif node is Label3D:
		_emit_label(node)
	elif node is GPUParticles3D or node is CPUParticles3D or node is Sprite3D:
		unsupported_nodes.append({"path": str(_root.get_path_to(node)), "class": node.get_class()})
		_fail("Untransferred visible nonmesh node: " + str(node.get_path()))
	for child in node.get_children():
		_walk(child)


func _emit_mesh(owner_node: GeometryInstance3D, source: Mesh, world: Transform3D, color: Color, path: String, custom: Color = Color(0, 0, 0, 0), uses_custom: bool = false) -> void:
	if owner_node.material_overlay != null:
		_fail("Original material overlay requires explicit transfer: " + path)
		return
	var skin_owner := owner_node as MeshInstance3D
	var skinned: bool = skin_owner != null and skin_owner.skin != null
	var materials: Array[Material] = []
	var material_ids: Array[int] = []
	var source_materials: Array[Material] = []
	var vertex_bake := false
	for surface in range(source.get_surface_count()):
		var material: Material = skin_owner.get_active_material(surface) if skin_owner != null else owner_node.material_override
		if material == null:
			material = source.surface_get_material(surface)
		if material != null and material.next_pass != null:
			_fail("Original additional material pass requires explicit transfer: " + path)
			return
		source_materials.append(material)
		var shader: String = material.shader.resource_path.get_file() if material is ShaderMaterial else ""
		vertex_bake = vertex_bake or shader in ["kart_detail_props.gdshader", "kart_detail_glow.gdshader", "kart_tyre_sparks.gdshader", "kart_spectacle_flow.gdshader"]
		if uses_custom and shader != "kart_spectacle_flow.gdshader":
			_fail("Unreviewed custom-data consumer " + shader + " at " + path)
			return
		var transferred_material: Material = _material(material, color, path)
		materials.append(transferred_material)
		material_ids.append(transferred_material.get_instance_id())
	var cache_key := str(source.get_instance_id()) + ":" + str(material_ids)
	if skin_owner != null and skin_owner.get_blend_shape_count() > 0:
		var blend_mix := PackedFloat32Array()
		for shape in range(skin_owner.get_blend_shape_count()):
			blend_mix.append(skin_owner.get_blend_shape_value(shape))
		cache_key += ":blend:" + _hash(blend_mix.to_byte_array())
	if vertex_bake:
		cache_key += ":" + _hash(var_to_bytes([world, custom, shader_time]))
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
			if source_materials[surface] is ShaderMaterial:
				if skinned and vertex_bake:
					_fail("Skinned shader deformation requires a separately reviewed transfer: " + path)
					return
				_bake_shader_vertices(arrays, source_materials[surface], world, custom, path)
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
	var key := str(source.get_instance_id()) + ":" + _hash(var_to_bytes(instance_color))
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
			"kart_meshy_paint.gdshader":
				_paint_material(source, uniform_record, result, path)
			"kart_detail_props.gdshader":
				result.vertex_color_use_as_albedo = true
				result.roughness = float(uniform_record.get("roughness_base", 0.72))
				result.metallic_specular = 0.4
			"kart_detail_glow.gdshader":
				result.vertex_color_use_as_albedo = true
				result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			"kart_detail_decal.gdshader":
				var atlas: Texture2D = source.get_shader_parameter("atlas")
				if atlas == null:
					_fail("Original detail atlas missing: " + path)
				result.albedo_texture = atlas
				result.vertex_color_use_as_albedo = true
				result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				result.texture_repeat = false
				result.roughness = 0.86
				result.metallic_specular = 0.3
			"kart_tyre_sparks.gdshader":
				result.albedo_color = _color(uniform_record, "spark_tint", Color("60ceff"))
				var spark_linear := result.albedo_color.srgb_to_linear() * (0.70 + 0.10 * float(uniform_record.get("charge", 0.0)))
				spark_linear.a = 1.0
				result.albedo_color = spark_linear.linear_to_srgb()
				result.albedo_texture = _spark_texture()
				result.vertex_color_use_as_albedo = true
				result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			"kart_spectacle_flow.gdshader":
				result.vertex_color_use_as_albedo = bool(uniform_record.get("motes", false))
				result.albedo_color = Color.WHITE if result.vertex_color_use_as_albedo else _color(uniform_record, "flow_color", Color(0.3, 0.8, 0.9))
				result.roughness = 0.65 if result.vertex_color_use_as_albedo else 0.25
				result.metallic = 0.0 if result.vertex_color_use_as_albedo else 0.12
			"kart_windwerk_deck.gdshader", "kart_ramp_surface.gdshader":
				# The named Blender translator reconstructs the original UV-space
				# procedural fragment. A flat substitute cannot pass its roster.
				result.roughness = 0.88
			_:
				_fail("Unreviewed shader translation: " + source.shader.resource_path + " at " + path)
		result.cull_mode = BaseMaterial3D.CULL_DISABLED if source.shader.code.contains("cull_disabled") else BaseMaterial3D.CULL_BACK
	else:
		_fail("Unreviewed material class " + source.get_class() + " at " + path)
		result = StandardMaterial3D.new()
	# glTF cannot retain per-MultiMesh colors. Bind an explicit instance color
	# only when the actual original material consumes vertex/instance colors.
	if result.vertex_color_use_as_albedo:
		var linear_instance := instance_color.srgb_to_linear() if result.vertex_color_is_srgb else instance_color
		result.albedo_color = (result.albedo_color.srgb_to_linear() * linear_instance).linear_to_srgb()
	if source is ShaderMaterial:
		result.resource_name += "_%05d" % material_rows.size()
	material_rows.append({"source": source.resource_path, "class": source.get_class(),
		"exported_name": result.resource_name,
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


func _paint_material(source: ShaderMaterial, values: Dictionary, result: StandardMaterial3D, path: String) -> void:
	var texture: Texture2D = source.get_shader_parameter("original_albedo")
	if texture == null:
		_fail("Original vehicle texture missing: " + path)
		return
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		_fail("Original vehicle texture unreadable on CPU: " + path)
		return
	if image.is_compressed() and image.decompress() != OK:
		_fail("Original vehicle texture decompression failed: " + path)
		return
	# This is the original shader's color mask and finish calculation sampled
	# in linear light, not a new painted body or a substitute texture asset.
	var factor := _color(values, "original_albedo_factor", Color.WHITE).srgb_to_linear()
	var factory := _color(values, "factory_paint", Color.WHITE).srgb_to_linear()
	var selected := _color(values, "selected_paint", Color.WHITE).srgb_to_linear()
	var repaint := bool(values.get("repaint_enabled", true))
	var rough := float(values.get("factory_roughness", 1.0))
	var metal := float(values.get("factory_metallic", 0.0))
	var reference := maxf(maxf(factory.r, maxf(factory.g, factory.b)), 0.01)
	var reference_rgb := Vector3(factory.r, factory.g, factory.b) / reference
	var lower := maxf(0.018, reference * 0.22)
	var surface_map := Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	var paint_map: Image = Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8) if repaint else null
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var original := image.get_pixel(x, y).srgb_to_linear() * factor
			var value := maxf(original.r, maxf(original.g, original.b))
			var normalized := Vector3(original.r, original.g, original.b) / maxf(value, 0.01)
			var similarity := 1.0 - smoothstep(0.24, 0.81, normalized.distance_to(reference_rgb))
			var mask := similarity * smoothstep(lower, lower + 0.08, value)
			var saturation := (value - minf(original.r, minf(original.g, original.b))) / maxf(value, 0.01)
			var finish_mask := mask * smoothstep(0.12, 0.28, saturation) * (1.0 - smoothstep(0.82, 0.98, value))
			surface_map.set_pixel(x, y, Color(1.0, lerpf(rough, minf(rough, 0.34), finish_mask), lerpf(metal, maxf(metal, 0.18), finish_mask), 1.0))
			if repaint:
				var shade := clampf(value / reference, 0.15, 1.25)
				var painted := Color(clampf(selected.r * shade, 0.0, 1.0), clampf(selected.g * shade, 0.0, 1.0), clampf(selected.b * shade, 0.0, 1.0))
				var mixed := original.lerp(painted, mask).linear_to_srgb()
				mixed.a = 1.0
				paint_map.set_pixel(x, y, mixed)
	result.albedo_texture = ImageTexture.create_from_image(paint_map) if repaint else texture
	result.albedo_color = Color.WHITE if repaint else _color(values, "original_albedo_factor", Color.WHITE)
	var scale_values: Array = values.get("source_uv_scale", [1.0, 1.0, 1.0])
	var offset_values: Array = values.get("source_uv_offset", [0.0, 0.0, 0.0])
	result.uv1_scale = Vector3(scale_values[0], scale_values[1], scale_values[2])
	result.uv1_offset = Vector3(offset_values[0], offset_values[1], offset_values[2])
	var finish_texture := ImageTexture.create_from_image(surface_map)
	result.roughness_texture = finish_texture
	result.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	result.roughness = 1.0
	result.metallic_texture = finish_texture
	result.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	result.metallic = 1.0
	result.metallic_specular = float(values.get("factory_specular", 0.5))
	values["cpu_texture_transfer"] = {"original_image_data_sha256": _hash(image.get_data()),
		"width": image.get_width(), "height": image.get_height(), "repaint_enabled": repaint,
		"finish_image_data_sha256": _hash(surface_map.get_data()),
		"paint_image_data_sha256": _hash(paint_map.get_data()) if repaint else ""}


func _spark_texture() -> Texture2D:
	if _spark_alpha != null:
		return _spark_alpha
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var uv := Vector2(float(x) / 63.0, float(y) / 63.0)
			var edge := 1.0 - smoothstep(0.20, 0.50, absf(uv.x - 0.5))
			var ends := 1.0 - smoothstep(0.25, 0.50, absf(uv.y - 0.5))
			image.set_pixel(x, y, Color(1, 1, 1, edge * ends * 0.92))
	_spark_alpha = ImageTexture.create_from_image(image)
	return _spark_alpha


func _bake_shader_vertices(arrays: Array, material: ShaderMaterial, world: Transform3D, custom: Color, path: String) -> void:
	var kind: String = material.shader.resource_path.get_file()
	if kind not in ["kart_detail_props.gdshader", "kart_detail_glow.gdshader", "kart_tyre_sparks.gdshader", "kart_spectacle_flow.gdshader"]:
		return
	var values := _uniforms(material)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if arrays[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	if kind != "kart_spectacle_flow.gdshader" and uv2.size() != vertices.size():
		_fail("Actual shader phase attribute missing: " + path)
		return
	if kind in ["kart_detail_props.gdshader", "kart_detail_glow.gdshader"] and colors.size() != vertices.size():
		_fail("Actual shader weight/color attribute missing: " + path)
		return
	if kind == "kart_tyre_sparks.gdshader":
		colors.resize(vertices.size())
	for index in range(vertices.size()):
		match kind:
			"kart_detail_props.gdshader":
				var phase := uv2[index].x
				var weight := colors[index].a
				var orbit := float(values.get("orbit_speed", 0.0))
				if orbit > 0.0:
					var angle := shader_time * orbit + phase
					var rotation := Basis(Vector3.UP, angle)
					vertices[index] = rotation * vertices[index] + Vector3.UP * sin(shader_time * 0.7 + phase) * 0.6
					if normals.size() == vertices.size(): normals[index] = rotation * normals[index]
				if weight > 0.001:
					var at := world * vertices[index]
					var time := shader_time * float(values.get("wave_speed", 3.1)) + phase * 6.2831 + at.x * 0.07
					if float(values.get("flap", 0.0)) > 0.0:
						vertices[index].y += weight * sin(shader_time * 6.0 + phase * 9.0) * 0.35
					else:
						var strength := float(values.get("wave_strength", 0.22))
						vertices[index].x += weight * sin(time) * strength
						vertices[index].z += weight * cos(time * 0.8) * strength * 0.5
						if normals.size() == vertices.size(): vertices[index] += normals[index] * weight * sin(time * 2.3 + at.y * 2.0) * strength * 0.35
				colors[index].a = 1.0
			"kart_detail_glow.gdshader":
				var wave := 0.5 + 0.5 * sin(shader_time * 6.2831 * float(values.get("pulse_hz", 0.5)) + uv2[index].x * 6.2831)
				var level := lerpf(1.0, 0.25 + 0.75 * wave, colors[index].a)
				colors[index] = Color(colors[index].r * level, colors[index].g * level, colors[index].b * level, 1.0)
			"kart_spectacle_flow.gdshader":
				if bool(values.get("motes", false)):
					var phase := custom.r * 6.2831853
					var gain := float(values.get("motion_gain", 1.0))
					vertices[index] += Vector3(sin(shader_time * 0.7 + phase) * 0.65, sin(shader_time * 1.1 + phase) * 0.75, cos(shader_time * 0.8 + phase) * 0.45) * gain
			"kart_tyre_sparks.gdshader":
				var seed := uv2[index].x
				var lifetime := 0.12 + 0.055 * seed
				var age := fposmod(float(values.get("effect_time", 0.0)) / lifetime + seed * 7.13, 1.0)
				var seconds := age * lifetime
				var speed := float(values.get("rearward_speed", 1.2))
				var charge := float(values.get("charge", 0.0))
				var velocity := Vector3((seed - 0.5) * 1.2 + float(values.get("lateral_bias", 0.0)), 0.30 + 0.35 * seed, speed)
				var tangent := (velocity + Vector3(0, -4.8 * seconds, 0)).normalized()
				var across := Vector3.UP.cross(tangent).normalized()
				var up := tangent.cross(across).normalized()
				var length_m := (0.030 + speed * 0.038) * (1.0 - 0.65 * age)
				var width_m := (0.007 + 0.005 * seed) * (1.0 + charge * 0.10)
				var center := velocity * seconds + Vector3(0, -2.4 * seconds * seconds, 0)
				center.y = maxf(center.y, 0.004)
				var original := vertices[index]
				vertices[index] = center + tangent * original.z * length_m + across * original.x * width_m + up * original.y * width_m
				var fade := (1.0 - smoothstep(0.45, 1.0, age)) * (1.0 if seed <= float(values.get("amount", 1.0)) else 0.0)
				colors[index] = Color(1, 1, 1, fade)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	if not normals.is_empty(): arrays[Mesh.ARRAY_NORMAL] = normals
	if not colors.is_empty(): arrays[Mesh.ARRAY_COLOR] = colors


func _emit_label(label: Label3D) -> void:
	var path := str(_root.get_path_to(label))
	if label.fixed_size:
		_fail("Fixed-screen-size text requires explicit projection transfer: " + path)
		return
	var text := TextMesh.new()
	text.text = label.text
	text.font = label.font if label.font != null else ThemeDB.fallback_font
	text.font_size = label.font_size
	text.pixel_size = label.pixel_size
	text.horizontal_alignment = label.horizontal_alignment
	text.vertical_alignment = label.vertical_alignment
	text.offset = label.offset
	text.depth = 0.0
	var material := StandardMaterial3D.new()
	material.albedo_color = label.modulate
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if label.shaded == false else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.no_depth_test = label.no_depth_test
	text.material = material
	var world := label.global_transform
	if label.billboard == BaseMaterial3D.BILLBOARD_ENABLED:
		world.basis = _view.basis.scaled(world.basis.get_scale())
	elif label.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
		_fail("Unreviewed text billboard mode: " + path)
		return
	text_rows.append({"path": path, "text": label.text, "font": text.font.resource_path,
		"pixel_size": label.pixel_size, "font_size": label.font_size,
		"transfer": "actual_font_vector_front", "source_outline_pixels": label.outline_size,
		"outline_raster_transferred": false, "native_raster_equivalent": false})
	_emit_mesh(label, text, world, Color.WHITE, path)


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
	if not data.is_empty():
		hash.update(data)
	return hash.finish().hex_encode()
