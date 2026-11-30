extends SceneTree
## Exact local surface capture for the compression A/B diagnosis only.
## No driver, production ResourceLoader or rendered acceptance is claimed.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var candidate := ""
	var expected_sha := ""
	var output := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--candidate="):
			candidate = argument.trim_prefix("--candidate=")
		elif argument.begins_with("--sha256="):
			expected_sha = argument.trim_prefix("--sha256=")
		elif argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	if not candidate.is_absolute_path() or not output.is_absolute_path() \
		or expected_sha.length() != 64 or FileAccess.get_sha256(candidate) != expected_sha:
		push_error("Exact candidate and output paths plus SHA256 are required")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Cannot create diagnostic output")
		quit(2)
		return
	var report := {"status": "CAPTURE_ONLY", "engine": Engine.get_version_info(),
		"candidate": candidate, "candidate_sha256": expected_sha,
		"capture_sha256": FileAccess.get_sha256("res://capture_import.gd"),
		"production_resource_loader_verified": false, "actual_driver_captured": false,
		"rendered_acceptance": false, "variants": []}
	for flags: int in [0, 64]:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file(candidate, state, flags) != OK:
			push_error("Candidate GLTF import failed for flags=%d" % flags)
			quit(1)
			return
		var shell := document.generate_scene(state)
		if shell == null:
			push_error("Candidate GLTF scene is absent")
			quit(1)
			return
		var variant := {"import_flags": flags, "meshes": []}
		for mesh_name: String in ["LOD0", "LOD1", "LOD2", "ShowroomDetail"]:
			var instance := shell.find_child(mesh_name, true, false) as MeshInstance3D
			if instance == null or not instance.mesh is ArrayMesh:
				push_error("Missing actual ArrayMesh " + mesh_name)
				shell.free()
				quit(1)
				return
			var mesh := instance.mesh as ArrayMesh
			var points := PackedVector3Array()
			var faces: Array = []
			var surfaces: Array = []
			for surface: int in range(mesh.get_surface_count()):
				var arrays := mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				if vertices.is_empty() or indices.is_empty() or indices.size() % 3 != 0:
					push_error("Invalid imported triangle buffers")
					shell.free()
					quit(1)
					return
				var offset := points.size()
				points.append_array(vertices)
				for index: int in range(0, indices.size(), 3):
					faces.append([indices[index] + offset, indices[index + 1] + offset, indices[index + 2] + offset])
				var format := mesh.surface_get_format(surface)
				var material := mesh.surface_get_material(surface)
				surfaces.append({"vertices": vertices.size(), "triangles": indices.size() / 3,
					"format": format, "compressed": (format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES) != 0,
					"material": material.resource_name if material != null else "MISSING"})
			var prefix := "flags%d-%s" % [flags, mesh_name]
			var data := FileAccess.open(output.path_join(prefix + ".bin"), FileAccess.WRITE)
			if data == null:
				push_error("Cannot write actual mesh positions")
				shell.free()
				quit(2)
				return
			data.store_32(points.size())
			for point: Vector3 in points:
				data.store_float(point.x)
				data.store_float(point.y)
				data.store_float(point.z)
			data.close()
			var topology := FileAccess.open(output.path_join(prefix + ".json"), FileAccess.WRITE)
			topology.store_string(JSON.stringify({"faces": faces, "surfaces": surfaces}))
			topology.close()
			variant.meshes.append({"name": mesh_name, "points": prefix + ".bin", "topology": prefix + ".json",
				"points_sha256": FileAccess.get_sha256(output.path_join(prefix + ".bin")),
				"topology_sha256": FileAccess.get_sha256(output.path_join(prefix + ".json")),
				"surfaces": surfaces})
		report.variants.append(variant)
		shell.free()
	var manifest := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	manifest.store_string(JSON.stringify(report, "\t"))
	manifest.close()
	print("[CandidateImportDiagnostic] CAPTURE PASS variants=2 meshes=8")
	quit(0)
