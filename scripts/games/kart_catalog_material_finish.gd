extends RefCounted
## Targeted material/light corrections for individually reviewed legacy worlds.
## Called after expansion/theme/sky builders, on their existing nodes.
## No track data, hazard state, grip, camera or vehicle parameters are changed.
const REVISION := "20261129-reviewed-legacy-look2"
const LAND_FORMS = preload("res://scripts/games/kart_catalog_landforms.gd")
const META: StringName = &"catalog_material_finish"
const ROAD_PART_META: StringName = &"kart_road_part"
const PROFILES: Dictionary = {
	"winter_sprint": {"exposure": 0.90, "contrast": 1.06, "saturation": 1.02,
		"ambient": 0.25, "sun": 0.58, "fill": 0.10, "fog_sky": 0.04},
	"zauberwald": {"exposure": 0.97, "contrast": 1.08, "saturation": 1.07,
		"ambient": 0.26, "sun": 0.66, "fill": 0.10, "fog_sky": 0.10},
	"learning_lab": {"exposure": 0.94, "contrast": 1.05, "saturation": 1.04,
		"ambient": 0.26, "sun": 0.64, "fill": 0.10, "fog_sky": 0.08},
	"crystal_canyon": {"exposure": 0.95, "contrast": 1.08, "saturation": 1.06,
		"ambient": 0.30, "sun": 0.64, "fill": 0.12, "fog_sky": 0.06, "fog_density": 0.00075},
	"desert_drift": {"exposure": 0.93, "contrast": 1.07, "saturation": 1.05,
		"ambient": 0.24, "sun": 0.64, "fill": 0.12, "fog_sky": 0.10, "fog_density": 0.00065},
	"galaxy_ringway": {"exposure": 0.95, "contrast": 1.08, "saturation": 1.05,
		"ambient": 0.32, "sun": 0.62, "fill": 0.13, "fog_sky": 0.0}
}
const DECORATIVE_EDGES: Dictionary = {
	"zauberwald": {"albedo": Color("32856e"), "emission": Color("4ca98d"), "energy": 0.18, "road": Color("509a83")},
	"learning_lab": {"albedo": Color("438f99"), "emission": Color("64a7b4"), "energy": 0.22, "road": Color("64a7b4")},
	"crystal_canyon": {"albedo": Color("827c9d"), "emission": Color("9b93b9"), "energy": 0.25, "road": Color("9b93b9")},
	"galaxy_ringway": {"albedo": Color("80779f"), "emission": Color("a097c0"), "energy": 0.24, "road": Color("968fb7")}
}


static func applies(track_id: String) -> bool:
	return PROFILES.has(track_id)


static func apply(world, foliage: ShaderMaterial = null) -> void:
	var id: String = str(world.track_id)
	if not applies(id):
		return
	var profile: Dictionary = PROFILES[id]
	var report: Dictionary = {"revision": REVISION, "track": id,
		"status": "RENDER_REVIEW_PENDING", "environment_count": 0, "directional_lights": 0,
		"ambient_edges": 0, "physics_changed": false, "camera_changed": false,
		"hazard_warning_materials_changed": false, "before": {}, "after": {}}
	var environment: Environment = null
	var lights: Array[DirectionalLight3D] = []
	for child: Node in world.get_children():
		if child is WorldEnvironment:
			report.environment_count += 1
			environment = (child as WorldEnvironment).environment
		elif child is DirectionalLight3D:
			lights.append(child as DirectionalLight3D)
	report.directional_lights = lights.size()
	if int(report.environment_count) != 1 or environment == null or lights.size() < 2:
		report["error"] = "Expected the production world's one environment and existing sun/fill pair."
		world.set_meta(META, report)
		return
	report.before = _state(environment, lights)
	environment.tonemap_exposure = float(profile.exposure)
	environment.adjustment_contrast = float(profile.contrast)
	environment.adjustment_saturation = float(profile.saturation)
	environment.ambient_light_energy = float(profile.ambient)
	environment.fog_sky_affect = float(profile.fog_sky)
	if profile.has("fog_density"):
		environment.fog_density = float(profile.fog_density)
	# World._lighting creates the directional sun first and shadowless fill
	# second. Keep their existing theme colours, directions and quality budget.
	lights[0].light_energy = float(profile.sun)
	lights[1].light_energy = float(profile.fill)
	if DECORATIVE_EDGES.has(id):
		var settings: Dictionary = DECORATIVE_EDGES[id]
		var road: MeshInstance3D = world.road
		if road != null and road.material_override is ShaderMaterial:
			var road_material := road.material_override as ShaderMaterial
			road_material.set_shader_parameter("edge_glow_color", settings.road)
			road_material.set_shader_parameter("edge_energy", 0.08 if world.low_detail else float(settings.energy))
		# Only the exact decorative ribbons are adjusted. Shared MultiMesh
		# materials also draw warnings, which must never be dimmed here.
		for child: Node in world.get_children():
			if child is MeshInstance3D and str(child.get_meta(ROAD_PART_META, "")) == "CinematicLightEdge":
				var edge: MeshInstance3D = child as MeshInstance3D
				var material := StandardMaterial3D.new()
				material.albedo_color = settings.albedo
				material.roughness = 0.60
				material.metallic = 0.0
				material.emission_enabled = true
				material.emission = settings.emission
				material.emission_energy_multiplier = float(settings.energy)
				edge.material_override = material
				report.ambient_edges += 1
		if not world.low_detail and int(report.ambient_edges) != 2:
			report["error"] = "The two production decorative-edge ribbons were not tagged."
	if id == "zauberwald" and foliage != null:
		foliage.set_shader_parameter("leaf_glow", 0.23)
	var landform_report: Dictionary = LAND_FORMS.finish(world)
	if not landform_report.is_empty():
		report["scenery_materials"] = landform_report
		if int(landform_report.scenery_batches) == 0:
			report["error"] = "The explicitly named scenery batches were not built."

	report.after = _state(environment, lights)
	world.set_meta(META, report)


static func _state(environment: Environment, lights: Array[DirectionalLight3D]) -> Dictionary:
	return {"exposure": environment.tonemap_exposure,
		"contrast": environment.adjustment_contrast, "saturation": environment.adjustment_saturation,
		"adjustment_enabled": environment.adjustment_enabled,
		"ambient": environment.ambient_light_energy, "ambient_color": environment.ambient_light_color,
		"fog_sky": environment.fog_sky_affect, "fog_enabled": environment.fog_enabled,
		"fog_density": environment.fog_density, "tonemap": environment.tonemap_mode,
		"sun_energy": lights[0].light_energy, "sun_color": lights[0].light_color,
		"sun_shadow": lights[0].shadow_enabled, "fill_energy": lights[1].light_energy}
