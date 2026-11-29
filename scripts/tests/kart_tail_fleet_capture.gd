extends SceneTree
## Captures the actual evaluated tail and the currently visible vehicle surfaces.
## No authored Blender source is substituted for the live selected vehicle shell.
const VISIBLE_GEOMETRY = preload("res://scripts/games/kart_visible_geometry.gd")
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")
const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const SOURCE_CAPTURE = preload("res://scripts/tests/helpers/kart_driver_skin_probe.gd")
const PHASE_NAMES: Array[String] = ["seated", "left", "right", "drift", "boost", "jump", "landing", "hit", "celebrate"]
var output_directory := "/tmp/lumo-tail-fleet"
var selected_designs: Array[String] = []
var selected_phases: Array[String] = PHASE_NAMES.duplicate()
var selected_lods: Array[int] = [0, 1, 2]
var samples: Array[Dictionary] = []
var failures: Array[String] = []
var require_coherent_lods := false
var capture_helper: RefCounted
var topology: Array[Dictionary] = []
var asset_hashes: Dictionary = {}
var vehicle_geometries: Dictionary = {}
var _mesh_keys: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _arguments() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--require-coherent-lods":
			require_coherent_lods = true
		elif argument.begins_with("--output="):
			output_directory = argument.trim_prefix("--output=")
		elif argument.begins_with("--designs="):
			for design: String in argument.trim_prefix("--designs=").split(","):
				if PRODUCTION.BODY_OF.has(design):
					selected_designs.append(design)
		elif argument.begins_with("--phases="):
			selected_phases.clear()
			for phase: String in argument.trim_prefix("--phases=").split(","):
				if PHASE_NAMES.has(phase):
					selected_phases.append(phase)
		elif argument.begins_with("--lods="):
			selected_lods.clear()
			for level: String in argument.trim_prefix("--lods=").split(","):
				if level.is_valid_int() and int(level) >= 0 and int(level) < 3:
					selected_lods.append(int(level))
	if selected_designs.is_empty():
		for design: String in PRODUCTION.BODY_OF:
			selected_designs.append(design)


func _write_vectors(path: String, points: PackedVector3Array) -> bool:
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null:
		failures.append("Cannot write " + path)
		return false
	output.store_32(points.size())
	for point: Vector3 in points:
		output.store_float(point.x)
		output.store_float(point.y)
		output.store_float(point.z)
	output.close()
	return true


func _skin(kart: Node3D) -> Dictionary:
	var raw: Array = capture_helper.sample(kart)
	var points := PackedVector3Array()
	var tail_faces: Array = []
	var body_faces: Array = []
	var attachment_faces: Array = []
	var weights: Array = []
	for row: Dictionary in raw:
		var start: int = points.size()
		for vertex: Array in row.vertices:
			points.append(Vector3(float(vertex[0]), float(vertex[1]), float(vertex[2])))
		for face: Array in row.tail_faces:
			tail_faces.append([start + int(face[0]), start + int(face[1]), start + int(face[2])])
		for face: Array in row.body_faces:
			body_faces.append([start + int(face[0]), start + int(face[1]), start + int(face[2])])
		for face: Array in row.attachment_faces:
			attachment_faces.append([start + int(face[0]), start + int(face[1]), start + int(face[2])])
		weights.append_array(row.vertex_weights)
	return {"points": points, "tail_faces": tail_faces, "body_faces": body_faces,
		"attachment_faces": attachment_faces, "weights": weights}


func _capture_vehicle(kart: Node3D) -> Dictionary:
	var pieces: Array[Dictionary] = []
	var all_triangles := 0
	var to_kart: Transform3D = kart.global_transform.affine_inverse()
	var asset_root: Node3D = kart.production_vehicle.asset_root
	for child: Node in asset_root.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var resource_id: int = mesh.mesh.get_instance_id()
		if not _mesh_keys.has(resource_id):
			var geometry_key := "vehicle_mesh_%04d" % _mesh_keys.size()
			var faces: PackedVector3Array = VISIBLE_GEOMETRY.triangles(mesh.mesh)
			if faces.is_empty():
				failures.append("No actual render triangles: " + str(asset_root.get_path_to(mesh)))
			_write_vectors(output_directory + "/" + geometry_key + ".bin", faces)
			_mesh_keys[resource_id] = geometry_key
			vehicle_geometries[geometry_key] = {"file": geometry_key + ".bin", "triangle_count": faces.size() / 3,
				"resource_path": mesh.mesh.resource_path}
		var key: String = _mesh_keys[resource_id]
		var count: int = vehicle_geometries[key].triangle_count
		var transform: Transform3D = to_kart * mesh.global_transform
		all_triangles += count
		pieces.append({"node": str(asset_root.get_path_to(mesh)), "geometry": key,
			"transform": [transform.basis.x.x, transform.basis.x.y, transform.basis.x.z,
				transform.basis.y.x, transform.basis.y.y, transform.basis.y.z,
				transform.basis.z.x, transform.basis.z.y, transform.basis.z.z,
				transform.origin.x, transform.origin.y, transform.origin.z]})
	return {"pieces": pieces, "total_visible_triangles": all_triangles}


func _drive_pose(kart: Node3D, phase: String) -> void:
	kart.celebrate(0)
	kart.set_driver_runtime_state(false, false, false)
	kart.set_motion(0.0, 0.0, false, false)
	for frame: int in range(20):
		kart._process(1.0 / 60.0)
	var steer := -1.0 if phase == "left" else (1.0 if phase in ["right", "drift"] else 0.0)
	kart.set_motion(0.0 if phase == "seated" else (80.0 if phase == "boost" else 18.0), steer, phase == "boost", phase == "drift")
	kart.set_driver_runtime_state(phase in ["jump", "landing"], phase == "hit", false)
	if phase == "celebrate":
		kart.celebrate(1)
	for frame: int in range(36):
		if phase == "landing" and frame == 22:
			kart.set_driver_runtime_state(false, false, false)
		if phase == "hit" and frame == 28:
			# Hits are edge-triggered. Reasserting an already true flag would
			# capture a recovered pose after the first reaction had decayed.
			kart.set_driver_runtime_state(false, false, false)
			kart.set_driver_runtime_state(false, true, false)
		kart._process(1.0 / 60.0)


func _transform_values(value: Transform3D) -> Array:
	return [value.basis.x.x, value.basis.x.y, value.basis.x.z,
		value.basis.y.x, value.basis.y.y, value.basis.y.z,
		value.basis.z.x, value.basis.z.y, value.basis.z.z,
		value.origin.x, value.origin.y, value.origin.z]


func _control_measurements(kart: Node3D, skeleton: Skeleton3D) -> Dictionary:
	var to_kart := kart.global_transform.affine_inverse()
	var frames: Dictionary = {}
	for side: String in ["L", "R"]:
		for part: String in ["Clavicle.", "UpperArm.", "Forearm.", "Wrist.", "Hand."]:
			var bone_name := part + side
			var bone := skeleton.find_bone(bone_name)
			frames[bone_name] = _transform_values(to_kart * skeleton.global_transform * skeleton.get_bone_global_pose(bone))
	var grips: Array = []
	for point: Vector3 in kart.wheel_rest_grips:
		var position: Vector3 = kart.to_local(kart.steering_wheel.to_global(point))
		grips.append([position.x, position.y, position.z])
	var controls: RefCounted = kart.lumo_animation.control_fit
	var active: bool = controls != null and controls.is_usable()
	return {"active": active, "bone_frames": frames, "grips": grips,
		"wheel_frame": _transform_values(to_kart * kart.steering_wheel.global_transform),
		"endpoint_errors_m": controls.endpoint_errors.duplicate() if active else [],
		"reach_errors_m": controls.reach_errors.duplicate() if active else []}


func _driver_frames(kart: Node3D, skeleton: Skeleton3D) -> Dictionary:
	var frame := kart.global_transform.affine_inverse() * skeleton.global_transform
	var result: Dictionary = {}
	for bone: int in range(skeleton.get_bone_count()):
		result[skeleton.get_bone_name(bone)] = _transform_values(frame * skeleton.get_bone_global_pose(bone))
	return result


func _capture(kart: Node3D, design: String, phase: String, level: int) -> void:
	kart.production_vehicle.set_lod(level)
	var skin: Dictionary = _skin(kart)
	var points: PackedVector3Array = skin.points
	if topology.is_empty():
		topology.append({"vertex_count": points.size(), "tail_faces": skin.tail_faces, "body_faces": skin.body_faces,
			"attachment_faces": skin.attachment_faces, "weights": skin.weights})
	elif int(topology[0].vertex_count) != points.size() or topology[0].tail_faces != skin.tail_faces:
		failures.append(design + " original skin topology changed between captures")
	if points.is_empty() or skin.tail_faces.is_empty():
		failures.append(design + " missing evaluated Original-Lumo tail geometry")
	var obstacle: Dictionary = _capture_vehicle(kart)
	var key := "%s_%s_lod%d" % [design, phase, level]
	if phase == "hit" and float(kart.lumo_animation.hit_amount) <= 0.2:
		failures.append(key + " hit reaction was not active at capture")
	if phase == "jump" and not bool(kart.driver_airborne):
		failures.append(key + " airborne pose was not active at capture")
	if phase == "landing" and (bool(kart.driver_airborne) or float(kart.lumo_animation.landing_amount) <= 0.0):
		failures.append(key + " landing reaction was not active at capture")
	_write_vectors(output_directory + "/" + key + "_skin.bin", points)
	var fit: RefCounted = kart.production_lumo_seat
	var skeleton: Skeleton3D = kart.lumo_animation.actor.skeleton
	var controls := _control_measurements(kart, skeleton)
	if not bool(controls.active):
		failures.append(key + " production arm/grip owner was not active")
	var hand_error := 0.0
	for side: int in range(1 if phase == "celebrate" else 2):
		var bone: int = skeleton.find_bone("Hand.L" if side == 0 else "Hand.R")
		var actual: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
		var target: Vector3 = kart.steering_wheel.to_global(kart.wheel_rest_grips[side])
		hand_error = maxf(hand_error, actual.distance_to(target))
	if hand_error > 0.006:
		failures.append(key + " hand contact error: " + str(hand_error))
	if fit.maximum_foot_error > 0.001:
		failures.append(key + " foot contact error: " + str(fit.maximum_foot_error))
	var sole_error: float = fit.sole_support_error() if fit.has_method("sole_support_error") else INF
	if fit.has_method("sole_support_error") and sole_error > 0.002:
		failures.append(key + " sole/pedal contact error: " + str(sole_error))
	var supports: Dictionary = fit.physical_support_evidence()
	if not bool(supports.get("active", false)):
		failures.append(key + " visible seat/pedal support owner was not active")
	else:
		var skin_fit: Dictionary = supports.sole_skin
		if not bool(skin_fit.get("active", false)) or int(skin_fit.get("changed_vertices", 0)) <= 0:
			failures.append(key + " original visible heel weights were not fitted")
		for foot: Dictionary in supports.feet:
			if not bool(foot.surface_found) or absf(float(foot.distance_m) - 0.003) > 0.003:
				failures.append(key + " missing visible pedal support: " + str(foot))
		var seat: Dictionary = supports.seat
		var maximum_seat_gap := 0.055 if phase == "celebrate" else 0.018
		if not bool(seat.surface_found) or float(seat.distance_m) < 0.004 or float(seat.distance_m) > maximum_seat_gap:
			failures.append(key + " missing visible seat contact: " + str(seat))
	var family := _family_evidence(kart, key)
	samples.append({"key": key, "design": design, "platform": PRODUCTION.body_of(design), "phase": phase,
		"lod": level, "skin": key + "_skin.bin", "control_fit": controls,
		"driver_frames": _driver_frames(kart, skeleton), "physical_support": supports, "lod_family": family,
		"pieces": obstacle.pieces, "total_visible_triangles": obstacle.total_visible_triangles,
		"shell": kart.production_vehicle.shell_path, "meshy_shell": kart.production_vehicle.meshy_shell_path,
		"hand_error_m": hand_error, "foot_error_m": fit.maximum_foot_error, "sole_error_m": sole_error if is_finite(sole_error) else -1.0,
		"clip": kart.lumo_animation.actor.current_behavior, "clip_seconds": kart.lumo_animation.actor.player.current_animation_position,
		"driver_airborne": kart.driver_airborne, "hit_amount": kart.lumo_animation.hit_amount,
		"landing_amount": kart.lumo_animation.landing_amount,
		"tail_angles_rad": [fit.tail_motion.angles.x, fit.tail_motion.angles.y],
		"sprung_motion": [kart.production_vehicle.body_motion().x, kart.production_vehicle.body_motion().y, kart.production_vehicle.body_motion().z]})
	print("[TailFleet] captured ", key, " actual visible triangles ", obstacle.total_visible_triangles)


func _family_evidence(kart: Node3D, key: String) -> Dictionary:
	var family: Dictionary = kart.production_vehicle.lod_family_evidence()
	var meshy_path: String = kart.production_vehicle.meshy_shell_path
	if require_coherent_lods and not meshy_path.is_empty() and not bool(family.expected):
		failures.append(key + " Meshy hull has no coherent LOD contract")
	if bool(family.expected):
		if not bool(family.active) or not bool(family.same_fit) \
			or not bool(family.same_material_instances) or not bool(family.only_selected_level_visible):
			failures.append(key + " incoherent actual LOD family: " + str(family))
		else:
			var expected: Array = family.expected_asset_sha256
			for index: int in range(family.members.size()):
				if require_coherent_lods and index > 0:
					var budget := 10000 if index == 1 else 6000
					var actual_triangles: int = family.members[index].triangles
					if actual_triangles <= 0 or actual_triangles > budget:
						failures.append(key + " actual loaded LOD exceeds its closed-mesh budget: " + str(actual_triangles))
				var path: String = family.members[index].path
				if not asset_hashes.has(path):
					asset_hashes[path] = FileAccess.get_sha256(path)
				if expected.size() != 3 or asset_hashes[path] != expected[index]:
					failures.append(key + " LOD family asset hash differs: " + path)
	return family


func _run() -> void:
	_arguments()
	DirAccess.make_dir_recursive_absolute(output_directory)
	capture_helper = SOURCE_CAPTURE.new()
	for design: String in selected_designs:
		var kart: Node3D = VEHICLE.new()
		kart.configure("fox", Color.WHITE, design)
		kart.set_animated_lumo_enabled(true)
		root.add_child(kart)
		kart.set_process(false)
		if not is_instance_valid(kart.production_vehicle) or not is_instance_valid(kart.production_lumo_seat):
			failures.append(design + " missing production shell or original Lumo seat adapter")
			kart.free()
			continue
		if kart.lumo_animation.actor.model_load_kind != "imported_packed_scene":
			failures.append(design + " original driver was not loaded from the imported production asset")
			kart.free()
			continue
		kart.position = Vector3(2.1, 0.7, -3.0)
		kart.quaternion = Quaternion(Vector3.UP, 0.37)
		for path: String in kart.production_vehicle.source_paths:
			if not asset_hashes.has(path):
				asset_hashes[path] = FileAccess.get_sha256(path)
		var shell_path: String = kart.production_vehicle.shell_path
		asset_hashes[shell_path] = FileAccess.get_sha256(shell_path)
		var actor_path: String = kart.lumo_animation.actor.visual.scene_file_path
		if not actor_path.is_empty():
			asset_hashes[actor_path] = FileAccess.get_sha256(actor_path)
		for phase: String in selected_phases:
			_drive_pose(kart, phase)
			for level: int in selected_lods:
				_capture(kart, design, phase, level)
		kart.free()
	var expected_samples: int = selected_designs.size() * selected_phases.size() * selected_lods.size()
	if expected_samples == 0 or samples.size() != expected_samples:
		failures.append("Incomplete pose matrix: expected %d, captured %d" % [expected_samples, samples.size()])
	var code_hashes := {}
	for path: String in [
		"res://scripts/games/kart_production_lumo_seat.gd",
		"res://scripts/games/kart_lumo_tail_motion.gd",
		"res://scripts/games/kart_lumo_control_fit.gd",
		"res://scripts/games/kart_lumo_sole_skin.gd",
		"res://scripts/games/kart_visible_geometry.gd",
		"res://scripts/games/kart_driver_cockpit.gd",
		"res://scripts/games/kart_vehicle.gd",
		"res://scripts/games/kart_production_vehicle.gd",
		"res://scripts/games/kart_driver_fit_bounds.gd",
		"res://scripts/games/kart_driver_lod_family.gd",
		"res://scripts/characters/lumo/lumo_kart_animation_adapter.gd",
		"res://scripts/characters/lumo/lumo_rigged_actor.gd",
		"res://scripts/tests/helpers/kart_driver_skin_probe.gd",
		"res://scripts/tests/kart_tail_fleet_capture.gd"
	]:
		code_hashes[path] = FileAccess.get_sha256(path)
	var output := FileAccess.open(output_directory + "/captures.json", FileAccess.WRITE)
	output.store_string(JSON.stringify({"status": "PASS" if failures.is_empty() else "FAIL", "failures": failures,
		"engine": Engine.get_version_info().string, "scope": "Actual current visible runtime vehicle surfaces and evaluated Original-Lumo skin; geometric validation is a separate Blender BVH stage.",
		"designs": selected_designs, "phases": selected_phases, "lods": selected_lods, "samples": samples,
		"expected_samples": expected_samples, "code_sha256": code_hashes,
		"topology": topology, "asset_sha256": asset_hashes, "vehicle_geometries": vehicle_geometries,
		"vehicle_geometry_contract": "unsnapped_gpu_triangles_v1",
		"seat_sha256": FileAccess.get_sha256("res://scripts/games/kart_production_lumo_seat.gd"),
		"vehicle_sha256": FileAccess.get_sha256("res://scripts/games/kart_vehicle.gd")}, "\t"))
	output.close()
	capture_helper = null
	print("[TailFleet] CAPTURE ", "PASS" if failures.is_empty() else "FAIL", " samples=", samples.size())
	quit(0 if failures.is_empty() else 1)
