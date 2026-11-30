extends SceneTree

const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const GARAGE = preload("res://scripts/games/kart_garage_interior.gd")
const TUNING = preload("res://scripts/games/kart_tuning.gd")
const MESHY_FLEET: Array[String] = [
	"comet", "gecko_velo", "boru_rally", "glider", "nala_comet", "noa_tide", "iva_aurora",
	"turbo", "zuri_volt", "blitz", "terra", "koloss", "phantom", "stella",
]
const FEEDBACK = preload("res://scripts/games/kart_meshy_feedback.gd")
const LIGHT_COMPONENTS: Dictionary = {
	"comet": 4, "gecko_velo": 4, "boru_rally": 8, "glider": 2, "nala_comet": 6,
	"noa_tide": 3, "iva_aurora": 2, "turbo": 4, "zuri_volt": 4, "blitz": 2,
	"terra": 4, "koloss": 4, "phantom": 6, "stella": 4,
}
# Exact connected components in the unchanged authored LOD0 light materials.
# Nala carries two separate pairs of rear lenses.
const REAR_LIGHT_COMPONENTS: Dictionary = {
	"comet": 2, "gecko_velo": 2, "boru_rally": 2, "glider": 2, "nala_comet": 4,
	"noa_tide": 2, "iva_aurora": 2, "turbo": 2, "zuri_volt": 2, "blitz": 2,
	"terra": 2, "koloss": 2, "phantom": 2, "stella": 2,
}
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")

class MissingFarLod:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _meshy_source_paths() -> Array[String]:
		var paths: Array[String] = super._meshy_source_paths()
		paths[2] = "res://scripts/tests/fixtures/intentionally_absent_meshy_far_lod.glb"
		return paths


class UnreducedFarLod:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _meshy_source_paths() -> Array[String]:
		var paths: Array[String] = super._meshy_source_paths()
		paths[2] = paths[0]
		return paths


class ShiftedFarLod:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _load_meshy_source(path: String) -> Dictionary:
		var source: Dictionary = super._load_meshy_source(path)
		if path.ends_with("_lod2.glb") and not source.is_empty():
			var shifted: Transform3D = source.transform
			shifted.origin.x += 1.0
			source.transform = shifted
		return source


class MissingUvFarLod:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _load_meshy_source(path: String) -> Dictionary:
		var source: Dictionary = super._load_meshy_source(path)
		if path.ends_with("_lod2.glb") and not source.is_empty():
			var original: ArrayMesh = source.mesh as ArrayMesh
			var arrays: Array = original.surface_get_arrays(0)
			arrays[Mesh.ARRAY_TEX_UV] = null
			var malformed: ArrayMesh = ArrayMesh.new()
			malformed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			source.mesh = malformed
		return source


class MissingFeedbackLod:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _feedback_source_paths() -> Array[String]:
		var paths: Array[String] = super._feedback_source_paths()
		paths[2] = "res://scripts/tests/fixtures/intentionally_absent_feedback.res"
		return paths


class WrongFeedbackFamily:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _feedback_source_paths() -> Array[String]:
		var paths: Array[String] = super._feedback_source_paths()
		paths[1] = MESHY_FEEDBACK.DIRECTORY + "glider_lod1.res"
		return paths


class ShiftedFeedbackFrame:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _prepare_feedback_family(shell: Node3D, source: MeshInstance3D,
			family: Array[Dictionary], common_fit: Transform3D) -> Array[ArrayMesh]:
		common_fit.origin.x += 0.01
		return super._prepare_feedback_family(shell, source, family, common_fit)


class ChangedFeedbackBody:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _load_meshy_source(path: String) -> Dictionary:
		var source: Dictionary = super._load_meshy_source(path)
		if path.ends_with("_lod1.glb") and not source.is_empty():
			var original: ArrayMesh = source.mesh as ArrayMesh
			var arrays: Array = original.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
			points[0].y += 0.005
			arrays[Mesh.ARRAY_VERTEX] = points
			var changed: ArrayMesh = ArrayMesh.new()
			changed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			changed.surface_set_material(0, original.surface_get_material(0))
			source.mesh = changed
		return source


class MalformedPreparedAsset:
	extends "res://scripts/games/kart_production_vehicle.gd"
	var fault: String

	func _init(value: String) -> void:
		fault = value

	func _feedback_source_paths() -> Array[String]:
		var paths: Array[String] = super._feedback_source_paths()
		var original: ArrayMesh = ResourceLoader.load(paths[0], "ArrayMesh") as ArrayMesh
		var altered: ArrayMesh = ArrayMesh.new()
		for surface: int in range(original.get_surface_count()):
			var arrays: Array = original.surface_get_arrays(surface)
			if fault == "geometry" and surface == 0:
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
				points[0].z += 0.02
				arrays[Mesh.ARRAY_VERTEX] = points
			altered.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		for meta_name: StringName in original.get_meta_list():
			altered.set_meta(meta_name, original.get_meta(meta_name))
		if fault == "metadata":
			altered.set_meta("feedback_source_transform", "not a transform")
		var path: String = "user://intentionally_invalid_feedback_" + fault + ".res"
		assert(ResourceSaver.save(altered, path) == OK, "Invalid prepared regression resource must be writable")
		paths[0] = path
		return paths


class AutomaticDetailLod:
	extends "res://scripts/games/kart_production_vehicle.gd"

	func _load_meshy_source(path: String) -> Dictionary:
		var source: Dictionary = super._load_meshy_source(path)
		if path.ends_with("/comet.glb") and not source.is_empty():
			var original: ArrayMesh = source.mesh as ArrayMesh
			var arrays: Array = original.surface_get_arrays(0)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var automatic: ArrayMesh = ArrayMesh.new()
			automatic.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.01: indices.slice(0, 300)})
			automatic.surface_set_material(0, original.surface_get_material(0))
			source.mesh = automatic
		return source


var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		print("[MeshyKart] FAIL: ", label)


func _close_vec(a: Vector3, b: Vector3, epsilon := 0.002) -> bool:
	return (
		absf(a.x - b.x) <= epsilon
		and absf(a.y - b.y) <= epsilon
		and absf(a.z - b.z) <= epsilon
	)


func _settle_frame() -> void:
	# Same-callback build/free destroys materials before Compatibility processes
	# their deferred updates. Exercise each LOD through a frame before teardown.
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func _source_manifest() -> void:
	var manifest_path: String = PRODUCTION.MESHY_LOD_DIRECTORY + "manifest.json"
	_check(FileAccess.file_exists(manifest_path), "derived exterior source manifest exists")
	if not FileAccess.file_exists(manifest_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	_check(parsed is Dictionary, "derived exterior source manifest is an object")
	if not parsed is Dictionary:
		return
	var manifest: Dictionary = parsed
	_check(int(manifest.get("schema_version", 0)) == 1, "known derived exterior manifest schema")
	_check(str(manifest.get("source_revision", "")) == "a67345d72a5c055d56fa4447c964a02deddc564e",
		"derivations name the exact unchanged original production revision")
	var contract: Dictionary = manifest.get("contract", {})
	var budgets: Dictionary = contract.get("lod_triangle_budget_proposals", {})
	_check(budgets.size() == 2
		and int(budgets.get("1", 0)) == PRODUCTION.MESHY_LOD_TRIANGLE_BUDGETS[1]
		and int(budgets.get("2", 0)) == PRODUCTION.MESHY_LOD_TRIANGLE_BUDGETS[2],
		"manifest states the same fixed LOD limits as the production loader")
	var entries: Array = manifest.get("vehicles", [])
	_check(entries.size() == MESHY_FLEET.size(), "one derivation record per existing Meshy design")
	var seen: Dictionary = {}
	for entry: Dictionary in entries:
		var id: String = str(entry.get("id", ""))
		_check(MESHY_FLEET.has(id) and not seen.has(id), "derivation records have exact unique design IDs")
		seen[id] = true
		var original: Dictionary = entry.get("source", {})
		var original_path: String = PRODUCTION.MESHY_SHELL_DIRECTORY + id + ".glb"
		_check("res://" + str(original.get("path", "")) == original_path,
			id + " manifest original path")
		_check(FileAccess.get_sha256(original_path) == str(original.get("sha256", "")),
			id + " original geometry and embedded texture bytes are unchanged")
		var lods: Array = entry.get("lods", [])
		_check(lods.size() == 2, id + " two exact derived resources in manifest")
		for index: int in range(lods.size()):
			var lod: Dictionary = lods[index]
			var level: int = index + 1
			var path: String = PRODUCTION.MESHY_LOD_DIRECTORY + id + "_lod%d.glb" % level
			_check(int(lod.get("level", 0)) == level and "res://" + str(lod.get("path", "")) == path,
				id + " manifest LOD%d has exact ordered path" % level)
			_check(FileAccess.get_sha256(path) == str(lod.get("sha256", "")),
				id + " imported LOD%d bytes match the validated derivation" % level)
			_check(int(lod.get("triangle_budget_proposal", 0)) == PRODUCTION.MESHY_LOD_TRIANGLE_BUDGETS[level]
				and int(lod.get("triangles", 0)) > 0
				and int(lod.get("triangles", 0)) <= PRODUCTION.MESHY_LOD_TRIANGLE_BUDGETS[level],
				id + " manifest LOD%d stays inside its explicit fixed triangle limit" % level)
			_check(int(lod.get("mesh_count", 0)) == 1 and int(lod.get("primitive_count", 0)) == 1,
				id + " manifest LOD%d has one exterior surface" % level)
			_check(int(lod.get("material_count", -1)) == 0 and int(lod.get("image_count", -1)) == 0
				and int(lod.get("texture_count", -1)) == 0,
				id + " derived LOD%d cannot duplicate or replace original textures" % level)
			_check(bool(lod.get("uv0_present", false)) and bool(lod.get("normals_valid", false))
				and bool(lod.get("node_transform_identity", false)),
				id + " validated source-space UV/normal/transform contract at LOD%d" % level)
	for id: String in MESHY_FLEET:
		_check(seen.has(id), id + " remains covered by source derivation manifest")


func _family(kart: PRODUCTION, id: String) -> void:
	_check(kart.meshy_lod_meshes.size() == 3 and kart.meshy_lod_paths.size() == 3,
		id + " complete original-derived exterior family")
	if kart.meshy_lod_meshes.size() != 3:
		return
	_check(kart.source_paths.size() == 10 and kart.source_paths.has(kart.shell_path),
		id + " mechanical, fallback and derived resource provenance")
	var close: MeshInstance3D = kart.meshy_close_mesh
	var original: StandardMaterial3D = close.mesh.surface_get_material(0) as StandardMaterial3D
	var finish: ShaderMaterial = close.get_active_material(0) as ShaderMaterial
	_check(original != null and original.albedo_texture != null, id + " original textured material")
	_check(finish != null, id + " current paint adapter is active")
	if finish != null and original != null:
		_check(finish.get_shader_parameter("original_albedo") == original.albedo_texture,
			id + " exact original texture remains shared")
		_check(finish.get_shader_parameter("original_albedo_factor").is_equal_approx(original.albedo_color),
			id + " original albedo factor remains intact")
	var previous_triangles: int = 0
	for level: int in range(3):
		var exterior: MeshInstance3D = kart.meshy_lod_meshes[level]
		var expected_path: String = (
			PRODUCTION.MESHY_SHELL_DIRECTORY + id + ".glb" if level == 0
			else PRODUCTION.MESHY_LOD_DIRECTORY + id + "_lod%d.glb" % level
		)
		_check(kart.meshy_lod_paths[level] == expected_path and kart.source_paths.has(expected_path),
			id + " exact exterior source at LOD%d" % level)
		_check(exterior.get_meta("source_path") == expected_path
			and exterior.get_meta("lod_family_source") == kart.meshy_shell_path,
			id + " exterior belongs to the original design at LOD%d" % level)
		_check(exterior.mesh.get_surface_count() == 1, id + " stable material surface at LOD%d" % level)
		_check(exterior.get_active_material(0) == finish,
			id + " same vehicle-owned material at LOD%d" % level)
		var arrays: Array = exterior.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		_check(vertices.size() > 0 and vertices.size() == normals.size() and vertices.size() == uv.size(),
			id + " actual UV and normal arrays remain complete at LOD%d" % level)
		var valid_normals: bool = true
		for normal: Vector3 in normals:
			if not normal.is_finite() or absf(normal.length_squared() - 1.0) > 0.02:
				valid_normals = false
		_check(valid_normals, id + " finite unit normals at LOD%d" % level)
		var valid_uv: bool = true
		for coordinate: Vector2 in uv:
			if not coordinate.is_finite():
				valid_uv = false
		_check(valid_uv, id + " finite original texture coordinates at LOD%d" % level)
		var triangles: int = (indices.size() if not indices.is_empty() else vertices.size()) / 3
		if level > 0:
			_check(triangles < previous_triangles and triangles <= PRODUCTION.MESHY_LOD_TRIANGLE_BUDGETS[level],
				id + " decreasing measured exterior triangle budget at LOD%d" % level)
		previous_triangles = triangles
		var close_box: AABB = close.global_transform * close.get_aabb()
		var exterior_box: AABB = exterior.global_transform * exterior.get_aabb()
		var tolerance: float = close_box.size[close_box.size.max_axis_index()] * 0.025
		_check(_close_vec(close_box.position, exterior_box.position, tolerance)
			and _close_vec(close_box.end, exterior_box.end, tolerance),
			id + " actual transformed exterior retains its envelope at LOD%d" % level)


func _family_visibility(kart: PRODUCTION, id: String, selected: int) -> void:
	for level: int in range(3):
		var authored: MeshInstance3D = kart.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
		_check(authored != null and not authored.visible,
			id + " different authored exterior stays hidden at selected LOD%d" % selected)
		if kart.meshy_lod_meshes.size() == 3:
			_check(kart.meshy_lod_meshes[level].is_visible_in_tree() == (level == selected),
				id + " exactly one original-derived exterior at selected LOD%d" % selected)



func _raw_body(surfaces: Array) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.set("_surfaces", surfaces)
	return mesh


func _body_contract_case(data: Dictionary, expected: String, reference: Variant,
		accepted: bool, label: String) -> void:
	var mesh: ArrayMesh = _raw_body([data])
	_check(FEEDBACK.body_matches(mesh, expected, reference) == accepted, label)


func _feedback_body_contract() -> void:
	var scene: Node = (ResourceLoader.load(PRODUCTION.MESHY_SHELL_DIRECTORY + "comet.glb", "PackedScene") as PackedScene).instantiate()
	var instance: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var body: ArrayMesh = instance.mesh as ArrayMesh
	var expected: String = FEEDBACK.fingerprint(body)
	var reference: Dictionary = FEEDBACK.body_reference(body)
	var data: Dictionary = RenderingServer.mesh_get_surface(body.get_rid(), 0)
	_check(str(reference.get("kind", "")) == FEEDBACK.BODY_BINDING_KIND,
		"real Comet body exercises the known compressed TBN-angle contract")
	_check(FEEDBACK.body_matches(body, expected, reference), "exact original body is accepted")
	_check(FEEDBACK.body_matches(body, expected, {"kind": "raw_exact_v1"}),
		"exact raw fallback remains exact")
	var angles: PackedByteArray = reference.angles
	var vertex: int = 0
	while vertex < int(reference.vertex_count):
		var value: int = angles.decode_u16(vertex * 2)
		if value > 2 and value < 32764 or value > 32770 and value < 65533:
			break
		vertex += 1
	_check(vertex < int(reference.vertex_count), "known body has a non-boundary angle for negative fixtures")
	if vertex >= int(reference.vertex_count):
		scene.free()
		return
	var offset: int = vertex * 8 + 6
	var original_angle: int = angles.decode_u16(vertex * 2)
	for step: int in [-2, -1, 1, 2]:
		var changed: Dictionary = data.duplicate(true)
		var bytes: PackedByteArray = changed.vertex_data
		bytes.encode_u16(offset, original_angle + step)
		changed.vertex_data = bytes
		_body_contract_case(changed, expected, reference, absi(step) == 1,
			"TBN delta %d respects the measured one-step limit" % step)
		if step == 1:
			_body_contract_case(changed, expected, {"kind": "raw_exact_v1"}, false,
				"exact fallback never admits a quantized difference")
			var altered_reference: Dictionary = reference.duplicate(true)
			var altered_angles: PackedByteArray = altered_reference.angles
			altered_angles.encode_u16(vertex * 2, original_angle + 1)
			altered_reference.angles = altered_angles
			_body_contract_case(changed, expected, altered_reference, false,
				"changed body plus changed reference cannot bypass the original full hash")
			var changed_mesh: ArrayMesh = _raw_body([changed])
			var before: String = FEEDBACK.fingerprint(changed_mesh)
			_check(FEEDBACK.body_matches(changed_mesh, expected, reference),
				"one-step difference is accepted beside the raw fingerprint cache")
			_check(FEEDBACK.fingerprint(changed_mesh) == before and before != expected,
				"bounded matching does not overwrite the exact raw fingerprint cache")
	var faults: Array[String] = ["position", "tbn_axis", "uv", "index", "aabb", "uv_scale"]
	for fault: String in faults:
		var changed: Dictionary = data.duplicate(true)
		var bytes: PackedByteArray = changed.vertex_data
		bytes.encode_u16(offset, original_angle + 1)
		if fault == "position":
			bytes[0] ^= 1
		elif fault == "tbn_axis":
			bytes[int(reference.vertex_count) * 8] ^= 1
		changed.vertex_data = bytes
		if fault == "uv":
			var attributes: PackedByteArray = changed.attribute_data
			attributes[0] ^= 1
			changed.attribute_data = attributes
		elif fault == "index":
			var indices: PackedByteArray = changed.index_data
			var first: int = indices.decode_u16(0)
			indices.encode_u16(0, indices.decode_u16(2))
			indices.encode_u16(2, first)
			changed.index_data = indices
		elif fault == "aabb":
			var box: AABB = changed.aabb
			box.position.x += 0.001
			changed.aabb = box
		elif fault == "uv_scale":
			var scale: Vector4 = changed.uv_scale
			scale.x += 0.001
			changed.uv_scale = scale
		_body_contract_case(changed, expected, reference, false,
			"one-step TBN allowance still rejects changed " + fault)
	for value: Variant in [null, [], "wrong", {"kind": "unknown"}, {"kind": FEEDBACK.BODY_BINDING_KIND}]:
		_check(not FEEDBACK.body_matches(body, expected, value),
			"missing or malformed body reference fails closed")
	for fault: String in ["short", "long", "type", "count", "format"]:
		var changed: Dictionary = reference.duplicate(true)
		if fault == "short":
			changed.angles = angles.slice(0, angles.size() - 2)
		elif fault == "long":
			var extended: PackedByteArray = angles.duplicate()
			extended.append_array(PackedByteArray([0, 0]))
			changed.angles = extended
		elif fault == "type":
			changed.angles = []
		elif fault == "count":
			changed.vertex_count = int(reference.vertex_count) + 1
		else:
			changed.format = int(reference.format) ^ 1
		_check(not FEEDBACK.body_matches(body, expected, changed),
			"body reference rejects wrong " + fault)
	for pair: Vector2i in [Vector2i(0, 1), Vector2i(65535, 65534),
			Vector2i(32765, 32766), Vector2i(32768, 32769), Vector2i(0, 65535),
			Vector2i(65535, 0), Vector2i(32766, 32767), Vector2i(32767, 32768),
			Vector2i(32768, 32767)]:
		var first: Dictionary = data.duplicate(true)
		var first_bytes: PackedByteArray = first.vertex_data
		first_bytes.encode_u16(offset, pair.x)
		first.vertex_data = first_bytes
		var first_mesh: ArrayMesh = _raw_body([first])
		var first_hash: String = FEEDBACK.fingerprint(first_mesh)
		var first_reference: Dictionary = FEEDBACK.body_reference(first_mesh)
		var second: Dictionary = first.duplicate(true)
		var second_bytes: PackedByteArray = second.vertex_data
		second_bytes.encode_u16(offset, pair.y)
		second.vertex_data = second_bytes
		var allowed: bool = pair.x != 32767 and pair.y != 32767 and (pair.x & 32768) == (pair.y & 32768) and absi(pair.x - pair.y) <= 1
		_body_contract_case(second, first_hash, first_reference, allowed,
			"TBN boundary %d to %d preserves sign and forbids wraparound" % [pair.x, pair.y])
	var multiple: ArrayMesh = _raw_body([data.duplicate(true), data.duplicate(true)])
	_check(not FEEDBACK.body_matches(multiple, expected, reference),
		"multi-surface bodies cannot enter the bounded single-surface path")
	var arrays: Array = body.surface_get_arrays(0)
	var uncompressed: ArrayMesh = ArrayMesh.new()
	uncompressed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_check(not FEEDBACK.body_matches(uncompressed, expected, reference),
		"uncompressed format cannot enter the bounded path")
	_check(FEEDBACK.body_matches(uncompressed, FEEDBACK.fingerprint(uncompressed), FEEDBACK.body_reference(uncompressed)),
		"uncompressed bodies retain an exact raw fallback")
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(body.surface_get_array_len(0))
	colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	var extra_attribute: ArrayMesh = ArrayMesh.new()
	extra_attribute.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	_check(not FEEDBACK.body_matches(extra_attribute, expected, reference),
		"an added attribute format cannot enter the bounded path")
	scene.free()


func _source_contract_case(surfaces: Array, expected: String, reference: Variant,
		accepted: bool, label: String) -> void:
	var mesh: ArrayMesh = _raw_body(surfaces)
	_check(FEEDBACK.source_matches(mesh, expected, reference) == accepted, label)


func _feedback_source_contract() -> void:
	var scene: Node = (ResourceLoader.load("res://assets/kart/production/fleet/comet.glb", "PackedScene") as PackedScene).instantiate()
	var instance: MeshInstance3D = scene.find_child("LOD0", true, false) as MeshInstance3D
	var source: ArrayMesh = instance.mesh as ArrayMesh
	var expected: String = FEEDBACK.fingerprint(source)
	var reference: Dictionary = FEEDBACK.source_reference(source)
	var surfaces: Array = []
	for surface: int in range(source.get_surface_count()):
		surfaces.append(RenderingServer.mesh_get_surface(source.get_rid(), surface))
	_check(str(reference.get("kind", "")) == FEEDBACK.SOURCE_BINDING_KIND
		and int(reference.get("surface_count", 0)) == 8, "authored Comet exercises eight ordered source surfaces")
	_check(FEEDBACK.source_matches(source, expected, reference), "exact authored source is accepted")
	var known: int = -1
	var unknown: int = -1
	for surface: int in range(source.get_surface_count()):
		var item: Dictionary = reference.surfaces[surface]
		if str(item.kind) == FEEDBACK.BODY_BINDING_KIND and known < 0:
			known = surface
		elif str(item.kind) == "raw_exact_v1" and unknown < 0:
			unknown = surface
	_check(known >= 0 and unknown >= 0, "authored source exercises compressed and exact uncompressed layouts together")
	if known < 0 or unknown < 0:
		scene.free()
		return
	var angles: PackedByteArray = reference.surfaces[known].angles
	var vertex: int = 0
	while vertex < int(reference.surfaces[known].vertex_count):
		var value: int = angles.decode_u16(vertex * 2)
		if value > 2 and value < 32764 or value > 32770 and value < 65533:
			break
		vertex += 1
	_check(vertex < int(reference.surfaces[known].vertex_count), "source has a non-boundary TBN angle for negative fixtures")
	if vertex >= int(reference.surfaces[known].vertex_count):
		scene.free()
		return
	var offset: int = vertex * 8 + 6
	var original_angle: int = angles.decode_u16(vertex * 2)
	for step: int in [-2, -1, 1, 2]:
		var changed: Array = surfaces.duplicate(true)
		var bytes: PackedByteArray = changed[known].vertex_data
		bytes.encode_u16(offset, original_angle + step)
		changed[known].vertex_data = bytes
		_source_contract_case(changed, expected, reference, absi(step) == 1,
			"source TBN delta %d respects the measured one-step limit" % step)
		if step == 1:
			var altered_reference: Dictionary = reference.duplicate(true)
			var altered_angles: PackedByteArray = altered_reference.surfaces[known].angles
			altered_angles.encode_u16(vertex * 2, original_angle + 1)
			altered_reference.surfaces[known].angles = altered_angles
			_source_contract_case(changed, expected, altered_reference, false,
				"changed source plus changed reference cannot bypass its original complete hash")
			var changed_mesh: ArrayMesh = _raw_body(changed)
			var before: String = FEEDBACK.fingerprint(changed_mesh)
			_check(FEEDBACK.source_matches(changed_mesh, expected, reference),
				"source allowance is accepted beside the exact raw fingerprint cache")
			_check(before != expected and FEEDBACK.fingerprint(changed_mesh) == before,
				"source matching never overwrites the exact fingerprint cache")
			var exact_reference: Dictionary = reference.duplicate(true)
			exact_reference.surfaces[known].kind = "raw_exact_v1"
			_source_contract_case(changed, expected, exact_reference, false,
				"a source surface designated exact never gains TBN tolerance")
	for fault: String in ["position", "tbn_axis", "uv", "index", "aabb", "uv_scale", "uncompressed"]:
		var changed: Array = surfaces.duplicate(true)
		var bytes: PackedByteArray = changed[known].vertex_data
		bytes.encode_u16(offset, original_angle + 1)
		if fault == "position":
			bytes[0] ^= 1
		elif fault == "tbn_axis":
			bytes[int(reference.surfaces[known].vertex_count) * 8] ^= 1
		changed[known].vertex_data = bytes
		if fault == "uv":
			var attributes: PackedByteArray = changed[known].attribute_data
			attributes[0] ^= 1
			changed[known].attribute_data = attributes
		elif fault == "index":
			var indices: PackedByteArray = changed[known].index_data
			var first: int = indices.decode_u16(0)
			indices.encode_u16(0, indices.decode_u16(2))
			indices.encode_u16(2, first)
			changed[known].index_data = indices
		elif fault == "aabb":
			var box: AABB = changed[known].aabb
			box.position.x += 0.001
			changed[known].aabb = box
		elif fault == "uv_scale":
			var scale: Vector4 = changed[known].uv_scale
			scale.x += 0.001
			changed[known].uv_scale = scale
		elif fault == "uncompressed":
			var uncompressed: PackedByteArray = changed[unknown].vertex_data
			uncompressed[0] ^= 1
			changed[unknown].vertex_data = uncompressed
		_source_contract_case(changed, expected, reference, false,
			"source TBN allowance still rejects changed " + fault)
	for value: Variant in [null, [], "wrong", {}, {"kind": "unknown"},
			{"kind": FEEDBACK.SOURCE_BINDING_KIND}]:
		_check(not FEEDBACK.source_matches(source, expected, value),
			"missing or malformed source reference fails closed")
	for fault: String in ["surface_count", "surface_count_type", "surface_list_type", "missing_surface",
			"extra_surface", "surface_type", "surface_kind", "short", "long", "angles_type",
			"vertex_count", "format", "format_type", "unknown_as_compressed"]:
		var changed: Dictionary = reference.duplicate(true)
		if fault == "surface_count":
			changed.surface_count = source.get_surface_count() + 1
		elif fault == "surface_count_type":
			changed.surface_count = float(source.get_surface_count())
		elif fault == "surface_list_type":
			changed.surfaces = {}
		elif fault == "missing_surface":
			changed.surfaces.pop_back()
		elif fault == "extra_surface":
			changed.surfaces.append(reference.surfaces[0].duplicate(true))
		elif fault == "surface_type":
			var untyped: Array = []
			untyped.append_array(changed.surfaces)
			untyped[known] = "invalid"
			changed.surfaces = untyped
		elif fault == "surface_kind":
			changed.surfaces[known].kind = "unrecognized"
		elif fault == "short":
			changed.surfaces[known].angles = angles.slice(0, angles.size() - 2)
		elif fault == "long":
			var extended: PackedByteArray = angles.duplicate()
			extended.append_array(PackedByteArray([0, 0]))
			changed.surfaces[known].angles = extended
		elif fault == "angles_type":
			changed.surfaces[known].angles = []
		elif fault == "vertex_count":
			changed.surfaces[known].vertex_count += 1
		elif fault == "format":
			changed.surfaces[known].format ^= 1
		elif fault == "format_type":
			changed.surfaces[known].format = str(changed.surfaces[known].format)
		elif fault == "unknown_as_compressed":
			changed.surfaces[unknown].kind = FEEDBACK.BODY_BINDING_KIND
			changed.surfaces[unknown].angles = PackedByteArray()
		_check(not FEEDBACK.source_matches(source, expected, changed),
			"source reference rejects wrong " + fault)
	for fault: String in ["removed", "added", "reordered"]:
		var changed: Array = surfaces.duplicate(true)
		if fault == "removed":
			changed.pop_back()
		elif fault == "added":
			changed.append(surfaces[0].duplicate(true))
		else:
			var first: Dictionary = changed[0]
			changed[0] = changed[1]
			changed[1] = first
		_source_contract_case(changed, expected, reference, false, "source surfaces cannot be " + fault)
	for pair: Vector2i in [Vector2i(0, 1), Vector2i(65535, 65534),
			Vector2i(32765, 32766), Vector2i(32768, 32769), Vector2i(0, 65535),
			Vector2i(65535, 0), Vector2i(32766, 32767), Vector2i(32767, 32768),
			Vector2i(32768, 32767)]:
		var first: Array = surfaces.duplicate(true)
		var first_bytes: PackedByteArray = first[known].vertex_data
		first_bytes.encode_u16(offset, pair.x)
		first[known].vertex_data = first_bytes
		var first_mesh: ArrayMesh = _raw_body(first)
		var first_reference: Dictionary = FEEDBACK.source_reference(first_mesh)
		var first_hash: String = FEEDBACK.fingerprint(first_mesh)
		var second: Array = first.duplicate(true)
		var second_bytes: PackedByteArray = second[known].vertex_data
		second_bytes.encode_u16(offset, pair.y)
		second[known].vertex_data = second_bytes
		var allowed: bool = pair.x != 32767 and pair.y != 32767 and (pair.x & 32768) == (pair.y & 32768) and absi(pair.x - pair.y) <= 1
		_source_contract_case(second, first_hash, first_reference, allowed,
			"source TBN boundary %d to %d preserves handedness and forbids wraparound" % [pair.x, pair.y])
	_check(not FEEDBACK.source_matches(null, expected, reference), "missing source mesh fails closed")
	_check(not FEEDBACK.source_matches(source, "short", reference), "invalid expected source digest fails closed")
	scene.free()


func _feedback_manifest() -> void:
	var path: String = FEEDBACK.DIRECTORY + "manifest.json"
	_check(FileAccess.file_exists(path), "prepared feedback manifest exists")
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(parsed is Dictionary, "prepared feedback manifest is an object")
	if not parsed is Dictionary:
		return
	var manifest: Dictionary = parsed
	_check(int(manifest.get("schema_version", 0)) == FEEDBACK.SCHEMA_VERSION
		and bool(manifest.get("complete", false)) and (manifest.get("failures", []) as Array).is_empty(),
		"prepared feedback records a complete successful generation")
	var contract: Dictionary = (manifest.get("contract", {}) as Dictionary).get("body_binding", {})
	_check(str(contract.get("kind", "")) == FEEDBACK.BODY_BINDING_KIND
		and int(contract.get("known_surface_format", 0)) == FEEDBACK.BODY_BINDING_FORMAT
		and int(contract.get("maximum_tbn_angle_u16_delta", -1)) == FEEDBACK.BODY_TBN_MAX_STEP
		and bool(contract.get("same_tangent_handedness", false))
		and bool(contract.get("all_other_raw_bytes_exact", false))
		and str(contract.get("unknown_formats", "")) == "exact_raw_fingerprint",
		"prepared manifest declares only the measured bounded TBN-angle contract")
	var source_contract: Dictionary = (manifest.get("contract", {}) as Dictionary).get("source_binding", {})
	_check(str(source_contract.get("kind", "")) == FEEDBACK.SOURCE_BINDING_KIND
		and int(source_contract.get("known_surface_format", 0)) == FEEDBACK.BODY_BINDING_FORMAT
		and int(source_contract.get("maximum_tbn_angle_u16_delta", -1)) == FEEDBACK.BODY_TBN_MAX_STEP
		and bool(source_contract.get("same_tangent_handedness", false))
		and bool(source_contract.get("all_other_raw_bytes_exact", false))
		and str(source_contract.get("surface_order", "")) == "exact"
		and str(source_contract.get("unknown_formats", "")) == "exact_raw_fingerprint",
		"prepared manifest binds all ordered source surfaces with only the measured angle allowance")
	var sources: Dictionary = manifest.get("generator_sources", {})
	_check(sources.size() == 3, "feedback binds generator, geometry helper and production fit code")
	for relative: String in sources:
		_check(FileAccess.get_sha256("res://" + relative) == str(sources[relative]),
			"prepared feedback code binding: " + relative)
	var vehicles: Array = manifest.get("vehicles", [])
	_check(vehicles.size() == MESHY_FLEET.size(), "feedback manifest includes all fourteen designs")
	var seen: Dictionary = {}
	for vehicle: Dictionary in vehicles:
		var id: String = str(vehicle.get("id", ""))
		_check(MESHY_FLEET.has(id) and not seen.has(id), "unique known feedback design: " + id)
		seen[id] = true
		for relative: String in vehicle.get("sources", {}):
			_check(FileAccess.get_sha256("res://" + relative) == str(vehicle.sources[relative]),
				id + " feedback exact imported source: " + relative)
		var outputs: Array = vehicle.get("outputs", [])
		_check(outputs.size() == 3, id + " has a complete prepared three-LOD family")
		for output: Dictionary in outputs:
			var level: int = int(output.get("lod", -1))
			var expected: String = FEEDBACK.DIRECTORY + "%s_lod%d.res" % [id, level]
			_check(level >= 0 and level <= 2 and "res://" + str(output.get("path", "")) == expected,
				id + " exact prepared output path")
			_check(FileAccess.get_sha256(expected) == str(output.get("sha256", "")),
				id + " prepared LOD%d raw resource hash" % level)


func _feedback_material(kart: PRODUCTION, level: int, material_name: String) -> StandardMaterial3D:
	for candidate: MeshInstance3D in kart._lod_meshes[level]:
		if not bool(candidate.get_meta("fleet_feedback_only", false)):
			continue
		for surface: int in range(candidate.mesh.get_surface_count()):
			var original: Material = candidate.mesh.surface_get_material(surface)
			if original != null and original.resource_name == material_name:
				return candidate.get_active_material(surface) as StandardMaterial3D
	return null


func _mounted_geometry(kart: PRODUCTION, feedback: MeshInstance3D, level: int, id: String,
		plans: Array) -> Array:
	var body: MeshInstance3D = kart.meshy_lod_meshes[level]
	var raw_surface: Dictionary = RenderingServer.mesh_get_surface(body.mesh.get_rid(), 0)
	_check((raw_surface.get("lods", []) as Array).is_empty(),
		id + " selected body has no hidden automatic simplification at LOD%d" % level)
	var parent: Node3D = feedback.get_parent() as Node3D
	var hull: TriangleMesh = TriangleMesh.new()
	_check(hull.create_from_faces(PRODUCTION._relative_transform(body, parent) * body.mesh.get_faces()),
		id + " actual visible body supports independent surface queries at LOD%d" % level)
	var mounts: Array = feedback.mesh.get_meta("feedback_mounts", [])
	var missing: Array = feedback.mesh.get_meta("feedback_unmounted", [])
	_check(mounts.size() == int(LIGHT_COMPONENTS[id]) and missing.is_empty(),
		id + " mounts every original light component at LOD%d" % level)
	var wheel_boxes: Array[AABB] = kart._feedback_wheel_boxes(parent)
	var invalid: int = 0
	var degenerate: int = 0
	var winding: int = 0
	var floating: int = 0
	var hidden: int = 0
	var wheels: int = 0
	var brake_count: int = 0
	var neon_count: int = 0
	var plan_errors: int = 0
	for mount_index: int in range(mounts.size()):
		var mount: Dictionary = mounts[mount_index]
		var outward: Vector3 = mount.outward
		if not outward.is_finite() or absf(outward.length() - 1.0) > 0.001:
			invalid += 1
		if str(mount.material) == "RearBrakeLens":
			brake_count += 1
			if outward.dot(Vector3.BACK) < 0.9999:
				invalid += 1
		elif str(mount.material) == "InsetCyanLens":
			neon_count += 1
		else:
			invalid += 1
		if level > 0 and plans.size() == mounts.size():
			var reference: Dictionary = plans[mount_index]
			var displacement: Vector3 = (mount.anchor as Vector3) - (reference.anchor as Vector3)
			if (str(mount.material) != str(reference.material)
				or not outward.is_equal_approx(reference.outward)
				or not (mount.source_center as Vector3).is_equal_approx(reference.source_center)
				or not is_equal_approx(float(mount.scale), float(reference.scale))
				or not (mount.length_scale as Vector2).is_equal_approx(reference.length_scale)
				or displacement.cross(outward).length() > 0.0002
				or absf(displacement.dot(outward)) > 0.0602):
				plan_errors += 1
		var surface: int = int(mount.surface)
		if surface < 0 or surface >= feedback.mesh.get_surface_count():
			invalid += 1
			continue
		var arrays: Array = feedback.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var first: int = int(mount.vertex_begin)
		var last: int = first + int(mount.vertex_count)
		if first < 0 or last > points.size() or last <= first or normals.size() != points.size() or indices.size() % 3 != 0:
			invalid += 1
			continue
		for vertex: int in range(first, last):
			if not points[vertex].is_finite() or not normals[vertex].is_finite() or absf(normals[vertex].length() - 1.0) > 0.001:
				invalid += 1
		for at: int in range(0, indices.size(), 3):
			if indices[at] < first or indices[at] >= last:
				continue
			var a: int = indices[at]
			var b: int = indices[at + 1]
			var c: int = indices[at + 2]
			if b < first or c < first or b >= last or c >= last:
				invalid += 1
				continue
			var cross: Vector3 = (points[b] - points[a]).cross(points[c] - points[a])
			if cross.length_squared() <= 1.0e-14:
				degenerate += 1
			if cross.dot(normals[a] + normals[b] + normals[c]) >= 0.0:
				winding += 1
			# Inspect actual triangle interiors and edges, not only mesh visibility
			# or its vertices. A triangle bridging a hollow must fail this gate.
			for weights: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK,
				Vector3.ONE / 3.0, Vector3(0.5, 0.5, 0.0), Vector3(0.5, 0.0, 0.5),
				Vector3(0.0, 0.5, 0.5), Vector3(0.25, 0.25, 0.5), Vector3(0.25, 0.5, 0.25), Vector3(0.5, 0.25, 0.25)]:
				var point: Vector3 = points[a] * weights.x + points[b] * weights.y + points[c] * weights.z
				var hit: Dictionary = hull.intersect_ray(point + outward * 10.0, -outward)
				if hit.is_empty():
					floating += 1
					continue
				var gap: float = (point - (hit.position as Vector3)).dot(outward)
				if gap > 0.0025:
					floating += 1
				if gap < 0.0015:
					hidden += 1
				for box: AABB in wheel_boxes:
					if box.has_point(point):
						wheels += 1
	var expected_brakes: int = int(REAR_LIGHT_COMPONENTS[id])
	_check(brake_count == expected_brakes and neon_count == int(LIGHT_COMPONENTS[id]) - expected_brakes,
		id + " preserves every authored rear lens and neon component at LOD%d" % level)
	_check(invalid == 0 and degenerate == 0 and winding == 0,
		id + " fitted light arrays are finite, nondegenerate and face outward at LOD%d" % level)
	_check(floating == 0 and hidden == 0,
		id + " every lens sample is on the outermost actual skin at LOD%d (floating=%d buried=%d)" % [level, floating, hidden])
	_check(wheels == 0, id + " light surfaces stay clear of actual wheel envelopes at LOD%d" % level)
	_check(level == 0 or (plans.size() == mounts.size() and plan_errors == 0),
		id + " light position, direction and footprint stay continuous at LOD%d" % level)
	return mounts


func _feedback(kart: PRODUCTION, id: String) -> void:
	var shared_brake: StandardMaterial3D
	var shared_plan: Array = []
	for level: int in range(3):
		var source: MeshInstance3D = kart.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
		var expected: Array[int] = []
		for surface: int in range(source.mesh.get_surface_count()):
			var material: Material = source.mesh.surface_get_material(surface)
			if material != null and material.resource_name in ["RearBrakeLens", "InsetCyanLens"]:
				expected.append(surface)
		var feedback_nodes: Array[MeshInstance3D] = []
		for candidate: MeshInstance3D in kart._lod_meshes[level]:
			if bool(candidate.get_meta("fleet_feedback_only", false)):
				feedback_nodes.append(candidate)
		_check(not expected.is_empty() and feedback_nodes.size() == 1,
			id + " keeps its existing functional light surfaces at LOD%d" % level)
		if feedback_nodes.size() != 1:
			continue
		var feedback: MeshInstance3D = feedback_nodes[0]
		_check(feedback.mesh.get_surface_count() == expected.size(),
			id + " light carrier cannot expose old paint, panels or seat at LOD%d" % level)
		_check(feedback.transform.is_equal_approx(Transform3D.IDENTITY),
			id + " fitted light coordinates use the same shell frame as the visible body at LOD%d" % level)
		for surface: int in range(mini(feedback.mesh.get_surface_count(), expected.size())):
			var material: Material = feedback.mesh.surface_get_material(surface)
			var source_material: Material = null
			for original_surface: int in range(kart.stock_close_mesh.mesh.get_surface_count()):
				var candidate: Material = kart.stock_close_mesh.mesh.surface_get_material(original_surface)
				if candidate != null and material != null and candidate.resource_name == material.resource_name:
					source_material = candidate
			_check(material != null and material == source_material,
				id + " light source materials remain unchanged at LOD%d" % level)
		var plan: Array = _mounted_geometry(kart, feedback, level, id, shared_plan)
		if level == 0:
			shared_plan = plan
		kart.set_lod(level)
		await _settle_frame()
		_check(feedback.is_visible_in_tree() and not source.is_visible_in_tree(),
			id + " selected functional lights are drawn without the old exterior at LOD%d" % level)
		var brake: StandardMaterial3D = _feedback_material(kart, level, "RearBrakeLens")
		_check(brake != null, id + " has an actual driven rear lens at LOD%d" % level)
		if brake != null:
			if shared_brake == null:
				shared_brake = brake
			_check(brake == shared_brake, id + " brake state remains continuous across LODs")
			kart.set_braking(0.0)
			_check(brake.emission_enabled and is_equal_approx(brake.emission_energy_multiplier, 0.35),
				id + " actual rear lens releases the brake at LOD%d" % level)
			kart.set_braking(1.0)
			_check(is_equal_approx(brake.emission_energy_multiplier, 2.6),
				id + " actual rear lens receives full braking at LOD%d" % level)
		_family_visibility(kart, id, level)
	kart.set_braking(0.0)
	kart.set_lod(0)
	await _settle_frame()


func _vehicle(id: String) -> void:
	var stock: Dictionary = FLEET.entry(id).look.duplicate(true)
	var kart = PRODUCTION.new()
	root.add_child(kart)
	_check(kart.build(id, stock, stock), id + " production build")
	_check(kart.design == id, id + " identity preserved")
	_check(kart.variant == PRODUCTION.body_of(id), id + " mechanical platform preserved")
	_check(kart.wheel_pivots.size() == 4, id + " four wheel pivots")
	_check(kart.wheel_rotors.size() == 4, id + " four wheel rotors")
	_check(kart.wheel_rest_grips.size() == 2, id + " driver grip anchors")
	_check(kart.boost_positions.size() == 2, id + " boost anchors")
	_check(is_instance_valid(kart.steering_wheel), id + " steering wheel")
	_check(is_instance_valid(kart.meshy_close_mesh), id + " Meshy close shell")
	_check(is_instance_valid(kart.stock_close_mesh), id + " stock close fallback")
	_check(kart.meshy_shell_path == "res://assets/kart/production/meshy/%s.glb" % id,
		id + " exact Meshy path")
	_check(kart.source_paths.has(kart.meshy_shell_path), id + " source provenance")
	_family(kart, id)
	await _feedback(kart, id)
	if is_instance_valid(kart.meshy_close_mesh):
		var source_size: Vector3 = kart.meshy_close_mesh.get_meta("fit_source_size", Vector3.ZERO)
		var target_size: Vector3 = kart.meshy_close_mesh.get_meta("fit_target_size", Vector3.ZERO)
		var fit_scale: Vector3 = kart.meshy_close_mesh.get_meta("fit_scale", Vector3.ZERO)
		_check(source_size.x > 0.001 and source_size.y > 0.001 and source_size.z > 0.001,
			id + " source bounds")
		_check(target_size.x > 0.001 and target_size.y > 0.001 and target_size.z > 0.001,
			id + " target bounds")
		_check(fit_scale.x > 0.0 and fit_scale.y > 0.0 and fit_scale.z > 0.0,
			id + " positive fit")
		_check(
			is_finite(fit_scale.x) and is_finite(fit_scale.y) and is_finite(fit_scale.z),
			id + " finite fit"
		)
		# Measure the actual rendered transform, independently of fit metadata.
		# Metadata-only multiplication missed both the parent-axis scale bug and
		# the discarded authored LOD0 pivot in the delivered Android build.
		var stock_mesh: MeshInstance3D = kart.stock_close_mesh
		var close_mesh: MeshInstance3D = kart.meshy_close_mesh
		var stock_box := stock_mesh.get_aabb()
		var source_box := close_mesh.get_aabb()
		var into_stock := stock_mesh.global_transform.affine_inverse() * close_mesh.global_transform
		var fitted := AABB(into_stock * source_box.get_endpoint(0), Vector3.ZERO)
		for corner in range(1, 8):
			fitted = fitted.expand(into_stock * source_box.get_endpoint(corner))
		_check(_close_vec(fitted.size, stock_box.size * PRODUCTION.MESHY_CLOSE_MARGIN, 0.003),
			id + " actual transformed shell fits proven body envelope")
		_check(_close_vec(fitted.get_center(), stock_box.get_center(), 0.003),
			id + " actual transformed shell retains authored chassis pivot")
		var nose := (close_mesh.global_basis * Vector3.LEFT).normalized()
		var chassis_forward := (stock_mesh.global_basis * Vector3.FORWARD).normalized()
		_check(nose.dot(chassis_forward) > 0.999,
			id + " shell nose follows chassis forward axis")
		_check(bool(kart.meshy_close_mesh.get_meta("mechanics_preserved", false)),
			id + " visual-only mechanics marker")
	kart.set_lod(0)
	await _settle_frame()
	_check(kart.meshy_close_mesh.visible, id + " new shell visible at LOD0")
	_check(not kart.stock_close_mesh.visible, id + " old LOD0 hidden under new shell")
	_check(kart.visible_surface_count() > 0, id + " close surfaces")
	_family_visibility(kart, id, 0)
	kart.set_lod(1)
	await _settle_frame()
	_check(not kart.meshy_close_mesh.visible, id + " Meshy shell leaves far LOD")
	_check(kart.visible_surface_count() > 0, id + " matching derived LOD1 surfaces")
	_family_visibility(kart, id, 1)
	kart.set_lod(2)
	await _settle_frame()
	_check(kart.visible_surface_count() > 0, id + " matching derived LOD2 surfaces")
	_family_visibility(kart, id, 2)
	_check(await TEARDOWN.release_scene(self, kart, "[MeshyKart] " + id),
		id + " scene released after rendering")
	await _settle_frame()


func _incomplete_families() -> void:
	var cases: Array[PRODUCTION] = [MissingFarLod.new(), UnreducedFarLod.new(), ShiftedFarLod.new(), MissingUvFarLod.new(),
		MissingFeedbackLod.new(), WrongFeedbackFamily.new(), ShiftedFeedbackFrame.new(), ChangedFeedbackBody.new(),
		MalformedPreparedAsset.new("metadata"), MalformedPreparedAsset.new("geometry"), AutomaticDetailLod.new()]
	var reasons: Array[String] = ["incomplete_family", "invalid_family", "invalid_family", "invalid_family",
		"missing_feedback_family", "invalid_feedback_family", "invalid_feedback_family", "invalid_feedback_family",
		"invalid_feedback_family", "invalid_feedback_family", "invalid_family"]
	var labels: Array[String] = ["missing LOD2", "unreduced LOD2", "shifted LOD2", "missing UV0",
		"missing prepared LOD2", "wrong prepared family", "changed light fit", "changed body vertices",
		"malformed prepared metadata", "changed prepared geometry", "hidden automatic LOD"]
	for index: int in range(cases.size()):
		var kart: PRODUCTION = cases[index]
		var label: String = labels[index]
		var stock: Dictionary = FLEET.entry("comet").look.duplicate(true)
		root.add_child(kart)
		_check(kart.build("comet", stock, stock), label + " retains the imported authored fallback")
		_check(kart.meshy_fallback_reason == reasons[index], label + " has a specific fallback reason")
		_check(kart.meshy_lod_meshes.is_empty() and kart.meshy_lod_paths.is_empty()
			and not is_instance_valid(kart.meshy_close_mesh) and kart.meshy_shell_path.is_empty(),
			label + " cannot partially install a different close exterior")
		_check(kart.source_paths.size() == 4 and kart.source_paths.has(kart.shell_path),
			label + " records only the active fallback family and mechanical sources")
		var anchor_ids: Array[int] = []
		for pivot: Node3D in kart.wheel_pivots:
			anchor_ids.append(pivot.get_instance_id())
		for level: int in range(3):
			kart.set_lod(level)
			await _settle_frame()
			for other: int in range(3):
				var authored: MeshInstance3D = kart.asset_root.find_child("LOD%d" % other, true, false) as MeshInstance3D
				_check(authored != null and authored.is_visible_in_tree() == (other == level),
					label + " keeps a coherent complete authored family at LOD%d" % level)
			_check(kart.has_visible_brake_feedback(), label + " keeps actual visible fallback brake lenses")
			kart.set_braking(1.0)
			_check(kart._brake_finish != null and is_equal_approx(kart._brake_finish.emission_energy_multiplier, 2.6),
				label + " still drives the authored fallback brake light")
			for wheel: int in range(4):
				_check(kart.wheel_pivots[wheel].get_instance_id() == anchor_ids[wheel],
					label + " preserves mechanical wheel ownership")
		_check(await TEARDOWN.release_scene(self, kart, "[MeshyKart] fallback " + label),
			label + " fallback scene released")
		await _settle_frame()


func _material_ownership() -> void:
	for id: String in ["comet", "glider", "boru_rally"]:
		var stock: Dictionary = FLEET.entry(id).look.duplicate(true)
		var vehicles: Array[PRODUCTION] = []
		var finishes: Array[Material] = []
		var colors: Array[Color] = [stock.paint, Color("15172c"), Color("fff4df")]
		for selected: Color in colors:
			var kart: PRODUCTION = PRODUCTION.new()
			var look: Dictionary = stock.duplicate(true)
			look.paint = selected
			look.neon = selected
			look.neon_custom = true
			root.add_child(kart)
			_check(kart.build(id, look, stock), id + " independently painted family build")
			vehicles.append(kart)
			var finish: ShaderMaterial = kart.meshy_close_mesh.get_active_material(0) as ShaderMaterial
			_check(finish != null and not finishes.has(finish), id + " each vehicle owns its material instance")
			finishes.append(finish)
			if finish != null:
				_check(finish.get_shader_parameter("selected_paint").is_equal_approx(selected), id + " selected light/dark/factory paint")
			for level: int in range(3):
				kart.set_lod(level)
				await _settle_frame()
				_check(kart.meshy_lod_meshes[level].get_active_material(0) == finish,
					id + " own paint material is shared across its three exteriors")
				var neon: StandardMaterial3D = _feedback_material(kart, level, "InsetCyanLens")
				var authored: MeshInstance3D = kart.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
				var has_neon: bool = false
				for surface: int in range(authored.mesh.get_surface_count()):
					var source: Material = authored.mesh.surface_get_material(surface)
					if source != null and source.resource_name == "InsetCyanLens":
						has_neon = true
				# Glider's original family contains rear brake lenses but no inset
				# cyan lens. Preserve that source contract; do not invent a surface.
				_check((neon != null and neon.emission_enabled and neon.emission.is_equal_approx(selected)) if has_neon else neon == null,
					id + " selected workshop neon follows its actual imported lens geometry")
		var brake_a: StandardMaterial3D = _feedback_material(vehicles[0], 0, "RearBrakeLens")
		var brake_b: StandardMaterial3D = _feedback_material(vehicles[1], 0, "RearBrakeLens")
		_check(brake_a != null and brake_b != null and brake_a != brake_b,
			id + " different vehicles own independent brake materials")
		vehicles[0].set_braking(0.0)
		vehicles[1].set_braking(1.0)
		if brake_a != null and brake_b != null:
			_check(is_equal_approx(brake_a.emission_energy_multiplier, 0.35)
				and is_equal_approx(brake_b.emission_energy_multiplier, 2.6),
				id + " braking one vehicle does not light another vehicle")
		var original_material: StandardMaterial3D = vehicles[0].meshy_close_mesh.mesh.surface_get_material(0) as StandardMaterial3D
		var original_factor: Color = original_material.albedo_color
		var edited_finish: ShaderMaterial = finishes[1] as ShaderMaterial
		edited_finish.set_shader_parameter("selected_paint", Color("ff2c83"))
		_check((finishes[0] as ShaderMaterial).get_shader_parameter("selected_paint").is_equal_approx(colors[0])
			and (finishes[2] as ShaderMaterial).get_shader_parameter("selected_paint").is_equal_approx(colors[2]),
			id + " mutating one vehicle leaves both other vehicles unchanged")
		_check(original_material.albedo_color.is_equal_approx(original_factor), id + " shared original PBR resource remains untouched")
		for kart: PRODUCTION in vehicles:
			_check(await TEARDOWN.release_scene(self, kart, "[MeshyKart] paint " + id),
				id + " paint test scene released")
			await _settle_frame()


func _workshop_neon() -> void:
	# These three original shells have no InsetCyanLens. The actual workshop
	# contract instead lights chassis rails, a floor pool and optional rims.
	# Isolated earned-star fixture; the real shop must unlock paid options
	# before chosen() can legitimately return their installed appearance.
	var tuning = TUNING.new("mesh_feedback_probe_%d" % Time.get_ticks_usec(), 40)
	tuning.save_enabled = false
	_check(not tuning.choose("glider", "neon", "pink"), "locked neon cannot be installed without ownership")
	_check(tuning.chosen("glider", "neon") == "werk", "locked neon retains the actual stock appearance")
	_check(tuning.buy_option("rims", "neon"), "actual workshop transaction unlocks neon rims")
	for choice: String in ["pink", "gruen"]:
		_check(tuning.buy_option("neon", choice), "actual workshop transaction unlocks " + choice)
	for id: String in ["glider", "iva_aurora", "blitz"]:
		for choice: String in ["pink", "gruen"]:
			_check(tuning.choose(id, "neon", choice) and tuning.choose(id, "rims", "neon"),
				id + " actual workshop installs both owned neon options")
			var look: Dictionary = tuning.look(id)
			var selected: Color = TUNING.option("neon", choice).color
			_check(bool(look.underglow) and bool(look.neon_custom) and bool(look.rim_neon),
				id + " real workshop selection enables its visible neon channels")
			var stock: Dictionary = FLEET.entry(id).look.duplicate(true)
			var kart: PRODUCTION = PRODUCTION.new()
			root.add_child(kart)
			_check(kart.build(id, look, stock), id + " workshop-neon production build")
			kart.set_preview_detail(true)
			kart.update_distance(10000.0)
			await _settle_frame()
			var rails: MeshInstance3D = kart.asset_root.find_child("WorkshopUnderglow", true, false) as MeshInstance3D
			var pool: MeshInstance3D = kart.asset_root.find_child("UnderglowPool", true, false) as MeshInstance3D
			_check(kart.lod_level == 0 and rails != null and pool != null,
				id + " garage keeps real neon rail and floor geometry")
			if rails != null and pool != null:
				_check(rails.is_visible_in_tree() and pool.is_visible_in_tree(),
					id + " workshop neon is visible in the presentation LOD")
				var rail_material: StandardMaterial3D = rails.get_active_material(0) as StandardMaterial3D
				var pool_material: StandardMaterial3D = pool.get_active_material(0) as StandardMaterial3D
				_check(rail_material != null and rail_material.emission_enabled
					and rail_material.emission.is_equal_approx(selected)
					and rail_material.emission_energy_multiplier > 1.0,
					id + " selected neon reaches the actual emissive rails")
				_check(pool_material != null and pool_material.albedo_color.is_equal_approx(
					Color(selected.r, selected.g, selected.b, 0.72)),
					id + " selected neon reaches its visible floor falloff")
			var visible_rims: int = 0
			for rotor: Node3D in kart.wheel_rotors:
				for node: Node in rotor.find_children("*", "MeshInstance3D", true, false):
					var mesh: MeshInstance3D = node as MeshInstance3D
					if not mesh.is_visible_in_tree():
						continue
					for surface: int in range(mesh.mesh.get_surface_count()):
						var original: Material = mesh.mesh.surface_get_material(surface)
						if original == null or original.resource_name != "BrushedAluminium":
							continue
						visible_rims += 1
						var material: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
						_check(material != null and material.emission_enabled
							and material.emission.is_equal_approx(selected),
							id + " real wheel material follows the selected neon")
			_check(visible_rims >= 4, id + " all four visible wheels expose their neon rim surfaces")
			_check(await TEARDOWN.release_scene(self, kart, "[MeshyKart] neon " + id),
				id + " workshop-neon scene released")
			await _settle_frame()


func _wrong_scene_root() -> void:
	var path: String = PRODUCTION.MESHY_SHELL_DIRECTORY + "comet.glb"
	var previous: PackedScene = PRODUCTION._scenes.get(path) as PackedScene
	var wrong_root: Node2D = Node2D.new()
	var wrong_scene: PackedScene = PackedScene.new()
	_check(wrong_scene.pack(wrong_root) == OK, "invalid-root regression scene can be packed")
	wrong_root.free()
	PRODUCTION._scenes[path] = wrong_scene
	var subject: PRODUCTION = PRODUCTION.new()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_check(subject._load_meshy_source(path).is_empty(), "a non-3D source is rejected")
	_check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == orphans_before,
		"a rejected non-3D source leaves no orphaned instantiated node")
	if previous == null:
		PRODUCTION._scenes.erase(path)
	else:
		PRODUCTION._scenes[path] = previous
	subject.free()


func _garage(profile: String) -> void:
	var stage := Node3D.new()
	var platter_parent := Node3D.new()
	stage.add_child(platter_parent)
	root.add_child(stage)
	var result: Dictionary = GARAGE.build(stage, platter_parent, profile)
	await _settle_frame()
	_check(result.has("root") and is_instance_valid(result.root), profile + " garage root")
	if profile == "high":
		_check(is_instance_valid(result.get("meshy_tool_bench")), "high Meshy tool workbench")
		_check(is_instance_valid(result.get("meshy_turntable")), "high Meshy presentation turntable")
		if is_instance_valid(result.get("meshy_tool_bench")):
			_check(
				str(result.meshy_tool_bench.get_meta("source_path", "")).ends_with("meshy_tool_workbench.glb"),
				"high workbench source"
			)
		if is_instance_valid(result.get("meshy_turntable")):
			_check(
				str(result.meshy_turntable.get_meta("source_path", "")).ends_with("meshy_turntable.glb"),
				"high turntable source"
			)
		var old_cabinet := result.root.find_child("ToolCabinet", true, false) as Node3D
		_check(old_cabinet == null or not old_cabinet.visible, "high old cabinet hidden")
	else:
		_check(not is_instance_valid(result.get("meshy_tool_bench")), "low omits Meshy workbench")
		_check(not is_instance_valid(result.get("meshy_turntable")), "low omits Meshy turntable")
	_check(await TEARDOWN.release_scene(self, stage, "[MeshyKart] " + profile + " garage"),
		profile + " garage released after rendering")
	await _settle_frame()


func _run() -> void:
	_check(FLEET.ids().size() == 24, "24 selectable Karts")
	_source_manifest()
	_feedback_manifest()
	_feedback_body_contract()
	_feedback_source_contract()
	for id in MESHY_FLEET:
		_check(FLEET.has(id), id + " remains in the selectable fleet")
		await _vehicle(id)
	await _incomplete_families()
	await _material_ownership()
	await _workshop_neon()
	_wrong_scene_root()
	await _garage("high")
	await _garage("low")
	print("[MeshyKart] checks=", checks, " failures=", failures.size())
	if failures.is_empty():
		print("[MeshyKart] PASS: 14 fitted close shells, preserved chassis/LODs and high-detail garage props")
	quit(0 if failures.is_empty() else 1)

