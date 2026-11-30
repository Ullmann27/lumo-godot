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

func _check_imported_material_binding(
	production: Node3D, mesh: MeshInstance3D, surface: int, active: Material
) -> void:
	if not production.meshy_lod_meshes.has(mesh):
		assert(active is StandardMaterial3D, "Imported authored PBR remains active")
		return
	assert(bool(mesh.get_meta("meshy_visual_only", false)), "Only installed Meshy shells use the paint adapter")
	var source: StandardMaterial3D = production.meshy_close_mesh.mesh.surface_get_material(surface) as StandardMaterial3D
	assert(source != null, "Every Meshy detail level binds the original material")
	if active is ShaderMaterial:
		var finish := active as ShaderMaterial
		assert(finish.shader == MESHY_FINISH.PAINT_SHADER, "Only the exact Meshy paint shader may replace an eligible shell finish")
		assert(source.albedo_texture != null, "The Meshy paint shader retains a real original atlas")
		assert(source.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and source.albedo_color.a >= 1.0)
		assert(source.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and source.cull_mode == BaseMaterial3D.CULL_DISABLED)
		assert(source.metallic_texture == null and source.roughness_texture == null, "Rich PBR maps must not enter the albedo-only adapter")
		for feature in ["vertex_color_use_as_albedo", "uv1_triplanar", "normal_enabled", "ao_enabled",
				"emission_enabled", "detail_enabled", "clearcoat_enabled", "heightmap_enabled",
				"rim_enabled", "refraction_enabled", "subsurf_scatter_enabled", "anisotropy_enabled"]:
			assert(not bool(source.get(feature)), "Rich authored PBR features must remain outside the Meshy paint adapter")
		assert(finish.get_shader_parameter("original_albedo") == source.albedo_texture, "All Meshy LODs retain the same original atlas")
		assert(finish.get_shader_parameter("original_albedo_factor") == source.albedo_color, "Original albedo factors remain exact")
		assert(finish.get_shader_parameter("source_uv_scale") == source.uv1_scale, "Original atlas scale remains exact")
		assert(finish.get_shader_parameter("source_uv_offset") == source.uv1_offset, "Original atlas offset remains exact")
		assert(is_equal_approx(float(finish.get_shader_parameter("factory_roughness")), source.roughness))
		assert(is_equal_approx(float(finish.get_shader_parameter("factory_metallic")), source.metallic))
		assert(is_equal_approx(float(finish.get_shader_parameter("factory_specular")), source.metallic_specular))
	else:
		assert(active is StandardMaterial3D, "Rich Meshy PBR remains an authored StandardMaterial3D")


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
				_check_imported_material_binding(kart.production_vehicle, meshes[index], surface, active)
				if active is ShaderMaterial:
					# Prepared LODs deliberately share the original close-shell material.
					var source: StandardMaterial3D = kart.production_vehicle.meshy_close_mesh.mesh.surface_get_material(surface)
					_check_meshy_source_contract(source, active as ShaderMaterial)
				assert(active == originals[index][surface], "Quality cannot replace authored material resources")
	assert(meshes.size() >= 30, "All three imported LODs retain their material families")


## Only the deliberately narrow Meshy paint adapter may replace an imported
## material. Its source texture, coordinates and PBR operands remain exact.
func _check_meshy_source_contract(source: StandardMaterial3D, active: ShaderMaterial) -> void:
	assert(active.shader == MESHY_FINISH.PAINT_SHADER,
		"Imported surfaces may use only the explicitly supported Meshy shader")
	assert(source != null, "Meshy finish retains its real imported source material")
	assert(MESHY_FINISH._supports_finish(source),
		"Rich authored PBR must not be converted to the albedo-only paint adapter")
	assert(active.get_shader_parameter("original_albedo") == source.albedo_texture,
		"Meshy finish retains the actual original albedo texture")
	var factor: Color = active.get_shader_parameter("original_albedo_factor")
	var scale: Vector3 = active.get_shader_parameter("source_uv_scale")
	var offset: Vector3 = active.get_shader_parameter("source_uv_offset")
	assert(factor.is_equal_approx(source.albedo_color), "Imported albedo factor is preserved")
	assert(scale.is_equal_approx(source.uv1_scale), "Imported UV scale is preserved")
	assert(offset.is_equal_approx(source.uv1_offset), "Imported UV offset is preserved")
	assert(is_equal_approx(float(active.get_shader_parameter("factory_roughness")), source.roughness),
		"Imported roughness remains the paint shader source operand")
	assert(is_equal_approx(float(active.get_shader_parameter("factory_metallic")), source.metallic),
		"Imported metallic remains the paint shader source operand")
	assert(is_equal_approx(float(active.get_shader_parameter("factory_specular")), source.metallic_specular),
		"Imported specular remains the paint shader source operand")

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

