extends SceneTree
## Deterministic preparation of fitted brake/neon meshes from the imported fleet.
## Run with Godot 4.6.3 after import:
## godot --headless --single-threaded-scene --path . --script res://tools/art/build_meshy_feedback.gd
## Optional user arguments: --output-dir=res://... and --design=comet,glider

const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const FEEDBACK = preload("res://scripts/games/kart_meshy_feedback.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const DESIGNS: Array[String] = [
	"comet", "gecko_velo", "boru_rally", "glider", "nala_comet", "noa_tide", "iva_aurora",
	"turbo", "zuri_volt", "blitz", "terra", "koloss", "phantom", "stella",
]
const CODE: Array[String] = [
	"res://tools/art/build_meshy_feedback.gd",
	"res://scripts/games/kart_meshy_feedback.gd",
	"res://scripts/games/kart_production_vehicle.gd",
]


class BakingVehicle:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _prepare_feedback_family(shell: Node3D, source: MeshInstance3D,
			family: Array[Dictionary], common_fit: Transform3D) -> Array[ArrayMesh]:
		var bodies: Array[ArrayMesh] = []
		var transforms: Array[Transform3D] = []
		for item: Dictionary in family:
			bodies.append(item.mesh as ArrayMesh)
			transforms.append(common_fit * (item.transform as Transform3D))
		var source_frame: Transform3D = _relative_transform(source, shell)
		var prepared: Array[ArrayMesh] = MESHY_FEEDBACK.bake_family(source.mesh as ArrayMesh,
			source_frame, bodies, transforms, _feedback_wheel_boxes(shell))
		var source_reference: Dictionary = MESHY_FEEDBACK.source_reference(source.mesh as ArrayMesh)
		for level: int in range(prepared.size()):
			var mesh: ArrayMesh = prepared[level]
			mesh.set_meta("feedback_schema", MESHY_FEEDBACK.SCHEMA_VERSION)
			mesh.set_meta("feedback_design", design)
			mesh.set_meta("feedback_lod", level)
			mesh.set_meta("feedback_source_transform", source_frame)
			mesh.set_meta("feedback_body_transform", transforms[level])
			mesh.set_meta("feedback_source_fingerprint", MESHY_FEEDBACK.fingerprint(source.mesh as ArrayMesh))
			mesh.set_meta("feedback_source_reference", source_reference)
			mesh.set_meta("feedback_body_fingerprint", MESHY_FEEDBACK.fingerprint(bodies[level]))
			mesh.set_meta("feedback_body_reference", MESHY_FEEDBACK.body_reference(bodies[level]))
			var names: PackedStringArray = PackedStringArray()
			for surface: int in range(mesh.get_surface_count()):
				names.append(mesh.surface_get_material(surface).resource_name)
			mesh.set_meta("feedback_surface_materials", names)
		return prepared


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var version: Dictionary = Engine.get_version_info()
	if (int(version.major) != 4 or int(version.minor) != 6 or int(version.patch) != 3
		or str(version.status) != "stable" or str(version.build) != "official"
		or str(version.hash) != "7d41c59c457bd5a245092b4e7eb2d833e3b3f8c3"):
		print("[MeshyFeedbackBake] FAIL: exact Godot 4.6.3 official engine required: ", version)
		quit(1)
		return
	var directory: String = FEEDBACK.DIRECTORY
	var selected: Array[String] = DESIGNS.duplicate()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			directory = argument.trim_prefix("--output-dir=").trim_suffix("/") + "/"
		elif argument.begins_with("--design="):
			selected.assign(argument.trim_prefix("--design=").split(",", false))
	var selected_ids: Dictionary = {}
	for design: String in selected:
		if not DESIGNS.has(design) or selected_ids.has(design):
			print("[MeshyFeedbackBake] FAIL: unknown or duplicate design ", design)
			quit(1)
			return
		selected_ids[design] = true
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) != OK:
		print("[MeshyFeedbackBake] FAIL: output directory unavailable")
		quit(1)
		return
	var manifest: Dictionary = {
		"schema_version": FEEDBACK.SCHEMA_VERSION,
		"engine": Engine.get_version_info(),
		"generator_sources": {}, "vehicles": [],
		"contract": {"skin_offset_m": FEEDBACK.SKIN_OFFSET,
			"shared_plan_across_lods": true, "maximum_decorative_length_m": 0.36,
			"minimum_covered_footprint": 0.90, "original_glbs_changed": false,
			"body_binding": {"kind": FEEDBACK.BODY_BINDING_KIND,
				"known_surface_format": FEEDBACK.BODY_BINDING_FORMAT,
				"maximum_tbn_angle_u16_delta": FEEDBACK.BODY_TBN_MAX_STEP,
				"same_tangent_handedness": true, "all_other_raw_bytes_exact": true,
				"unknown_formats": "exact_raw_fingerprint"},
			"source_binding": {"kind": FEEDBACK.SOURCE_BINDING_KIND,
				"known_surface_format": FEEDBACK.BODY_BINDING_FORMAT,
				"maximum_tbn_angle_u16_delta": FEEDBACK.BODY_TBN_MAX_STEP,
				"same_tangent_handedness": true, "all_other_raw_bytes_exact": true,
				"surface_order": "exact", "unknown_formats": "exact_raw_fingerprint"}},
	}
	for path: String in CODE:
		var digest: String = FileAccess.get_sha256(path)
		if digest.length() != 64:
			print("[MeshyFeedbackBake] FAIL: generator source unavailable: ", path)
			quit(1)
			return
		manifest.generator_sources[path.trim_prefix("res://")] = digest
	var failures: Array[String] = []
	for design: String in selected:
		var started: int = Time.get_ticks_msec()
		var vehicle: BakingVehicle = BakingVehicle.new()
		root.add_child(vehicle)
		var look: Dictionary = FLEET.entry(design).look
		var built: bool = vehicle.build(design, look, look)
		if not built or vehicle._prepared_feedback.size() != 3 or vehicle.meshy_lod_meshes.size() != 3:
			failures.append(design + ": preparation failed: " + vehicle.meshy_fallback_reason)
			vehicle.free()
			continue
		var complete: bool = true
		for mesh: ArrayMesh in vehicle._prepared_feedback:
			if mesh.get_surface_count() == 0 or not (mesh.get_meta("feedback_unmounted", []) as Array).is_empty():
				complete = false
		if not complete:
			failures.append(design + ": unmounted authored light components")
			print("[MeshyFeedbackBake] FAIL: ", design, " ", vehicle._prepared_feedback[0].get_meta("feedback_unmounted", []))
			vehicle.free()
			continue
		var sources: Dictionary = {}
		for path: String in vehicle.source_paths:
			if path.ends_with(".glb"):
				var digest: String = FileAccess.get_sha256(path)
				if digest.length() != 64:
					complete = false
				sources[path.trim_prefix("res://")] = digest
		if not complete:
			failures.append(design + ": exact original source bytes unavailable")
			vehicle.free()
			continue
		var outputs: Array[Dictionary] = []
		for level: int in range(3):
			var mesh: ArrayMesh = vehicle._prepared_feedback[level].duplicate() as ArrayMesh
			mesh.set_meta("feedback_geometry_fingerprint", FEEDBACK.fingerprint(mesh))
			mesh.set_meta("feedback_source_sha256", sources.duplicate())
			mesh.set_meta("feedback_generator_sha256", manifest.generator_sources.duplicate())
			# No copies of source textures or materials: production binds the exact
			# unchanged imported material for each named surface when loading.
			for surface: int in range(mesh.get_surface_count()):
				mesh.surface_set_material(surface, null)
			var path: String = directory + "%s_lod%d.res" % [design, level]
			var saved: Error = ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
			if saved != OK:
				failures.append(design + ": could not write LOD%d" % level)
				continue
			var elements: int = 0
			for surface: int in range(mesh.get_surface_count()):
				elements += mesh.surface_get_array_index_len(surface)
			outputs.append({"lod": level, "path": path.trim_prefix("res://"),
				"sha256": FileAccess.get_sha256(path), "triangles": elements / 3,
				"mount_count": (mesh.get_meta("feedback_mounts", []) as Array).size()})
		manifest.vehicles.append({"id": design, "sources": sources, "outputs": outputs})
		print("[MeshyFeedbackBake] ", design, ": ", outputs.size(), " prepared levels; ", Time.get_ticks_msec() - started, " ms")
		vehicle.free()
	manifest["failures"] = failures
	manifest["complete"] = failures.is_empty() and manifest.vehicles.size() == selected.size()
	var file: FileAccess = FileAccess.open(directory + "manifest.json", FileAccess.WRITE)
	if file == null:
		print("[MeshyFeedbackBake] FAIL: manifest could not be written")
		quit(1)
		return
	file.store_string(JSON.stringify(manifest, "\t") + "\n")
	file.close()
	if not failures.is_empty():
		print("[MeshyFeedbackBake] FAIL: ", failures)
		quit(1)
		return
	print("[MeshyFeedbackBake] PASS: ", selected.size(), " complete mounted families")
	quit(0)
