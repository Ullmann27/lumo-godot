extends SceneTree
const VISIBLE = preload("res://scripts/tests/helpers/kart_visible_mesh_probe.gd")
const MODEL := "res://assets/kart/production/fleet/kupferpfeil.glb"
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _digest(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()

func _attribute(value: Variant) -> Dictionary:
	if value == null:
		return {"type": TYPE_NIL, "size": 0}
	var bytes := PackedByteArray()
	match typeof(value):
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY, TYPE_PACKED_VECTOR4_ARRAY:
			bytes = value.to_byte_array() if not value is PackedByteArray else value
		_:
			failures.append("Unsupported actual vertex attribute type: %s" % typeof(value))
			return {"type": typeof(value), "error": "unsupported"}
	return {"type": typeof(value), "size": value.size(), "sha256": _digest(bytes)}

func _transform(value: Transform3D) -> Array:
	var values: Array = []
	for vector: Vector3 in [value.basis.x, value.basis.y, value.basis.z, value.origin]:
		values.append_array([vector.x, vector.y, vector.z])
	return values

func _run() -> void:
	var package := ResourceLoader.load(MODEL, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if package == null:
		push_error("Actual imported GLB scene could not be loaded")
		quit(1)
		return
	var scene := package.instantiate()
	root.add_child(scene)
	var queue: Array[Node] = [scene]
	var nodes: Array[Dictionary] = []
	var meshes: Array[Dictionary] = []
	while not queue.is_empty():
		var node: Node = queue.pop_front()
		for child in node.get_children():
			queue.append(child)
		if node is Node3D:
			nodes.append({"path": str(scene.get_path_to(node)), "class": node.get_class(), "transform": _transform(node.transform)})
		if not node is MeshInstance3D:
			continue
		var mesh := (node as MeshInstance3D).mesh
		var sample: Dictionary = VISIBLE.sample(mesh)
		if not sample.ok:
			failures.append(str(node.name) + ": " + str(sample.error))
			continue
		var faces: PackedVector3Array = sample.faces
		var bytes := faces.to_byte_array()
		if bytes.size() != faces.size() * 12:
			failures.append("Unexpected float32 render position encoding")
		var target := "res://evidence/" + str(node.name) + ".faces.bin"
		var stream := FileAccess.open(target, FileAccess.WRITE)
		if stream == null:
			failures.append("Cannot write actual render triangles")
			continue
		stream.store_buffer(bytes)
		stream.close()
		var surfaces: Array[Dictionary] = []
		for index in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(index)
			var attrs: Array[Dictionary] = []
			for value in arrays:
				attrs.append(_attribute(value))
			var material: Material = (node as MeshInstance3D).get_active_material(index)
			var facts: Dictionary = {"name": material.resource_name if material != null else "", "class": material.get_class() if material != null else ""}
			if material is StandardMaterial3D:
				for property in ["albedo_color", "metallic", "roughness", "emission_enabled", "emission", "emission_energy_multiplier", "transparency", "cull_mode", "clearcoat_enabled", "clearcoat", "clearcoat_roughness"]:
					facts[property] = str(material.get(property))
			surfaces.append({"surface": index, "material": facts, "attributes": attrs, "source": sample.surfaces[index]})
		meshes.append({"name": str(node.name), "path": str(scene.get_path_to(node)), "transform": _transform(node.transform),
			"faces_file": target, "faces_sha256": _digest(bytes), "triangle_count": faces.size() / 3, "surfaces": surfaces})
	var names: Array[String] = []
	for mesh: Dictionary in meshes:
		names.append(str(mesh.name))
	names.sort()
	if names != ["LOD0", "LOD1", "LOD2", "ShowroomDetail"]:
		failures.append("Imported mesh coverage differs: " + str(names))
	var report := {"status": "CAPTURE_PASS" if failures.is_empty() else "FAIL", "engine": Engine.get_version_info(),
		"method": VISIBLE.METHOD, "model_sha256": FileAccess.get_sha256(MODEL),
		"original_import_profile_sha256": FileAccess.get_sha256(MODEL + ".import"),
		"capture_script_sha256": FileAccess.get_sha256("res://capture_imported.gd"),
		"helper_sha256": FileAccess.get_sha256("res://scripts/tests/helpers/kart_visible_mesh_probe.gd"),
		"project_sha256": FileAccess.get_sha256("res://project.godot"), "nodes": nodes, "meshes": meshes,
		"failures": failures, "complete_skin_bvh_executed": false, "production_registered": false}
	var output := FileAccess.open("res://evidence/resource-loader-capture.json", FileAccess.WRITE)
	if output == null:
		push_error("Cannot write import capture receipt")
		quit(1)
		return
	output.store_string(JSON.stringify(report, "\t") + "\n")
	output.close()
	print("[ReedImportCapture] ", report.status, " meshes=", meshes.size())
	scene.queue_free()
	quit(0 if failures.is_empty() else 1)

