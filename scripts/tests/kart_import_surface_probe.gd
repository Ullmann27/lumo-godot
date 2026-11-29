extends SceneTree
## Read actual imported render surfaces and import settings for the closed-hull
## A/B experiment. Settings writes are explicit and scoped to the listed newly authored hulls.
var paths: Array[String] = []
var destination := ""
var disable_compression := false
var disable_generated_lods := false
var failures: Array[String] = []


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--assets="):
			for path: String in argument.trim_prefix("--assets=").split(","):
				if path.begins_with("res://assets/kart/production/") and path.ends_with(".glb"):
					paths.append(path)
				else:
					failures.append("Unsupported source path: " + path)
		elif argument.begins_with("--output="):
			destination = argument.trim_prefix("--output=")
		elif argument == "--disable-compression":
			disable_compression = true
		elif argument == "--disable-generated-lods":
			disable_generated_lods = true
	call_deferred("_run")


func _vectors(path: String, values: PackedVector3Array) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_32(values.size())
	for point: Vector3 in values:
		file.store_float(point.x)
		file.store_float(point.y)
		file.store_float(point.z)
	file.close()


func _indices(path: String, values: PackedInt32Array) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_32(values.size())
	for value: int in values:
		file.store_32(value)
	file.close()


func _import_options(path: String) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(path + ".import") != OK:
		failures.append("Missing actual import configuration: " + path)
		return {}
	var options: Dictionary = {}
	for key: String in file.get_section_keys("params"):
		# Serialize the actual complete parameters. Resource IDs are metadata;
		# no texture or auto-LOD setting is changed by the controlled experiment.
		options[key] = file.get_value("params", key)
	return options


func _change_import(path: String) -> Dictionary:
	var before := _import_options(path)
	var option := "meshes/force_disable_compression" if disable_compression else "meshes/generate_lods"
	var value := disable_compression
	if disable_compression and bool(before.get(option, false)):
		failures.append("The requested compression control was already enabled: " + path)
		return {}
	if disable_generated_lods:
		if not bool(before.get("meshes/force_disable_compression", false)):
			failures.append("Explicit LOD ownership requires the proven closed uncompressed import: " + path)
			return {}
		if not bool(before.get("meshes/generate_lods", true)):
			failures.append("Generated LODs were already disabled before this control: " + path)
			return {}
	var file := ConfigFile.new()
	if file.load(path + ".import") != OK:
		return {}
	file.set_value("params", option, value)
	if file.save(path + ".import") != OK:
		failures.append("Could not save the explicit import control: " + path)
	return {"path": path, "source_sha256": FileAccess.get_sha256(path),
		"changed_option": option, "before": before, "after": _import_options(path),
		"import_configuration_sha256": FileAccess.get_sha256(path + ".import")}

func _capture_asset(path: String, asset_index: int) -> Dictionary:
	var scene := ResourceLoader.load(path) as PackedScene
	if scene == null:
		failures.append("Asset is not the imported production PackedScene: " + path)
		return {}
	var instance := scene.instantiate()
	var meshes: Array[MeshInstance3D] = []
	if instance is MeshInstance3D:
		meshes.append(instance as MeshInstance3D)
	for node: Node in instance.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	var records: Array = []
	for mesh_index: int in range(meshes.size()):
		var visual: MeshInstance3D = meshes[mesh_index]
		if path.begins_with("res://assets/kart/production/fleet/") and str(visual.name) not in ["LOD0", "LOD1", "LOD2"]:
			continue
		var mesh := visual.mesh as ArrayMesh
		if mesh == null:
			failures.append("Imported production surface is not ArrayMesh: " + path)
			continue
		var serialized: Array = mesh.get("_surfaces")
		var surfaces: Array = []
		for surface: int in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var prefix := "asset%02d_mesh%02d_surface%02d" % [asset_index, mesh_index, surface]
			var vertex_file := prefix + ".vertices.bin"
			var index_file := prefix + ".indices.bin"
			_vectors(destination + "/" + vertex_file, vertices)
			_indices(destination + "/" + index_file, indices)
			var format: int = mesh.surface_get_format(surface)
			var raw: Dictionary = serialized[surface]
			var buffer_bytes := 0
			for field: String in ["vertex_data", "attribute_data", "skin_data", "index_data"]:
				var buffer: Variant = raw.get(field)
				if buffer is PackedByteArray:
					buffer_bytes += buffer.size()
			var lods: Variant = raw.get("lods", {})
			var generated_lods := 0
			if lods is Dictionary or lods is Array:
				generated_lods = lods.size()
			var material := mesh.surface_get_material(surface)
			surfaces.append({"surface": surface, "format": format,
				"compressed_attributes": bool(format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES),
				"primitive": mesh.surface_get_primitive_type(surface),
				"triangle_surface": mesh.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES,
				"vertices": vertices.size(),
				"indices": indices.size(), "generated_lod_entries": generated_lods,
				"render_buffer_bytes": buffer_bytes, "material": material.resource_name if material != null else "",
				"vertex_file": vertex_file, "index_file": index_file,
				"vertex_sha256": FileAccess.get_sha256(destination + "/" + vertex_file),
				"index_sha256": FileAccess.get_sha256(destination + "/" + index_file)})
		records.append({"node": str(instance.get_path_to(visual)), "source_node_name": str(visual.name), "surfaces": surfaces})
	if path.begins_with("res://assets/kart/production/fleet/"):
		var names: Array[String] = []
		for record: Dictionary in records:
			names.append(str(record.source_node_name))
		names.sort()
		if names != ["LOD0", "LOD1", "LOD2"]:
			failures.append("The actual primary fleet LOD set is incomplete: " + path)
	instance.free()
	return {"path": path, "source_sha256": FileAccess.get_sha256(path),
		"import_options": _import_options(path),
		"import_configuration_sha256": FileAccess.get_sha256(path + ".import"), "meshes": records}


func _run() -> void:
	if disable_compression and disable_generated_lods:
		failures.append("Compression causality and explicit LOD ownership must be separate controls")
	if paths.is_empty() or destination.is_empty():
		failures.append("Explicit production assets and output directory are required")
	DirAccess.make_dir_recursive_absolute(destination)
	var assets: Array = []
	if failures.is_empty():
		for index: int in range(paths.size()):
			assets.append(_change_import(paths[index]) if disable_compression or disable_generated_lods else _capture_asset(paths[index], index))
	var output := FileAccess.open(destination + "/capture.json", FileAccess.WRITE)
	output.store_string(JSON.stringify({"status": "PASS" if failures.is_empty() else "FAIL",
		"failures": failures, "engine": Engine.get_version_info().string,
		"mode": "explicit_compression_control" if disable_compression else (
			"explicit_authored_lod_control" if disable_generated_lods else "original_imported_render_surfaces"),
		"assets": assets, "gameplay_acceptance": false, "device_measurement": false}, "\t"))
	output.close()
	print("[DriverImportSurface] ", "PASS" if failures.is_empty() else "FAIL", " assets=", assets.size())
	quit(0 if failures.is_empty() else 1)
