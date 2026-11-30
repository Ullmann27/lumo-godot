extends SceneTree
## Actual imported brake/neon carriers for all 24 designs and every manual LOD.
## This is a runtime/material contract; pixel visibility remains a separate raster gate.

const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const BRAKE_LENS: Color = Color("520c0c")
const BRAKE_EMISSION: Color = Color("ff0804")
const SELECTED_NEON: Color = Color("ff44bb")
const MATERIAL_NAMES: Array[String] = ["RearBrakeLens", "InsetCyanLens"]

var failures: Array[String] = []
var records: Array[Dictionary] = []
var assertions: int = 0
var output_directory: String = ""


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_directory = argument.trim_prefix("--output-dir=")
	call_deferred("_run")


func _require(condition: bool, message: String) -> bool:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error("[FleetFeedback] " + message)
	return condition


func _material_names(mesh: MeshInstance3D) -> Array[String]:
	var names: Array[String] = []
	for surface: int in range(mesh.mesh.get_surface_count()):
		var material: StandardMaterial3D = mesh.mesh.surface_get_material(surface) as StandardMaterial3D
		if material != null and MATERIAL_NAMES.has(material.resource_name) and not names.has(material.resource_name):
			names.append(material.resource_name)
	names.sort()
	return names


func _source_snapshot(source: Node3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for node: Node in source.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		for surface: int in range(mesh.mesh.get_surface_count()):
			var material: StandardMaterial3D = mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if material != null and MATERIAL_NAMES.has(material.resource_name):
				result.append({"material": material, "albedo": material.albedo_color,
					"emission": material.emission, "energy": material.emission_energy_multiplier,
					"enabled": material.emission_enabled})
	return result


func _sources_unchanged(snapshot: Array[Dictionary], design_id: String) -> void:
	for entry: Dictionary in snapshot:
		var material: StandardMaterial3D = entry.material as StandardMaterial3D
		_require(material.albedo_color == entry.albedo and material.emission == entry.emission
			and material.emission_energy_multiplier == entry.energy and material.emission_enabled == entry.enabled,
			"Imported shared source material mutated: " + design_id + "/" + material.resource_name)


func _vehicle(design_id: String, look: Dictionary) -> PRODUCTION:
	var vehicle: PRODUCTION = PRODUCTION.new()
	var stock: Dictionary = FLEET.entry(design_id).look
	if not _require(vehicle.build(design_id, look, stock), "Production build failed: " + design_id):
		vehicle.free()
		return null
	vehicle.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(vehicle)
	return vehicle


func _carriers(vehicle: PRODUCTION, level: int) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if vehicle.meshy_lod_meshes.is_empty():
		var authored: MeshInstance3D = vehicle.asset_root.find_child("LOD%d" % level, true, false) as MeshInstance3D
		if authored != null:
			result.append(authored)
	else:
		for node: Node in vehicle.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = node as MeshInstance3D
			if mesh.has_meta("fleet_feedback_only") and int(mesh.get_meta("source_lod", -1)) == level:
				result.append(mesh)
	return result


func _check_level(vehicle: PRODUCTION, design_id: String, level: int,
		expected: Array[String], tuned: bool) -> Dictionary:
	vehicle.set_lod(level)
	var carriers: Array[MeshInstance3D] = _carriers(vehicle, level)
	_require(not carriers.is_empty(), "%s LOD%d has no real feedback carrier" % [design_id, level])
	_require(vehicle.has_visible_brake_feedback(), "%s LOD%d has no active brake ownership" % [design_id, level])
	var seen: Array[String] = []
	var brake_surfaces: int = 0
	var neon_surfaces: int = 0
	for mesh: MeshInstance3D in carriers:
		_require(mesh.is_visible_in_tree(), "%s LOD%d feedback carrier is hidden" % [design_id, level])
		for surface: int in range(mesh.mesh.get_surface_count()):
			var source: StandardMaterial3D = mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null or not MATERIAL_NAMES.has(source.resource_name):
				continue
			var material: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
			if not _require(material != null, "Actual feedback surface has no material: " + design_id):
				continue
			if not seen.has(source.resource_name):
				seen.append(source.resource_name)
			if source.resource_name == "RearBrakeLens":
				brake_surfaces += 1
				_require(material == vehicle._brake_finish and material != source,
					"Visible brake surface must use its vehicle-owned material: " + design_id)
				_require(material.albedo_color.is_equal_approx(BRAKE_LENS)
					and material.emission.is_equal_approx(BRAKE_EMISSION),
					"Brake colour must preserve off/on red-channel headroom: " + design_id)
			else:
				neon_surfaces += 1
				if tuned:
					_require(material != source and material.albedo_color.is_equal_approx(SELECTED_NEON)
						and material.emission.is_equal_approx(SELECTED_NEON),
						"Selected neon must reach the actual visible surface: " + design_id)
				else:
					_require(material.albedo_color == source.albedo_color and material.emission == source.emission,
						"Factory neon colours must be retained: " + design_id)
	seen.sort()
	_require(seen == expected, "%s LOD%d materials differ from actual authored source: expected %s, got %s" %
		[design_id, level, str(expected), str(seen)])
	_require(brake_surfaces > 0, "%s LOD%d contains no visible brake surface" % [design_id, level])
	for amount: float in [0.0, 0.5, 1.0, 0.0]:
		vehicle.set_braking(amount)
		var material: StandardMaterial3D = vehicle._brake_finish
		_require(material != null and material.emission_enabled
			and is_equal_approx(material.emission_energy_multiplier, 0.35 + amount * 2.25),
			"Production brake curve and release must reach every LOD: " + design_id)
	return {"lod": level, "tuned": tuned, "actual_materials": seen,
		"visible_brake_surfaces": brake_surfaces, "visible_neon_surfaces": neon_surfaces}


func _check_design(design_id: String) -> void:
	var packed: PackedScene = ResourceLoader.load(PRODUCTION.SHELL_DIRECTORY + design_id + ".glb", "PackedScene") as PackedScene
	if not _require(packed != null, "Missing authored original: " + design_id):
		return
	var source: Node3D = packed.instantiate() as Node3D
	if not _require(source != null, "Invalid authored original: " + design_id):
		return
	var snapshot: Array[Dictionary] = _source_snapshot(source)
	var stock: PRODUCTION = _vehicle(design_id, {})
	var tuned: PRODUCTION = _vehicle(design_id, {"neon": SELECTED_NEON, "neon_custom": true})
	if stock == null or tuned == null:
		if is_instance_valid(stock):
			stock.free()
		if is_instance_valid(tuned):
			tuned.free()
		source.free()
		return
	if not _require(stock._brake_finish != null and tuned._brake_finish != null,
		"Both real vehicles require a bound brake material: " + design_id):
		stock.free()
		tuned.free()
		source.free()
		return
	_require(stock._brake_finish != tuned._brake_finish,
		"Two identical designs must have independent brake states: " + design_id)
	var levels: Array[Dictionary] = []
	for level: int in range(3):
		var source_level: int = 0 if not stock.meshy_lod_meshes.is_empty() else level
		var source_mesh: MeshInstance3D = source.find_child("LOD%d" % source_level, true, false) as MeshInstance3D
		if not _require(source_mesh != null, "Missing authored source LOD: " + design_id):
			continue
		var expected: Array[String] = _material_names(source_mesh)
		_require(expected.has("RearBrakeLens"), "Authored LOD requires a brake material: " + design_id)
		levels.append(_check_level(stock, design_id, level, expected, false))
		levels.append(_check_level(tuned, design_id, level, expected, true))
		stock.set_braking(1.0)
		tuned.set_braking(0.0)
		_require(is_equal_approx(stock._brake_finish.emission_energy_multiplier, 2.6)
			and is_equal_approx(tuned._brake_finish.emission_energy_multiplier, 0.35),
			"Braking one kart must not change the other: " + design_id)
	_sources_unchanged(snapshot, design_id)
	records.append({"design_id": design_id, "family": "prepared_meshy" if not stock.meshy_lod_meshes.is_empty() else "authored",
		"levels": levels})
	stock.free()
	tuned.free()
	source.free()


func _run() -> void:
	var designs: Array[String] = FLEET.ids()
	_require(designs.size() == 24 and PRODUCTION.BODY_OF.size() == 24, "Exactly 24 production designs are required")
	for design_id: String in designs:
		_check_design(design_id)
	_require(records.size() == 24, "All 24 designs must complete their runtime/material checks")
	var report: Dictionary = {"result": "PASS" if failures.is_empty() else "FAIL",
		"designs": records, "design_count": records.size(), "lod_count": 3,
		"variants_per_design": ["factory", "custom_neon"], "assertions": assertions, "failures": failures,
		"scope": "Actual imported geometry, active visible carrier nodes, per-vehicle materials and brake states. No raster, driving, Android or FPS acceptance."}
	if not output_directory.is_empty():
		if not _require(output_directory.is_absolute_path()
			and DirAccess.make_dir_recursive_absolute(output_directory) == OK, "Output directory must be absolute and writable"):
			quit(2)
			return
		var output: FileAccess = FileAccess.open(output_directory.path_join("fleet-feedback-runtime.json"), FileAccess.WRITE)
		if not _require(output != null, "Cannot write runtime/material report"):
			quit(2)
			return
		report["assertions"] = assertions
		output.store_string(JSON.stringify(report, "\t") + "\n")
		output.close()
	if failures.is_empty():
		print("[FleetFeedback] PASS designs=24 lods=3 variants=2 assertions=%d" % assertions)
	else:
		print("[FleetFeedback] FAIL failures=%d assertions=%d" % [failures.size(), assertions])
	quit(0 if failures.is_empty() else 1)
