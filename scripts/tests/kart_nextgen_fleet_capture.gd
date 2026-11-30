extends SceneTree
## Frozen production fleet inspection, not a race, replacement model or FPS test.
## The workflow supplies an untouched exact product checkout and this separate harness.

const VEHICLE: GDScript = preload("res://scripts/games/kart_vehicle.gd")
const FLEET: GDScript = preload("res://scripts/games/kart_fleet.gd")
const PRODUCTION: GDScript = preload("res://scripts/games/kart_production_vehicle.gd")
const STAGE: GDScript = preload("res://scripts/games/kart_stage.gd")
const SIZE: Vector2i = Vector2i(1280, 960)
const PROFILE: String = "high"
const POSE_STEP_SECONDS: float = 1.0 / 30.0
const POSE_STEPS: int = 18
const CAMERA_SIZE: float = 3.90
const CAMERA_TARGET: Vector3 = Vector3(0.0, 0.95, 0.0)
const VIEWS: Array[Dictionary] = [
	{"id": "front_three_quarter", "eye": Vector3(4.0, 2.8, -5.4)},
	{"id": "side", "eye": Vector3(6.0, 1.15, 0.0)},
	{"id": "rear_three_quarter", "eye": Vector3(-4.0, 2.8, 5.4)},
]
const SOURCE_CODE: Array[String] = [
	"res://scripts/games/kart_vehicle.gd",
	"res://scripts/games/kart_production_vehicle.gd",
	"res://scripts/games/kart_meshy_feedback.gd",
	"res://scripts/games/kart_meshy_material.gd",
	"res://scripts/games/kart_vehicle_finish.gd",
	"res://scripts/games/kart_fleet.gd",
	"res://scripts/games/kart_stage.gd",
	"res://scripts/games/kart_production_lumo_seat.gd",
	"res://scripts/characters/lumo/lumo_kart_animation_adapter.gd",
	"res://scripts/characters/lumo/lumo_rigged_actor.gd",
	"res://assets/shaders/kart_meshy_paint.gdshader",
	"res://assets/kart/production/details/kart_sticker_atlas.png",
	"res://assets/kart/production/details/kart_flake_normal.png",
	"res://assets/kart/production/meshy_lods/manifest.json",
	"res://assets/kart/production/meshy_feedback/manifest.json",
	"res://tools/art/verify_meshy_feedback_rasters.py",
	"res://tools/art/build_meshy_feedback.gd",
]

var output_dir: String = ""
var product_sha: String = ""
var harness_sha: String = ""
var stage: Node3D
var pivot: Node3D
var camera: Camera3D
var caption: Label
var source_files: Dictionary = {}
var captures: Array[Dictionary] = []
var feedback_captures: Array[Dictionary] = []
var backgrounds: Array[Dictionary] = []
var designs: Array[Dictionary] = []


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.trim_prefix("--output-dir=")
		elif argument.begins_with("--source-sha="):
			product_sha = argument.trim_prefix("--source-sha=")
		elif argument.begins_with("--harness-sha="):
			harness_sha = argument.trim_prefix("--harness-sha=")
	call_deferred("_run")


func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error("[NextGenFleet] " + message)
	return condition


func _settle() -> void:
	for frame: int in range(4):
		await process_frame
		await RenderingServer.frame_post_draw


func _vector(value: Vector3) -> Array[float]:
	return [value.x, value.y, value.z]


func _transform(value: Transform3D) -> Array:
	return [_vector(value.basis.x), _vector(value.basis.y), _vector(value.basis.z), _vector(value.origin)]


func _camera_record(view: Dictionary) -> Dictionary:
	return {
		"view": str(view.id), "projection": "orthogonal", "size_m": camera.size,
		"eye": _vector(camera.position), "target": _vector(CAMERA_TARGET),
		"transform": _transform(camera.transform), "near": camera.near, "far": camera.far,
		"keep_aspect": "height", "viewport": [SIZE.x, SIZE.y],
	}


func _set_camera(view: Dictionary) -> void:
	camera.position = view.eye
	camera.look_at(CAMERA_TARGET)


func _register_source(path: String) -> bool:
	if source_files.has(path):
		return true
	var source: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not _require(source != null, "Missing actual source: " + path):
		return false
	var byte_count: int = source.get_length()
	source.close()
	var digest: String = FileAccess.get_sha256(path)
	if not _require(byte_count > 0 and digest.length() == 64, "Unreadable source: " + path):
		return false
	source_files[path] = {"sha256": digest, "bytes": byte_count}
	return true


func _write_raster(filename: String) -> Dictionary:
	var image: Image = root.get_texture().get_image()
	var destination: String = output_dir.path_join(filename)
	if not _require(image != null and not image.is_empty() and image.get_size() == SIZE,
		"Missing actual raster: " + filename):
		return {}
	if not _require(image.save_png(destination) == OK, "Cannot write raster: " + filename):
		return {}
	var source: FileAccess = FileAccess.open(destination, FileAccess.READ)
	if not _require(source != null, "Cannot reopen raster: " + filename):
		return {}
	var byte_count: int = source.get_length()
	source.close()
	return {"file": filename, "sha256": FileAccess.get_sha256(destination), "bytes": byte_count}


func _pose_signature(kart: LumoRaceKart) -> String:
	var skeleton: Skeleton3D = kart.lumo_animation.actor.skeleton as Skeleton3D
	var poses: Array = []
	for bone: int in range(skeleton.get_bone_count()):
		poses.append(_transform(skeleton.get_bone_global_pose(bone)))
	return JSON.stringify(poses).sha256_text()


func _mechanics_signature(kart: LumoRaceKart) -> String:
	var transforms: Array = [_transform(kart.steering_wheel.global_transform)]
	for wheel: Node3D in kart.wheel_pivots:
		transforms.append(_transform(wheel.global_transform))
	for rotor: Node3D in kart.wheel_rotors:
		transforms.append(_transform(rotor.global_transform))
	return JSON.stringify(transforms).sha256_text()


func _visible_geometry(kart: LumoRaceKart) -> Dictionary:
	var meshes: int = 0
	var surfaces: int = 0
	var triangles: int = 0
	var materials: Dictionary = {}
	for candidate: Node in kart.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = candidate as MeshInstance3D
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		meshes += 1
		surfaces += mesh.mesh.get_surface_count()
		triangles += int(mesh.mesh.get_faces().size() / 3.0)
		for surface: int in range(mesh.mesh.get_surface_count()):
			var material: Material = mesh.get_active_material(surface)
			var kind: String = material.get_class() if material != null else "none"
			materials[kind] = int(materials.get(kind, 0)) + 1
	return {"visible_meshes": meshes, "visible_surfaces": surfaces,
		"base_surface_triangles": triangles, "material_surface_types": materials,
		"scope": "Visible node/source-mesh inventory; not GPU draw counts or device performance."}


func _exterior_record(kart: LumoRaceKart) -> Dictionary:
	var level: int = int(kart.production_vehicle.lod_level)
	var family: Array = kart.production_vehicle.meshy_lod_meshes
	var exterior: MeshInstance3D
	var family_source: String = str(kart.production_vehicle.shell_path)
	var resource: String = family_source
	var kind: String = "authored_fleet_family"
	if not family.is_empty():
		if not _require(family.size() == 3, "Incomplete exterior family in renderer"):
			return {}
		exterior = family[level] as MeshInstance3D
		family_source = str(kart.production_vehicle.meshy_shell_path)
		resource = str(kart.production_vehicle.meshy_lod_paths[level])
		kind = "original_meshy_family"
		for index: int in range(3):
			var matching: MeshInstance3D = family[index] as MeshInstance3D
			var authored: MeshInstance3D = kart.production_vehicle.asset_root.find_child("LOD%d" % index, true, false) as MeshInstance3D
			if not _require(matching.is_visible_in_tree() == (index == level)
				and authored != null and not authored.is_visible_in_tree(),
				"Renderer drew a different or overlapping exterior at LOD%d" % level):
				return {}
	else:
		exterior = kart.production_vehicle.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
	if not _require(exterior != null and exterior.is_visible_in_tree(), "No active exterior in renderer"):
		return {}
	var material_ids: Array[int] = []
	var material_types: Array[String] = []
	for surface: int in range(exterior.mesh.get_surface_count()):
		var material: Material = exterior.get_active_material(surface)
		if not _require(material != null, "Missing active exterior material"):
			return {}
		material_ids.append(material.get_instance_id())
		material_types.append(material.get_class())
	return {
		"kind": kind, "source": resource, "family_source": family_source,
		"transform": _transform(exterior.global_transform),
		"base_surface_triangles": int(exterior.mesh.get_faces().size() / 3.0),
		"surface_count": exterior.mesh.get_surface_count(),
		"material_instance_ids": material_ids, "material_types": material_types,
	}


func _capture_view(kart: LumoRaceKart, design: String, view: Dictionary, level: int,
		selected_distance: float, pose_signature: String, mechanics_signature: String) -> bool:
	_set_camera(view)
	var mode: String = "garage LOD0" if level == 0 else "distance-selected LOD%d, enlarged inspection" % level
	caption.text = "%s  |  %s\n%s  |  Original Lumo, fixed pose 0.60 s" % [
		str(FLEET.entry(design).name), str(view.id), mode]
	await _settle()
	if not _require(_pose_signature(kart) == pose_signature
		and _mechanics_signature(kart) == mechanics_signature,
		"Pose or mechanical anchors changed during inspection: " + design):
		return false
	var current_lod: int = int(kart.production_vehicle.lod_level)
	if not _require(current_lod == level, "Wrong production LOD: " + design):
		return false
	var exterior: Dictionary = _exterior_record(kart)
	if exterior.is_empty():
		return false
	var filename: String = "%s_lod%d_%s.png" % [design, level, str(view.id)]
	var record: Dictionary = _write_raster(filename)
	if record.is_empty():
		return false
	record.merge({"design_id": design, "driver_id": "fox", "lod": current_lod,
		"camera": _camera_record(view), "profile": PROFILE,
		"lod_selection_distance_m": selected_distance,
		"lod_selection": "garage preview API" if level == 0 else "production _update_detail distance API; camera restored after selection",
		"pose_sha256": pose_signature, "mechanics_sha256": mechanics_signature,
		"geometry": _visible_geometry(kart), "exterior": exterior})
	captures.append(record)
	print("[NextGenFleet] CAPTURE ", filename)
	return true


func _feedback_record(kart: LumoRaceKart) -> Dictionary:
	var finish: StandardMaterial3D = kart.production_vehicle._brake_finish
	if not _require(finish != null and kart.production_vehicle.has_visible_brake_feedback(),
		"No active production brake material in feedback view"):
		return {}
	var regions: Array = []
	var projected_triangles: Array = []
	var mounts: Array = []
	var unmounted: Array = []
	var materials: Array[String] = []
	var surface_bindings: Array[Dictionary] = []
	var prepared: bool = not kart.production_vehicle.meshy_lod_meshes.is_empty()
	var level: int = int(kart.production_vehicle.lod_level)
	var authored: MeshInstance3D = kart.production_vehicle.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
	for candidate: Node in kart.production_vehicle.find_children("*", "MeshInstance3D", true, false):
		var carrier: MeshInstance3D = candidate as MeshInstance3D
		if not carrier.is_visible_in_tree() or carrier.mesh == null:
			continue
		if prepared and not carrier.has_meta("fleet_feedback_only"):
			continue
		if not prepared and carrier != authored:
			continue
		for entry: Dictionary in carrier.mesh.get_meta("feedback_mounts", []):
			var length_scale: Vector2 = entry.length_scale
			mounts.append({"material": str(entry.material),
				"source_center": _vector(entry.source_center), "anchor": _vector(entry.anchor),
				"outward": _vector(entry.outward), "scale": float(entry.scale),
				"length_scale": [length_scale.x, length_scale.y],
				"coverage": float(entry.coverage), "surface": int(entry.surface),
				"vertex_begin": int(entry.vertex_begin), "vertex_count": int(entry.vertex_count),
				"skin_offset_m": float(carrier.mesh.get_meta("feedback_skin_offset", -1.0))})
		for entry: Dictionary in carrier.mesh.get_meta("feedback_unmounted", []):
			unmounted.append({"material": str(entry.material), "source_center": _vector(entry.source_center)})
		for surface: int in range(carrier.mesh.get_surface_count()):
			var source: Material = carrier.mesh.surface_get_material(surface)
			if source == null or not PRODUCTION.FEEDBACK_SURFACE_MATERIALS.has(source.resource_name):
				continue
			var active: Material = carrier.get_active_material(surface)
			if not _require(active != null, "Visible feedback surface has no active material"):
				return {}
			if not materials.has(source.resource_name):
				materials.append(source.resource_name)
			surface_bindings.append({"material": source.resource_name, "carrier_surface": surface,
				"active_material_id": active.get_instance_id()})
			if source.resource_name == "RearBrakeLens" and not _require(active == finish,
				"Visible rear lens is disconnected from its vehicle-owned brake material"):
				return {}
			if carrier.get_active_material(surface) != finish:
				continue
			var arrays: Array = carrier.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
				indices = arrays[Mesh.ARRAY_INDEX]
			var projected: Array[Vector2] = []
			var low: Vector2 = Vector2(INF, INF)
			var high: Vector2 = Vector2(-INF, -INF)
			for vertex: Vector3 in vertices:
				var world: Vector3 = carrier.global_transform * vertex
				if not _require(not camera.is_position_behind(world), "Brake vertex is behind inspection camera"):
					return {}
				var pixel: Vector2 = camera.unproject_position(world)
				projected.append(pixel)
				low = low.min(pixel)
				high = high.max(pixel)
			if not _require(not vertices.is_empty() and low.is_finite() and high.is_finite(),
				"Missing projected brake surface"):
				return {}
			regions.append([low.x, low.y, high.x, high.y])
			var element_count: int = vertices.size() if indices.is_empty() else indices.size()
			if not _require(element_count % 3 == 0, "Brake surface has incomplete triangles"):
				return {}
			for offset: int in range(0, element_count, 3):
				var triangle: Array[float] = []
				for corner: int in range(3):
					var vertex_index: int = offset + corner if indices.is_empty() else indices[offset + corner]
					if not _require(vertex_index >= 0 and vertex_index < projected.size(), "Invalid brake vertex index"):
						return {}
					triangle.append(projected[vertex_index].x)
					triangle.append(projected[vertex_index].y)
				projected_triangles.append(triangle)
	materials.sort()
	if not _require(not regions.is_empty() and materials.has("RearBrakeLens")
		and unmounted.is_empty() and (not mounts.is_empty() if prepared else mounts.is_empty()),
		"Feedback capture requires the actual prepared or authored brake surfaces"):
		return {}
	return {"braking": kart.motion_brake, "emission_energy": finish.emission_energy_multiplier,
		"emission_enabled": finish.emission_enabled, "brake_regions_px": regions,
		"brake_triangles_px": projected_triangles,
		"binding_kind": "prepared_meshy" if prepared else "authored_surface",
		"source_lod": 0 if prepared else level, "materials": materials,
		"surface_bindings": surface_bindings, "brake_material_owner_id": finish.get_instance_id(),
		"mounts": mounts, "unmounted": unmounted,
		"scope": "Actual projected production surfaces and mount metadata; final visibility is checked in paired rasters."}


func _capture_feedback_views(kart: LumoRaceKart, design: String,
		pose_signature: String, mechanics_signature: String) -> bool:
	for level: int in [0, 1, 2]:
		kart.set_preview_detail(level == 0)
		var selection_distance: float = [0.0, 17.0, 37.0][level]
		if level > 0:
			camera.position = Vector3(0.0, 0.0, selection_distance)
			kart._update_detail(camera)
		if not _require(int(kart.production_vehicle.lod_level) == level,
			"Wrong LOD in brake pair: " + design):
			return false
		for view: Dictionary in [VIEWS[1], VIEWS[2]]:
			_set_camera(view)
			# Keep caption, camera, pose and mechanical transforms identical within each pair.
			caption.text = "%s | LOD%d | %s\nProduction brake feedback, fixed pose 0.60 s" % [
				str(FLEET.entry(design).name), level, str(view.id)]
			for amount: float in [0.0, 1.0]:
				kart.set_braking(amount)
				# The normal production material API is called while animation remains frozen.
				kart.production_vehicle.set_braking(kart.motion_brake)
				await _settle()
				if not _require(_pose_signature(kart) == pose_signature
					and _mechanics_signature(kart) == mechanics_signature,
					"Brake pair changed driver pose or mechanical anchors: " + design):
					return false
				var feedback: Dictionary = _feedback_record(kart)
				if feedback.is_empty():
					return false
				var state: String = "on" if amount > 0.5 else "off"
				var filename: String = "%s_lod%d_%s_brake_%s.png" % [design, level, str(view.id), state]
				var record: Dictionary = _write_raster(filename)
				if record.is_empty():
					return false
				record.merge({"design_id": design, "lod": level, "state": state,
					"camera": _camera_record(view), "lod_selection_distance_m": selection_distance,
					"pose_sha256": pose_signature, "mechanics_sha256": mechanics_signature,
					"feedback": feedback, "exterior": _exterior_record(kart)})
				feedback_captures.append(record)
				print("[NextGenFleet] FEEDBACK ", filename)
	kart.set_braking(0.0)
	kart.production_vehicle.set_braking(0.0)
	return true


func _capture_design(design: String) -> bool:
	var kart: LumoRaceKart = VEHICLE.new() as LumoRaceKart
	kart.set_preview_detail(true)
	kart.configure("fox", Color("76d9ff"), design)
	kart.set_animated_lumo_enabled(true)
	kart.set_graphics_quality(PROFILE)
	# Disable every autonomous child clock before the first frame is yielded.
	# The existing vehicle method alone advances the real pose by a fixed 18 ticks.
	kart.process_mode = Node.PROCESS_MODE_DISABLED
	pivot.add_child(kart)
	if not _require(is_instance_valid(kart.production_vehicle), "Procedural fallback is forbidden: " + design):
		kart.queue_free()
		return false
	if not _require(is_instance_valid(kart.lumo_animation)
		and is_instance_valid(kart.production_lumo_seat)
		and kart.lumo_animation.actor.is_usable(), "Original Lumo/seat binding missing: " + design):
		kart.queue_free()
		return false
	if not _require(kart.look.is_empty() and kart.wheel_pivots.size() == 4
		and kart.wheel_rotors.size() == 4, "Factory look/mechanics contract: " + design):
		kart.queue_free()
		return false
	for part: Variant in kart.production_vehicle.mounted_parts.values():
		if not _require(str(part) == "serie", "Non-stock part in fleet capture: " + design):
			kart.queue_free()
			return false
	var driver_visual: Node3D = kart.lumo_animation.actor.visual as Node3D
	var driver_path: String = driver_visual.scene_file_path
	var shell_path: String = str(kart.production_vehicle.shell_path)
	var meshy_path: String = str(kart.production_vehicle.meshy_shell_path)
	var expected_meshy: String = PRODUCTION.MESHY_SHELL_DIRECTORY + design + ".glb"
	if FileAccess.file_exists(expected_meshy):
		if not _require(meshy_path == expected_meshy
			and is_instance_valid(kart.production_vehicle.meshy_close_mesh)
			and kart.production_vehicle.meshy_close_mesh.visible
			and kart.production_vehicle.meshy_lod_meshes.size() == 3
			and kart.production_vehicle.meshy_lod_paths.size() == 3
			and str(kart.production_vehicle.meshy_fallback_reason).is_empty(),
			"Present Meshy source was silently replaced by a fallback: " + design):
			kart.queue_free()
			return false
	var sources: Array[String] = [shell_path, driver_path]
	for path: String in kart.production_vehicle.source_paths:
		if not sources.has(path):
			sources.append(path)
	for path: String in sources:
		if not _register_source(path):
			kart.queue_free()
			return false
	kart.set_motion(0.0, 0.0, false, false)
	_set_camera(VIEWS[0])
	for tick: int in range(POSE_STEPS):
		kart._process(POSE_STEP_SECONDS)
	var skeleton: Skeleton3D = kart.lumo_animation.actor.skeleton as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	var pose_signature: String = _pose_signature(kart)
	var mechanics_signature: String = _mechanics_signature(kart)
	if not _require(is_equal_approx(kart.animation_time, POSE_STEP_SECONDS * POSE_STEPS),
		"Unexpected autonomous animation clock: " + design):
		kart.queue_free()
		return false
	var design_record: Dictionary = {
		"design_id": design, "name": str(FLEET.entry(design).name),
		"mechanical_platform": str(kart.production_vehicle.variant),
		"stock_look": true, "mounted_parts": kart.production_vehicle.mounted_parts.duplicate(),
		"driver_id": "fox", "driver_model": driver_path,
		"driver_load_kind": str(kart.lumo_animation.actor.model_load_kind),
		"driver_bones": skeleton.get_bone_count(), "driver_clip": str(kart.lumo_animation.actor.current_behavior),
		"driver_clip_position_s": float(kart.lumo_animation.actor.player.current_animation_position),
		"vehicle_animation_time_s": kart.animation_time,
		"pose_sha256": pose_signature, "mechanics_sha256": mechanics_signature,
		"shell_source": shell_path, "meshy_source": meshy_path,
		"meshy_lod_sources": kart.production_vehicle.meshy_lod_paths.duplicate(),
		"sources": sources,
	}
	for view: Dictionary in VIEWS:
		if not await _capture_view(kart, design, view, 0, 0.0, pose_signature, mechanics_signature):
			kart.queue_free()
			return false
	kart.set_preview_detail(false)
	for level: int in [1, 2]:
		var selection_distance: float = 17.0 if level == 1 else 37.0
		camera.position = Vector3(0.0, 0.0, selection_distance)
		kart._update_detail(camera)
		if not await _capture_view(kart, design, VIEWS[0], level, selection_distance,
			pose_signature, mechanics_signature):
			kart.queue_free()
			return false
	if not await _capture_feedback_views(kart, design,
		pose_signature, mechanics_signature):
		kart.queue_free()
		return false
	designs.append(design_record)
	kart.queue_free()
	await _settle()
	return true


func _build_stage() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	var built: Dictionary = STAGE.build(stage, Color("45d9ef"), false)
	pivot = built.pivot as Node3D
	camera = built.camera as Camera3D
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = CAMERA_SIZE
	camera.near = 0.05
	camera.far = 60.0
	camera.make_current()
	for child: Node in stage.get_children():
		if child is WorldEnvironment:
			var environment: Environment = (child as WorldEnvironment).environment
			environment.background_mode = Environment.BG_COLOR
			environment.background_color = Color("0c1d36")
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.015
	var floor_material: StandardMaterial3D = StandardMaterial3D.new()
	floor_material.albedo_color = Color("213650")
	floor_material.roughness = 0.80
	floor_mesh.material_override = floor_material
	stage.add_child(floor_mesh)
	var layer: CanvasLayer = CanvasLayer.new()
	root.add_child(layer)
	caption = Label.new()
	caption.position = Vector2(28.0, 20.0)
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_color", Color("edf7ff"))
	layer.add_child(caption)


func _run() -> void:
	var version: Dictionary = Engine.get_version_info()
	var hex_sha: RegEx = RegEx.new()
	hex_sha.compile("^[0-9a-f]{40}$")
	if not _require(hex_sha.search(product_sha) != null and hex_sha.search(harness_sha) != null,
		"Exact product and separate harness commit IDs are required"):
		quit(2)
		return
	if not _require(int(version.major) == 4 and int(version.minor) == 6 and int(version.patch) == 3
		and str(version.get("hash", "")).begins_with("7d41c59c4"), "Godot 4.6.3 official build required"):
		quit(2)
		return
	if not _require(DisplayServer.get_name() != "headless"
		and RenderingServer.get_current_rendering_method() == "gl_compatibility",
		"A real GL Compatibility renderer is required"):
		quit(2)
		return
	if not _require(output_dir.is_absolute_path()
		and DirAccess.make_dir_recursive_absolute(output_dir) == OK
		and DirAccess.get_files_at(output_dir).is_empty(), "Output must be a new empty absolute directory"):
		quit(2)
		return
	var ids: Array[String] = FLEET.ids()
	var unique: Dictionary = {}
	for design: String in ids:
		unique[design] = true
		if not _require(PRODUCTION.supports(design), "Unsupported production design: " + design):
			quit(1)
			return
	if not _require(ids.size() == 24 and unique.size() == 24 and PRODUCTION.BODY_OF.size() == 24,
		"Expected exactly the 24 existing production designs"):
		quit(1)
		return
	for path: String in SOURCE_CODE:
		if not _register_source(path):
			quit(1)
			return
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	_build_stage()
	for view: Dictionary in VIEWS:
		_set_camera(view)
		caption.text = "Empty inspection stage | " + str(view.id)
		await _settle()
		var background: Dictionary = _write_raster("background_" + str(view.id) + ".png")
		if background.is_empty():
			quit(1)
			return
		background["camera"] = _camera_record(view)
		backgrounds.append(background)
	for design: String in ids:
		if not await _capture_design(design):
			quit(1)
			return
	var report: Dictionary = {
		"schema_version": 4, "result": "PASS", "product_source_commit": product_sha,
		"harness_source_commit": harness_sha, "harness_script_sha256": FileAccess.get_sha256(get_script().resource_path),
		"engine": version, "renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(), "display_server": DisplayServer.get_name(),
		"profile": PROFILE, "msaa": "4x", "viewport": [SIZE.x, SIZE.y],
		"scope": "Actual production vehicle/Original Lumo/stock materials and mechanics on the existing garage lighting stage. Frozen static inspection; no race, Android, hardware-GPU or FPS acceptance.",
		"lod_scope": "72 garage LOD0 views plus 48 distance-selected LOD1/LOD2 views enlarged with the same front inspection camera. Original Lumo is held identical; other drivers are not covered.",
		"pose": {"owner": "existing vehicle _process", "manual_steps": POSE_STEPS,
			"step_s": POSE_STEP_SECONDS, "autonomous_process_mode": "disabled",
			"speed_mps": 0.0, "steering": 0.0, "boost": false, "drift": false},
		"stage": "kart_stage.gd lights; plain diagnostic floor and opaque background; no vehicle material overrides",
		"source_files": source_files, "designs": designs, "captures": captures,
		"feedback_captures": feedback_captures, "feedback_capture_count": feedback_captures.size(),
		"feedback_scope": "All 24 designs (14 prepared Meshy and 10 authored-only) at three actual LODs; identical rear and side views with production brake amount 0 and 1. Frozen animation; no input-routing or device-performance claim.",
		"background_frames": backgrounds, "capture_count": captures.size(),
	}
	var output: FileAccess = FileAccess.open(output_dir.path_join("fleet-capture.json"), FileAccess.WRITE)
	if not _require(output != null, "Cannot write fleet manifest"):
		quit(1)
		return
	output.store_string(JSON.stringify(report, "\t") + "\n")
	output.close()
	print("[NextGenFleet] PASS designs=%d captures=%d backgrounds=%d" % [designs.size(), captures.size(), backgrounds.size()])
	print("[NextGenFleet] FEEDBACK PASS captures=%d" % feedback_captures.size())
	stage.queue_free()
	await _settle()
	quit(0)
