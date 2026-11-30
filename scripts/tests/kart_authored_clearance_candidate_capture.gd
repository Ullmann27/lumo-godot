extends "res://scripts/tests/kart_tail_fleet_capture.gd"
## Captures one isolated authored candidate against the unchanged original driver.
## This probe does not register a candidate or overwrite a production resource.
const CANDIDATE_FLEET = preload("res://scripts/games/kart_fleet.gd")
var candidate_path := ""
var candidate_sha256 := ""
var original_sha256 := ""
var candidate_installed := false
var candidate_materials: Dictionary = {}
var candidate_disable_compression := false
var candidate_surface_formats: Dictionary = {}
var candidate_resource_path := ""
var candidate_import_sha256 := ""


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--candidate="):
			candidate_path = argument.trim_prefix("--candidate=")
		elif argument.begins_with("--candidate-sha256="):
			candidate_sha256 = argument.trim_prefix("--candidate-sha256=")
		elif argument.begins_with("--original-sha256="):
			original_sha256 = argument.trim_prefix("--original-sha256=")
		elif argument == "--candidate-disable-compression":
			candidate_disable_compression = true
		elif argument.begins_with("--candidate-resource="):
			candidate_resource_path = argument.trim_prefix("--candidate-resource=")
	_arguments()
	if selected_designs.size() != 1 or selected_lods != [0, 1, 2] or selected_phases != PHASE_NAMES:
		push_error("Candidate proof requires exactly one design and all 9 phases / 3 LODs")
		quit(2)
		return
	if not candidate_resource_path.is_empty() and (candidate_disable_compression \
		or not candidate_resource_path.begins_with("res://") \
		or ProjectSettings.globalize_path(candidate_resource_path) != candidate_path):
		push_error("ResourceLoader proof requires the same candidate path and its own import profile")
		quit(2)
		return
	var source_path := "res://assets/kart/production/fleet/%s.glb" % selected_designs[0]
	if candidate_path.is_empty() or not candidate_path.is_absolute_path() \
		or candidate_sha256.length() != 64 or original_sha256.length() != 64 \
		or candidate_path == ProjectSettings.globalize_path(source_path) \
		or FileAccess.get_sha256(candidate_path) != candidate_sha256 \
		or FileAccess.get_sha256(source_path) != original_sha256:
		push_error("Candidate/source SHA-256 proof is missing or does not match")
		quit(2)
		return
	selected_designs.clear()
	super._run()
	var path := output_directory.path_join("captures.json")
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not decoded is Dictionary:
		push_error("Candidate acquisition did not produce a capture manifest")
		quit(2)
		return
	var report: Dictionary = decoded
	# Godot's JSON parser reads every number as a float. Reuse the actual
	# capture arrays so original skin indices retain their integer type; never
	# truncate parsed values or change the strict verifier to accept them.
	report["topology"] = topology
	report["samples"] = samples
	report["vehicle_geometries"] = vehicle_geometries
	report["asset_sha256"] = asset_hashes
	report["lods"] = selected_lods
	report["expected_samples"] = selected_designs.size() * selected_phases.size() * selected_lods.size()
	if not _integer_topology(report.topology):
		push_error("Candidate capture requires the original integer-indexed skin topology")
		quit(2)
		return
	report["candidate"] = {"path": candidate_path, "sha256": candidate_sha256,
		"original_path": source_path, "original_sha256": original_sha256,
		"installed": candidate_installed, "production_registered": false,
		"full_acceptance": false, "rendered_acceptance": false,
		"material_surfaces": candidate_materials,
		"direct_gltf_import_flags": 64 if candidate_disable_compression else 0,
		"surface_formats": candidate_surface_formats,
		"production_resource_loader_verified": false,
		"resource_loader_api_used": not candidate_resource_path.is_empty(),
		"candidate_resource_path": candidate_resource_path,
		"candidate_import_sha256": candidate_import_sha256,
		"scope": "One isolated authored candidate; original transforms, driver, seat adapter and mechanics retained"}
	report.code_sha256["res://scripts/tests/kart_authored_clearance_candidate_capture.gd"] = \
		FileAccess.get_sha256("res://scripts/tests/kart_authored_clearance_candidate_capture.gd")
	report.asset_sha256[candidate_path] = candidate_sha256
	for sample: Dictionary in report.samples:
		sample["original_shell"] = sample.shell
		sample["candidate_shell"] = candidate_path
		sample.shell = candidate_path
	if not candidate_installed:
		report.status = "FAIL"
		report.failures.append("The isolated candidate was not installed")
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null:
		push_error("Cannot write candidate provenance")
		quit(2)
		return
	output.store_string(JSON.stringify(report, "\t"))
	output.close()
	print("[AuthoredClearanceCandidate] CAPTURE ", report.status, " samples=", report.samples.size())
	quit(0 if report.status == "PASS" else 1)


func _integer_topology(rows: Array) -> bool:
	for row: Dictionary in rows:
		for field: String in ["tail_faces", "body_faces", "full_faces"]:
			for face: Array in row[field]:
				if face.size() != 3:
					return false
				for index: Variant in face:
					if typeof(index) != TYPE_INT or index < 0 or index >= row.vertex_count:
						return false
	return not rows.is_empty()


func _capture_vehicle(kart: Node3D) -> Dictionary:
	if not kart.has_meta("authored_clearance_candidate_attempted"):
		kart.set_meta("authored_clearance_candidate_attempted", true)
		_install_authored_candidate(kart)
	return super._capture_vehicle(kart)


func _install_authored_candidate(kart: Node3D) -> void:
	var production: Node3D = kart.production_vehicle
	if not production.meshy_lod_meshes.is_empty() or not str(production.meshy_shell_path).is_empty():
		failures.append("This isolated probe only accepts an authored-only design")
		return
	var shell: Node3D
	var require_uncompressed := candidate_disable_compression
	if candidate_resource_path.is_empty():
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		# Godot 4.6.3 GLTF_IMPORT_FORCE_DISABLE_MESH_COMPRESSION. This explicit
		# diagnostic option does not alter any production resource's import settings.
		var import_flags := 64 if candidate_disable_compression else 0
		if document.append_from_file(candidate_path, state, import_flags) != OK:
			failures.append("Candidate GLB import failed")
			return
		shell = document.generate_scene(state)
	else:
		var import_path := candidate_resource_path + ".import"
		var profile := ConfigFile.new()
		if profile.load(import_path) != OK \
			or profile.get_value("params", "meshes/force_disable_compression", false) != true \
			or profile.get_value("deps", "source_file", "") != candidate_resource_path:
			failures.append("Candidate ResourceLoader import profile is missing or unbound")
			return
		candidate_import_sha256 = FileAccess.get_sha256(import_path)
		var packed := ResourceLoader.load(candidate_resource_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if packed == null:
			failures.append("Candidate ResourceLoader scene import failed")
			return
		shell = packed.instantiate() as Node3D
		require_uncompressed = true
	if shell == null:
		failures.append("Candidate GLB scene is missing")
		return
	var replacements: Array[Dictionary] = []
	for mesh_name: String in ["LOD0", "LOD1", "LOD2", "ShowroomDetail"]:
		var imported := shell.find_child(mesh_name, true, false) as MeshInstance3D
		var live := production.asset_root.find_child(mesh_name, true, false) as MeshInstance3D
		if imported == null or live == null or imported.mesh == null \
			or not imported.transform.is_equal_approx(live.transform):
			failures.append("Candidate changed or omitted original authored node " + mesh_name)
			shell.free()
			return
		var array_mesh := imported.mesh as ArrayMesh
		if array_mesh == null:
			failures.append("Candidate did not import as an inspectable ArrayMesh: " + mesh_name)
			shell.free()
			return
		var formats: Array[int] = []
		for surface: int in range(array_mesh.get_surface_count()):
			var format := array_mesh.surface_get_format(surface)
			formats.append(format)
			if require_uncompressed and (format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES) != 0:
				failures.append("Candidate still has compressed geometry: " + mesh_name)
				shell.free()
				return
		candidate_surface_formats[mesh_name] = formats
		replacements.append({"name": mesh_name, "live": live, "mesh": imported.mesh})
	for level: int in range(3):
		production._brake_feedback[level].clear()
	var look: Dictionary = CANDIDATE_FLEET.entry(str(production.design)).look
	for replacement: Dictionary in replacements:
		var live: MeshInstance3D = replacement.live
		live.mesh = replacement.mesh
		var materials: Array[String] = []
		for surface: int in range(live.mesh.get_surface_count()):
			live.set_surface_override_material(surface, null)
			var material: Material = live.mesh.surface_get_material(surface)
			materials.append(material.resource_name if material != null else "MISSING")
		production._apply_appearance(live, look, look)
		candidate_materials[replacement.name] = materials
		if str(replacement.name).begins_with("LOD"):
			for material_name: String in PRODUCTION.FEEDBACK_SURFACE_MATERIALS:
				if not materials.has(material_name):
					failures.append("Candidate omitted visible " + material_name + " on " + str(replacement.name))
	for level: int in range(3):
		production.set_lod(level)
		production.set_braking(1.0)
		if not production.has_visible_brake_feedback():
			failures.append("Candidate brake material is disconnected at LOD" + str(level))
	production.set_braking(0.0)
	production.set_lod(0)
	candidate_installed = true
	shell.free()
