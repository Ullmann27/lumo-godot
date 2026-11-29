extends SceneTree
## Isolated real-render comparison of a candidate family and unchanged originals.
## Candidate geometry is loaded directly; production paths are never overwritten.
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")
const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
var output := "/tmp/lumo-driver-clearance/render"
var candidate_root := "/tmp/lumo-driver-clearance/family/assets/kart/production/driver_clearance"
var design := "comet"
var close_only := false
var distance_evidence: Array[Dictionary] = []
var evidence: Array[Dictionary] = []
var source_hashes: Dictionary = {}


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
		elif argument.begins_with("--candidate-root="):
			candidate_root = argument.trim_prefix("--candidate-root=")
		elif argument.begins_with("--design="):
			design = argument.trim_prefix("--design=")
		elif argument == "--close-only":
			close_only = true
	call_deferred("_run")


func _candidate(path: String) -> Node3D:
	assert(FileAccess.file_exists(path), "Missing candidate: " + path)
	source_hashes[path] = FileAccess.get_sha256(path)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	assert(document.append_from_file(path, state) == OK, "Candidate GLB import failed")
	var scene: Node3D = document.generate_scene(state)
	assert(scene != null, "Candidate GLB scene is missing")
	return scene


func _all_meshes(scene: Node3D) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	if scene is MeshInstance3D:
		meshes.append(scene as MeshInstance3D)
	for child: Node in scene.find_children("*", "MeshInstance3D", true, false):
		meshes.append(child as MeshInstance3D)
	return meshes


func _install_candidate(kart: Node3D, look: Dictionary) -> void:
	var production: PRODUCTION = kart.production_vehicle
	var shell: Node3D = _candidate(candidate_root.path_join("fleet/" + design + ".glb"))
	for name: String in ["LOD0", "LOD1", "LOD2", "ShowroomDetail"]:
		var imported: MeshInstance3D = shell.find_child(name, true, false) as MeshInstance3D
		var live: MeshInstance3D = production.asset_root.find_child(name, true, false) as MeshInstance3D
		assert(imported != null and live != null)
		assert(imported.transform.is_equal_approx(live.transform), "Candidate changes an original authored transform")
		live.mesh = imported.mesh
		for surface: int in range(live.mesh.get_surface_count()):
			live.set_surface_override_material(surface, null)
		production._apply_appearance(live, look, look)
	for level: int in range(3):
		var original: MeshInstance3D = shell.find_child("LOD%d" % level, true, false) as MeshInstance3D
		var feedback: MeshInstance3D = production.asset_root.find_child(
			"MeshyFeedbackLOD%d_%s" % [level, design], true, false) as MeshInstance3D
		if feedback != null:
			var retained: ArrayMesh = original.mesh.duplicate() as ArrayMesh
			for surface: int in range(retained.get_surface_count() - 1, -1, -1):
				var source: Material = retained.surface_get_material(surface)
				if source == null or not PRODUCTION.FEEDBACK_SURFACE_MATERIALS.has(source.resource_name):
					retained.surface_remove(surface)
			feedback.mesh = retained
			production._apply_appearance(feedback, look, look)
		if close_only and level > 0:
			continue
		var category: String = "meshy" if level == 0 else "meshy_lods"
		var suffix: String = "" if level == 0 else "_lod%d" % level
		var scene: Node3D = _candidate(candidate_root.path_join(category + "/" + design + suffix + ".glb"))
		var meshes: Array[MeshInstance3D] = _all_meshes(scene)
		assert(meshes.size() == 1)
		var exterior: MeshInstance3D = production.meshy_lod_meshes[level]
		var fit: Transform3D = exterior.transform
		var finish: Material = exterior.get_active_material(0)
		exterior.mesh = meshes[0].mesh
		assert(exterior.mesh.get_surface_count() == 2, "Outer surface and inner physical wall are required")
		for surface: int in range(exterior.mesh.get_surface_count()):
			exterior.set_surface_override_material(surface, finish if surface == 0 else null)
		assert(exterior.transform.is_equal_approx(fit), "Original fit cannot move after clearance replacement")
		scene.free()
	shell.free()


func _family(kart: Node3D, family: String) -> void:
	var production: PRODUCTION = kart.production_vehicle
	production.set_lod(0)
	for level: int in range(3):
		var authored: MeshInstance3D = production.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
		authored.visible = family == "authored" and level == 0
		production.meshy_lod_meshes[level].visible = family == "meshy" and level == 0
		var feedback: MeshInstance3D = production.asset_root.find_child(
			"MeshyFeedbackLOD%d_%s" % [level, design], true, false) as MeshInstance3D
		if feedback != null:
			feedback.visible = family == "meshy" and level == 0


func _drawn_triangles(kart: Node3D) -> int:
	var count: int = 0
	for mesh: MeshInstance3D in _all_meshes(kart.production_vehicle.asset_root):
		if mesh.mesh != null and mesh.is_visible_in_tree():
			count += mesh.mesh.get_faces().size() / 3
	return count


func _shots(kart: Node3D, camera: Camera3D, state_name: String) -> void:
	for family: String in ["meshy", "authored"]:
		_family(kart, family)
		for view: Dictionary in [
			{"name": "front", "position": Vector3(3.9, 2.65, -5.3), "target": Vector3(0, 0.95, 0)},
			{"name": "rear", "position": Vector3(3.4, 2.45, 5.1), "target": Vector3(0, 0.95, 0)},
			{"name": "side", "position": Vector3(5.9, 1.65, 0.15), "target": Vector3(0, 0.95, 0)},
			{"name": "cockpit", "position": Vector3(2.7, 3.2, 1.6), "target": Vector3(0, 0.68, 0.1)},
		]:
			camera.position = view.position
			camera.look_at(view.target)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var file: String = "%s_%s_%s_%s.png" % [design, state_name, family, view.name]
			var image: Image = root.get_texture().get_image()
			assert(image != null and image.get_size() == Vector2i(900, 900))
			assert(image.save_png(output.path_join(file)) == OK)
			evidence.append({"image": file, "sha256": FileAccess.get_sha256(output.path_join(file)),
				"state": state_name, "family": family, "camera_position": str(view.position),
				"camera_target": str(view.target), "camera_fov": camera.fov,
				"pose_seconds": kart.animation_time, "actual_drawn_triangles": _drawn_triangles(kart)})
			print("[DriverClearanceCandidate] ", file)



func _distance_shots(kart: Node3D, camera: Camera3D, state_name: String) -> void:
	# Match the actual stopped racing camera: KEEP_HEIGHT, 55 vertical degrees,
	# 16:9. No zoomed far hull is substituted for a regular-distance image.
	root.size = Vector2i(1280, 720)
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = 55.0
	var production: PRODUCTION = kart.production_vehicle
	# Undo only this fixture's explicit authored near-view override.
	_family(kart, "meshy")
	kart.set_preview_detail(false)
	var pose_time: float = kart.animation_time
	for profile: String in ["high", "medium", "low"]:
		production.set_graphics_quality(profile)
		production.set_lod(2)
		production.set_lod(0)
		var near_distance: float = production._near_distance
		var far_distance: float = production._far_distance
		var cases: Array[Dictionary] = [
			{"name": "near_out_before", "distance": near_distance - 0.1, "expected": 0},
			{"name": "near_out_after", "distance": near_distance + 0.1, "expected": 1},
			{"name": "far_out_before", "distance": far_distance - 0.1, "expected": 1},
			{"name": "far_out_after", "distance": far_distance + 0.1, "expected": 2},
			{"name": "far_in_hold", "distance": far_distance - 1.9, "expected": 2},
			{"name": "far_in_after", "distance": far_distance - 2.1, "expected": 1},
			{"name": "near_in_hold", "distance": near_distance - 1.9, "expected": 1},
			{"name": "near_in_after", "distance": near_distance - 2.1, "expected": 0},
		]
		for item: Dictionary in cases:
			var distance: float = float(item.distance)
			camera.global_position = kart.global_position + Vector3(0.55, 0.20, 1.0).normalized() * distance
			camera.look_at(kart.global_position + Vector3(0, 0.75, 0))
			kart.animation_time = pose_time
			# Camera first, exactly one normal actor tick: the same order as
			# a correctly prepared world capture. No forced LOD per image.
			kart._process(1.0 / 60.0)
			assert(absf(kart.animation_time - pose_time - 1.0 / 60.0) < 0.00001,
				"Distance capture must execute exactly one animation tick")
			assert(production.lod_level == int(item.expected), "Regular LOD/hysteresis selection differs")
			var visible_hulls: Array[Dictionary] = []
			for level: int in range(production.meshy_lod_meshes.size()):
				var hull: MeshInstance3D = production.meshy_lod_meshes[level]
				if hull.is_visible_in_tree():
					visible_hulls.append({"level": level, "name": hull.name,
						"triangles": hull.mesh.get_faces().size() / 3,
						"surfaces": hull.mesh.get_surface_count(), "transform": str(hull.transform)})
				var authored: MeshInstance3D = production.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
				assert(authored != null and not authored.is_visible_in_tree(),
					"A full authored hull overlaps the active Meshy family")
			assert(visible_hulls.size() == 1, "Exactly one exterior LOD must be visible")
			assert(int(visible_hulls[0].level) == int(item.expected))
			if state_name == "candidate" and int(item.expected) > 0:
				assert(int(visible_hulls[0].triangles) <= PRODUCTION.MESHY_LOD_TRIANGLE_BUDGETS[int(item.expected)],
					"The actually drawn candidate exceeds the existing far budget")
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var file: String = "%s_%s_%s_%s.png" % [design, state_name, profile, item.name]
			var image: Image = root.get_texture().get_image()
			assert(image != null and image.get_size() == Vector2i(1280, 720))
			assert(image.save_png(output.path_join(file)) == OK)
			distance_evidence.append({"image": file, "sha256": FileAccess.get_sha256(output.path_join(file)),
				"state": state_name, "profile": profile, "case": item.name,
				"camera_position": str(camera.global_position), "camera_vertical_fov": camera.fov,
				"camera_keep_height": camera.keep_aspect == Camera3D.KEEP_HEIGHT,
				"actual_camera_distance_m": camera.global_position.distance_to(kart.global_position),
				"near_switch_m": near_distance, "far_switch_m": far_distance,
				"return_hysteresis_m": PRODUCTION.LOD_HYSTERESIS, "expected_lod": item.expected,
				"actual_lod": production.lod_level, "visible_meshy_hulls": visible_hulls,
				"animation_ticks": 1, "actual_drawn_triangles": _drawn_triangles(kart)})
			print("[DriverClearanceDistance] ", file, " LOD", production.lod_level)
	production.set_graphics_quality("high")
	kart.set_preview_detail(true)
	root.size = Vector2i(900, 900)
	camera.fov = 34.0
	kart.animation_time = pose_time


func _run() -> void:
	assert(DisplayServer.get_name() != "headless", "Actual rendering is required")
	assert(PRODUCTION.BODY_OF.has(design))
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	seed(1923)
	root.size = Vector2i(900, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var scene := Node3D.new()
	root.add_child(scene)
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("142137")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("f1f3ff")
	settings.ambient_light_energy = 0.48
	settings.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.environment = settings
	scene.add_child(environment)
	for light_row: Array in [[Vector3(-32, -28, 0), Color("fff2e5"), 1.3],
		[Vector3(-26, 148, 0), Color("86d5ff"), 0.6]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = light_row[0]
		light.light_color = light_row[1]
		light.light_energy = light_row[2]
		scene.add_child(light)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("28374c")
	floor_material.roughness = 0.9
	floor_mesh.material_override = floor_material
	scene.add_child(floor_mesh)
	var kart: Node3D = VEHICLE.new()
	kart.configure("fox", Color("76d9ff"), design)
	kart.set_animated_lumo_enabled(true)
	kart.reduced_motion = true
	scene.add_child(kart)
	kart.set_process(false)
	kart.set_preview_detail(true)
	kart.set_motion(0, 0, false, false)
	for frame: int in range(60):
		kart._process(1.0 / 60.0)
	assert(is_instance_valid(kart.production_lumo_seat))
	assert(kart.production_vehicle.meshy_lod_meshes.size() == 3)
	for path: String in kart.production_vehicle.source_paths:
		source_hashes[path] = FileAccess.get_sha256(path)
	var look: Dictionary = FLEET.entry(design).look.duplicate(true)
	for level: int in range(3):
		var authored: MeshInstance3D = kart.production_vehicle.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
		kart.production_vehicle._apply_appearance(authored, look, look)
	var camera := Camera3D.new()
	camera.fov = 34
	scene.add_child(camera)
	camera.make_current()
	await _shots(kart, camera, "original")
	if not close_only:
		await _distance_shots(kart, camera, "original")
	_install_candidate(kart, look)
	await _shots(kart, camera, "candidate")
	if not close_only:
		await _distance_shots(kart, camera, "candidate")
	var report := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"status": "PARTIAL_CAPTURED_FOR_VISUAL_REVIEW", "engine": Engine.get_version_info().string,
		"capture_levels": [0] if close_only else [0, 1, 2], "load_close_candidate_only": close_only,
		"distance_images": distance_evidence, "distance_capture_uses_normal_actor_tick": not close_only,
		"design": design, "images": evidence, "asset_sha256": source_hashes,
		"fixture_sha256": FileAccess.get_sha256("res://scripts/tests/kart_driver_clearance_candidate_capture.gd"),
		"limits": "Actual original driver and mechanics, fixed original fit and pose; candidate geometry replaces only hull meshes in this isolated scene. Production registration and complete current-skin BVH are separate gates."}, "\t"))
	report.close()
	scene.free()
	await process_frame
	print("[DriverClearanceCandidate] CAPTURED: ", evidence.size(), " actual renderer images")
	quit(0)
