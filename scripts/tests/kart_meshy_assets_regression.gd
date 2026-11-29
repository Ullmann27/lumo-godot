extends SceneTree

const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const GARAGE = preload("res://scripts/games/kart_garage_interior.gd")
const TUNING = preload("res://scripts/games/kart_tuning.gd")
const MESHY_FLEET: Array[String] = [
	"comet", "gecko_velo", "boru_rally", "glider", "nala_comet", "noa_tide", "iva_aurora",
	"turbo", "zuri_volt", "blitz", "terra", "koloss", "phantom", "stella",
]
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
	_check(kart.source_paths.size() == 7 and kart.source_paths.has(kart.shell_path),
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
	_feedback(kart, id, selected)


func _feedback_material(kart: PRODUCTION, level: int, material_name: String) -> StandardMaterial3D:
	var feedback: MeshInstance3D = kart.asset_root.find_child(
		"MeshyFeedbackLOD%d_%s" % [level, kart.design], true, false
	) as MeshInstance3D
	if feedback == null or feedback.mesh == null:
		return null
	for surface: int in range(feedback.mesh.get_surface_count()):
		var original: Material = feedback.mesh.surface_get_material(surface)
		if original != null and original.resource_name == material_name:
			return feedback.get_active_material(surface) as StandardMaterial3D
	return null


func _feedback(kart: PRODUCTION, id: String, selected: int) -> void:
	var names: Array[String] = ["RearBrakeLens", "InsetCyanLens"]
	for level: int in range(3):
		var source: MeshInstance3D = kart.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
		var feedback: MeshInstance3D = kart.asset_root.find_child(
			"MeshyFeedbackLOD%d_%s" % [level, id], true, false
		) as MeshInstance3D
		_check(source != null and feedback != null and feedback.mesh != null,
			id + " real feedback geometry is retained at LOD%d" % level)
		if source == null or feedback == null or feedback.mesh == null:
			continue
		_check(feedback.is_visible_in_tree() == (level == selected),
			id + " only the selected feedback LOD is visible")
		_check(feedback.global_transform.is_equal_approx(source.global_transform),
			id + " retained lenses keep their imported transform at LOD%d" % level)
		var expected: Dictionary = {}
		for surface: int in range(source.mesh.get_surface_count()):
			var original: Material = source.mesh.surface_get_material(surface)
			if original != null and names.has(original.resource_name):
				expected[original.resource_name] = source.mesh.surface_get_arrays(surface)
		_check(expected.has("RearBrakeLens") and feedback.mesh.get_surface_count() == expected.size(),
			id + " every authored driven lens surface remains at LOD%d" % level)
		for surface: int in range(feedback.mesh.get_surface_count()):
			var original: Material = feedback.mesh.surface_get_material(surface)
			_check(original != null and expected.has(original.resource_name),
				id + " feedback contains no duplicated body panel")
			if original == null or not expected.has(original.resource_name):
				continue
			var retained: Array = feedback.mesh.surface_get_arrays(surface)
			var imported: Array = expected[original.resource_name]
			_check(retained == imported,
				id + " feedback uses the exact imported lens vertices, indices and attributes")
			_check(feedback.get_active_material(surface) == _feedback_material(kart, 0, original.resource_name),
				id + " feedback state is shared within its LOD family")
	var brake: StandardMaterial3D = _feedback_material(kart, selected, "RearBrakeLens")
	_check(brake != null, id + " selected LOD exposes a driven brake lens")
	_check(kart.has_visible_brake_feedback(),
		id + " actual selected lens owns visible brake feedback")
	if brake != null:
		kart.set_braking(0.0)
		_check(is_equal_approx(brake.emission_energy_multiplier, 0.35),
			id + " selected LOD shows released brake state")
		kart.set_braking(1.0)
		_check(brake.emission_enabled and is_equal_approx(brake.emission_energy_multiplier, 2.6),
			id + " selected LOD shows actual full brake state")
		kart.set_braking(0.0)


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
	var cases: Array[PRODUCTION] = [MissingFarLod.new(), UnreducedFarLod.new(), ShiftedFarLod.new(), MissingUvFarLod.new()]
	var reasons: Array[String] = ["incomplete_family", "invalid_family", "invalid_family", "invalid_family"]
	var labels: Array[String] = ["missing LOD2", "unreduced LOD2", "shifted LOD2", "missing UV0"]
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
				_check((neon != null and neon.emission.is_equal_approx(selected)) if has_neon else neon == null,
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
