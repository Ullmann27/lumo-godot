extends SceneTree
## Cinema must change the real batched coachwork without touching driver,
## authored vertex colors, geometry, brakes, LOD proxy or per-frame state.
const KART = preload("res://scripts/games/kart_vehicle.gd")
const FINISH = preload("res://scripts/games/visual/kart_cinema_materials.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const MESHY_FINISH = preload("res://scripts/games/kart_meshy_material.gd")

func _initialize() -> void:
	call_deferred("_run")

func _check_imported_finish(kart: LumoRaceKart) -> void:
	var meshes: Array[MeshInstance3D] = []
	var originals: Array[Array] = []
	for item in kart.production_vehicle.asset_root.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		meshes.append(mesh)
		var row: Array = []
		for surface in range(mesh.mesh.get_surface_count()):
			row.append(mesh.get_active_material(surface))
		originals.append(row)
	for quality in ["high", "low", "high"]:
		kart.set_graphics_quality(quality)
		for index in range(meshes.size()):
			for surface in range(meshes[index].mesh.get_surface_count()):
				var active := meshes[index].get_active_material(surface)
				if bool(meshes[index].get_meta("meshy_visual_only", false)):
					# All three fitted shells intentionally share the close shell's
					# conservative finish and original texture, including far LODs.
					var imported := kart.production_vehicle.meshy_close_mesh.mesh.surface_get_material(surface) as StandardMaterial3D
					assert(imported != null, "Meshy finish is bound to the actual close-shell source")
					if MESHY_FINISH._supports_finish(imported):
						assert(active is ShaderMaterial, "Albedo-only Meshy shell retains its paint adapter")
						assert(active.shader == MESHY_FINISH.PAINT_SHADER, "Only the reviewed Meshy paint shader may replace an albedo-only finish")
						assert(active.get_shader_parameter("original_albedo") == imported.albedo_texture, "Quality retains the original painted shell texture")
						assert(active.get_shader_parameter("original_albedo_factor") == imported.albedo_color, "Quality retains the original albedo factor")
						assert(active.get_shader_parameter("source_uv_scale") == imported.uv1_scale and active.get_shader_parameter("source_uv_offset") == imported.uv1_offset, "Quality retains the authored UV mapping")
					else:
						assert(active is StandardMaterial3D, "Rich Meshy PBR remains active")
				else:
					assert(active is StandardMaterial3D, "Imported authored PBR remains active")
				assert(active == originals[index][surface], "Quality cannot replace authored material resources")
	assert(meshes.size() >= 30, "All three imported LODs retain their material families")

func _run() -> void:
	for identity in FLEET.ids():
		var fleet_kart: LumoRaceKart = KART.new()
		root.add_child(fleet_kart)
		fleet_kart.configure("fox", Color("f08a2c"), identity)
		if is_instance_valid(fleet_kart.production_vehicle):
			_check_imported_finish(fleet_kart)
			fleet_kart.free()
			continue
		var proxy: Mesh = fleet_kart.far_mesh.mesh
		for quality in ["high", "low"]:
			fleet_kart.set_graphics_quality(quality)
			assert(fleet_kart.far_mesh.mesh == proxy, "Cinema must preserve every original fleet LOD proxy")
			var active_finishes := 0
			var coachwork: Node = fleet_kart.get_node("AuroraCoachwork")
			for node in coachwork.find_children("*", "MeshInstance3D", true, false):
				for surface in range(node.mesh.get_surface_count()):
					var source := node.mesh.surface_get_material(surface) as StandardMaterial3D
					if source != null and source.metallic > 0.2 and not source.emission_enabled:
						var finish: ShaderMaterial = node.get_surface_override_material(surface)
						assert(finish != null)
						assert(finish.get_meta("lumo_cinema_kind") == ("metal" if source.metallic >= 0.6 else "paint"))
						active_finishes += 1
			assert(active_finishes > 0, "Every fleet coachwork must use real cinema finishes")
		fleet_kart.free()
	var kart: LumoRaceKart = KART.new()
	root.add_child(kart)
	# The in-code fallback body still exercises the Cinema shader path.
	PRODUCTION.fallback_only = true
	kart.configure("fox", Color("f08a2c"), "gecko_velo")
	var body: MeshInstance3D = kart.get_node("AuroraCoachwork/BatchedSculptedSurfaces")
	var mesh: Mesh = body.mesh
	var source_colors: Array = []
	for surface in range(mesh.get_surface_count()):
		source_colors.append(mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR])
	for profile in ["high", "low", "high"]:
		kart.set_graphics_quality(profile)
		var finishes := 0
		for surface in range(mesh.get_surface_count()):
			var source: StandardMaterial3D = mesh.surface_get_material(surface)
			assert(source_colors[surface] == mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR])
			if source.metallic > 0.2 and not source.emission_enabled:
				var active: ShaderMaterial = body.get_surface_override_material(surface)
				assert(active != null, "Coachwork must actually use Cinema in the player/garage quality path")
				assert(active.shader == (FINISH.MOBILE if profile == "low" else FINISH.HIGH))
				assert(active.get_shader_parameter("instance_colors"))
				finishes += 1
		assert(finishes >= 2)
		assert(body.mesh == mesh, "Quality switches must not rebuild the kart")
		for lamp in kart.brake_lights:
			assert(lamp.material_override is StandardMaterial3D and not lamp.visible)
	kart.set_look({"paint": Color("cc7240")})
	assert(kart.get_node("AuroraCoachwork/BatchedSculptedSurfaces").get_surface_override_material(0) is ShaderMaterial,
		"Workshop rebuild must retain the chosen cinema profile")
	kart.free()
	PRODUCTION.fallback_only = false
	print("[KartCinemaKart] PASS: live coachwork finish, high/mobile switches, unchanged pigments/mesh/brakes and workshop rebuild")
	quit(0)
